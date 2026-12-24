#!/usr/bin/env python3
"""Teste do servidor MQTT público do jogo (broker.hivemq.com, WebSocket seguro na porta 8884) com o tráfego de
celulares de verdade. Roda no lugar do diagnóstico normal quando o mqtt_diag.py recebe DZ_CONTA=jogo (no GitHub:
Actions > "Rede (diagnóstico)" > Run workflow > conta = jogo). Só biblioteca padrão; tópicos dz3d/diag/<sorteio>/ e
ids dzdiag_<sorteio> (nenhuma conta, nome ou e-mail).

O que cada celular faz no jogo: 1 conexão "social" (último aviso retido {"on":0} em soc/u/<id>/on, keepalive 40) e
até mais 5 ao mesmo tempo (ilha, fila, partida, voz, ranking), keepalive 40 e PINGREQ a cada 20 s; dois celulares na
mesma Wi-Fi saem pelo mesmo IP. Mensagens QoS 0, JSON de 100-400 bytes; partida ~10-20 msg/s, voz ~25 msg/s.

Testes (cada um termina com uma linha "RESULTADO <teste>: ..."):
 1 rajada de conexões do mesmo IP (4, 8, 12, 16 juntas; 12 a cada 300 ms)
 2 dois celulares x 6 conexões abertas por 150 s: quedas e resposta do ping
 3 entrega entre os celulares durante o 2 (partida 15/s, voz 25/s, social 1/s): %, atraso, ordem, buracos
 4 mensagem retida (chegada, reenvio ao assinar de novo, troca de valor, apagar)
 5 último aviso: a) socket fechado sem DISCONNECT, b) celular mudo (keepalive 10 e 40), c) a mesma id entrando de
   novo (o jogo reconecta com a mesma id): o aviso velho chega depois do "on":1 novo?
 6 vazão de uma conexão (50 msg/s por 10 s)
O 5b com keepalive 40 (~60 s) corre por trás do 4, 5a, 5c e 6, por isso o RESULTADO dele sai por último.
Variáveis: DZ_LOCAL=<porta> (servidor local sem TLS, teste do próprio script), DZ_JOGO_RAPIDO=1 (tempos curtos),
DZ_JOGO_ALVO=host:porta[/caminho] (outro servidor com TLS no lugar do HiveMQ, para comparar)."""
import base64, collections, json, os, random, socket, ssl, struct, sys, threading, time, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_diag as D  # noqa: E402  (o cliente Cli de lá; aqui ele ganha último aviso, keepalive, fila e relógio)

HOST, PORT, PATH = "broker.hivemq.com", 8884, "/mqtt"
ALVO = os.environ.get("DZ_JOGO_ALVO", "")     # outro servidor com TLS: "host:porta[/caminho]" (comparar servidores)
if ALVO:
    _hp, _, _pth = ALVO.partition("/")
    HOST, _, _prt = _hp.partition(":")
    PORT, PATH = int(_prt or 443), "/" + (_pth or "mqtt")
LOCAL = os.environ.get("DZ_LOCAL", "")
if LOCAL:
    HOST, PORT = "127.0.0.1", int(LOCAL)
RAPIDO = os.environ.get("DZ_JOGO_RAPIDO", "0") not in ("", "0")
LIMITE = 460.0                  # s: passou disso imprime o que tem e sai (o passo inteiro tem que caber em 8 min)
T0 = time.time()
CTX = None if LOCAL else ssl.create_default_context()
FASE = ["começo"]               # o que está rodando (para o aviso de tempo esgotado)
RETIDAS = set()                 # tópicos com mensagem retida deste teste (apagados no fim)
PEDIDOS = {}                    # tópico do pedido de amizade -> hora em que saiu (teste 2)


def sorteio(n=8):
    return base64.b32encode(os.urandom(n)).decode().lower().rstrip("=")[:n]


BASE = "dz3d/diag/" + sorteio(10) + "/"


def pc(v, p):
    if not v:
        return None
    v = sorted(v)
    return v[min(len(v) - 1, int(round(p / 100.0 * (len(v) - 1))))]


def fms(x):
    return "-" if x is None else "%d" % round(x)


def js(d):
    return json.dumps(d, separators=(",", ":"))


def status_txt(pl):
    """texto do status online como a lista de amigos do jogo leria"""
    if not pl:
        return "apagado"
    try:
        d = json.loads(pl)
    except Exception:
        return "?"
    on = d.get("on") if isinstance(d, dict) else None
    return "online" if on == 1 else ("OFFLINE" if on == 0 else "?")


def resta():
    return LIMITE - (time.time() - T0)


def mascara(b, m):
    n = len(b)
    if not n:
        return b""
    k = (m * (n // 4 + 1))[:n]
    return (int.from_bytes(b, "big") ^ int.from_bytes(k, "big")).to_bytes(n, "big")


class Queda(Exception):
    pass


def motivo(e, fase=""):
    p = (fase + ": ") if fase else ""
    if isinstance(e, Queda):
        return p + str(e)
    if isinstance(e, (socket.timeout, TimeoutError)):
        return p + "tempo esgotado"
    if isinstance(e, ssl.SSLEOFError):
        return p + "TLS cortado (EOF)"
    if isinstance(e, ssl.SSLError):
        return p + "TLS " + str(getattr(e, "reason", None) or e)[:40]
    if isinstance(e, ConnectionResetError):
        return p + "conexão resetada"
    if isinstance(e, ConnectionRefusedError):
        return p + "recusada"
    if isinstance(e, BrokenPipeError):
        return p + "cano quebrado"
    if isinstance(e, socket.gaierror):
        return p + "DNS " + str(e)[:40]
    if isinstance(e, OSError):
        return p + (e.strerror or type(e).__name__)[:40]
    return p + type(e).__name__ + " " + str(e)[:40]


class Con(D.Cli):
    """Uma conexão como as do jogo (MQTT 3.1.1 por WebSocket): último aviso (will), keepalive, código do CONNACK,
    fechar sem DISCONNECT, hora de chegada de cada pacote. Não conecta no __init__ (o do Cli conecta): chame
    conectar(). Depois de iniciar(), uma linha de execução própria faz toda a leitura e escrita do socket (o TLS não
    aguenta duas ao mesmo tempo): de fora, sub/pubb só põem na fila. Sem iniciar(), quem chamou lê com espera/ate."""

    def __init__(self, nome, cid=None, ka=40, will=None, ping_s=0.0, subs=(), ao_conectar=None, reconectar=False):
        self.nome = nome
        self.cid = cid or ("dzdiag_" + sorteio(8))
        self.ka = ka
        self.will = will                    # (tópico, texto, retido)
        self.ping_s = ping_s                # PINGREQ a cada tantos s (0 = nunca)
        self.subs = list(subs)              # assinadas de novo a cada conexão
        self.ao_conectar = ao_conectar      # f(con) depois de cada conexão (como o on_connected do jogo)
        self.reconectar = reconectar        # caiu: volta como o jogo (2 s + 2 s por falha, até 10 s, + sorteio)
        self.s = None
        self.th = None
        self.parar = False
        self.vivo = False
        self.q = collections.deque()        # quadros prontos esperando a linha de execução da conexão
        self.tarefas = []                   # [intervalo, próxima hora, f(con)]: rodam dentro da linha da conexão
        self.msgs = []                      # (tópico, bytes, retida, hora de chegada)
        self.rx = {}                        # fluxo -> [(seq, hora de envio, hora de chegada)]
        self.pings = collections.deque()    # horas dos PINGREQ ainda sem resposta
        self.rtt = []                       # ms de cada PINGRESP
        self.ping_n = 0
        self.ping_perdido = 0
        self.quedas = []                    # (hora, motivo)
        self.voltas = []                    # (hora, resultado de conectar) das tentativas depois de cair
        self.primeira = None                # resultado da primeira tentativa de conectar
        self.info = {}
        self.ult_ping = 0.0
        self.ult_envio = 0.0
        self.wbuf = bytearray()
        self.mbuf = bytearray()
        self.pid = 1
        self.connack = None
        self.suback = None

    # ---------- envio ----------
    def _ws(self, payload, op=0x2):
        n = len(payload)
        hdr = bytearray([0x80 | op])
        if n < 126:
            hdr.append(0x80 | n)
        elif n < 65536:
            hdr.append(0x80 | 126)
            hdr += struct.pack(">H", n)
        else:
            hdr.append(0x80 | 127)
            hdr += struct.pack(">Q", n)
        m = os.urandom(4)
        fr = bytes(hdr) + m + mascara(payload, m)
        th = self.th
        if th is not None and threading.current_thread() is not th:
            if th.is_alive():
                self.q.append(fr)
                return
            if not self.vivo:
                return                  # a linha dela parou e a conexão caiu: perde, como o jogo desconectado
        self._enviar(fr)

    def _enviar(self, fr):
        self.s.settimeout(10.0)
        self.s.sendall(fr)
        self.ult_envio = time.time()

    def pubb(self, topic, data=b"", retain=False):
        if isinstance(data, str):
            data = data.encode()
        self._pkt(0x30 | (1 if retain else 0), self._str(topic) + data)

    def _ping_agora(self):
        self.ult_ping = time.time()
        self.ping_n += 1
        self.pings.append(self.ult_ping)
        self._pkt(0xC0, b"")

    # ---------- conectar ----------
    def conectar(self, timeout=10.0):
        r = {"ok": False, "rc": None, "erro": "", "ms": None, "ip": "", "tls": None}
        t0 = time.time()
        fim = t0 + timeout
        fase, s = "tcp", None
        try:
            s = socket.create_connection((HOST, PORT), timeout=timeout)
            try:
                r["ip"] = s.getpeername()[0]
            except OSError:
                pass
            if CTX is not None:
                fase = "tls"
                s.settimeout(max(0.2, fim - time.time()))
                s = CTX.wrap_socket(s, server_hostname=HOST)
            r["tls"] = (time.time() - t0) * 1000.0
            fase = "ws"
            key = base64.b64encode(os.urandom(16)).decode()
            req = ("GET %s HTTP/1.1\r\nHost: %s:%d\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                   "Sec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: mqtt\r\n\r\n"
                   ) % (PATH, HOST, PORT, key)
            s.settimeout(max(0.2, fim - time.time()))
            s.sendall(req.encode())
            resp = b""
            while b"\r\n\r\n" not in resp:
                s.settimeout(max(0.05, fim - time.time()))
                ch = s.recv(4096)
                if not ch:
                    raise Queda("servidor fechou no aperto de mão")
                resp += ch
            head, rest = resp.split(b"\r\n\r\n", 1)
            st = head.split(b"\r\n")[0].decode(errors="replace").strip()
            if " 101" not in st:
                raise Queda("recusou: " + st[:45])
            self.s = s
            self.wbuf, self.mbuf = bytearray(rest), bytearray()
            self.connack = None
            fase = "mqtt"
            flags = 2                                           # sessão limpa (como o jogo)
            if self.will:
                flags |= 4 | (32 if self.will[2] else 0)        # último aviso (retido)
            body = self._str("MQTT") + bytes([4, flags]) + struct.pack(">H", self.ka) + self._str(self.cid)
            if self.will:
                body += self._str(self.will[0]) + self._str(self.will[1])
            self._pkt(0x10, body)
            if rest:
                self._quadros(time.time())
            while self.connack is None:
                falta = fim - time.time()
                if falta <= 0:
                    raise Queda("sem CONNACK em %d s" % timeout)
                self._ler_uma(min(0.2, falta))
            r["rc"] = self.connack
            r["ms"] = (time.time() - t0) * 1000.0
            if self.connack != 0:
                r["erro"] = "recusada (CONNACK %s)" % self.connack
            else:
                r["ok"] = True
                self.vivo = True
                self.ult_ping = self.ult_envio = time.time()
        except Exception as e:
            r["erro"] = motivo(e, fase)
        if not r["ok"]:
            self.vivo = False
            try:
                if s is not None:
                    s.close()
            except Exception:
                pass
        if self.primeira is None:
            self.primeira = r
        self.info = r
        return r

    # ---------- leitura ----------
    def _ler_uma(self, t):
        s = self.s
        s.settimeout(t)
        try:
            ch = s.recv(65536)
        except (socket.timeout, TimeoutError, ssl.SSLWantReadError):
            return False
        if not ch:
            raise Queda("servidor fechou (EOF)")
        self.wbuf += ch
        self._quadros(time.time())
        return True

    def _quadros(self, agora):
        wb = self.wbuf
        while len(wb) >= 2:
            b0, b1 = wb[0], wb[1]
            op = b0 & 0x0F
            n = b1 & 0x7F
            i = 2
            if n == 126:
                if len(wb) < 4:
                    break
                n = struct.unpack(">H", wb[2:4])[0]
                i = 4
            elif n == 127:
                if len(wb) < 10:
                    break
                n = struct.unpack(">Q", wb[2:10])[0]
                i = 10
            mk = None
            if b1 & 0x80:
                if len(wb) < i + 4:
                    break
                mk = bytes(wb[i:i + 4])
                i += 4
            if len(wb) < i + n:
                break
            pl = bytes(wb[i:i + n])
            del wb[:i + n]
            if mk:
                pl = mascara(pl, mk)
            if op in (0x0, 0x1, 0x2):
                self.mbuf += pl
            elif op == 0x8:
                cod = struct.unpack(">H", pl[:2])[0] if len(pl) >= 2 else 0
                raise Queda("servidor fechou o WebSocket (código %d)" % cod)
            elif op == 0x9:
                self._ws(pl, 0xA)
        mb = self.mbuf
        while len(mb) >= 2:
            mult, ln, i, ok = 1, 0, 1, False
            while i < len(mb) and i < 5:
                b = mb[i]
                ln += (b & 127) * mult
                mult *= 128
                i += 1
                if not b & 128:
                    ok = True
                    break
            if not ok or len(mb) < i + ln:
                break
            head = mb[0]
            body = bytes(mb[i:i + ln])
            del mb[:i + ln]
            k = head >> 4
            if k == 2:
                self.connack = body[1] if len(body) > 1 else -1
            elif k == 9:
                self.suback = list(body[2:])
            elif k == 13:
                self._pong(agora)
            elif k == 3 and len(body) >= 2:
                tl = struct.unpack(">H", body[:2])[0]
                topic = body[2:2 + tl].decode(errors="replace")
                off = 2 + tl + (2 if (head >> 1) & 3 else 0)
                self._msg(topic, body[off:], bool(head & 1), agora)

    def _msg(self, topic, pl, ret, agora):
        if pl[:6] == b'{"s":"':
            try:
                d = json.loads(pl)
                self.rx.setdefault(d["s"], []).append((d["i"], d["t"], agora))
                return
            except Exception:
                pass
        self.msgs.append((topic, pl, ret, agora))

    def _pong(self, agora):
        # PINGRESP não tem número: casa com o PINGREQ mais antigo sem resposta (os de mais de 15 s se perderam)
        while self.pings and agora - self.pings[0] > 15.0:
            self.pings.popleft()
            self.ping_perdido += 1
        if self.pings:
            self.rtt.append((agora - self.pings.popleft()) * 1000.0)

    def espera(self, seg):
        """sem linha de execução: lê por seg segundos (Queda se o servidor fechar)"""
        fim = time.time() + seg
        while True:
            falta = fim - time.time()
            if falta <= 0:
                return
            self._ler_uma(min(0.05, falta))

    def ate(self, pred, timeout):
        """sem linha de execução: lê até chegar uma mensagem que bate com pred (devolve ela) ou o tempo acabar"""
        fim = time.time() + timeout
        i = 0
        while True:
            for m in self.msgs[i:]:
                if pred(m):
                    return m
            i = len(self.msgs)
            falta = fim - time.time()
            if falta <= 0:
                return None
            self._ler_uma(min(0.05, falta))

    # ---------- linha de execução da conexão ----------
    def iniciar(self):
        self.parar = False
        self.th = threading.Thread(target=self._rodar, name=self.nome, daemon=True)
        self.th.start()
        return self

    def _rodar(self):
        try:
            if not self.vivo and not self._volta(primeira=True):
                return
            while not self.parar:
                try:
                    self._passo()
                except Exception as e:
                    if self.parar:
                        break
                    self._caiu(e)
                    if not self.reconectar or not self._volta():
                        break
        except Exception:
            traceback.print_exc(file=sys.stdout)

    def _passo(self):
        while True:
            try:
                fr = self.q.popleft()
            except IndexError:
                break
            self._enviar(fr)
        agora = time.time()
        prox = agora + 0.01
        for tk in self.tarefas:
            if agora - tk[1] > 1.0:             # ficou para trás (estava caída): não manda o atrasado de uma vez
                tk[1] = agora
            while tk[1] <= agora:
                tk[2](self)
                tk[1] += tk[0]
            prox = min(prox, tk[1])
        if self.ping_s and agora - self.ult_ping >= self.ping_s:
            self._ping_agora()
        self._ler_uma(min(0.01, max(0.0005, prox - time.time())))

    def _caiu(self, e):
        agora = time.time()
        self.vivo = False
        self.quedas.append((agora, motivo(e)))
        self.ping_perdido += len(self.pings)
        self.pings.clear()
        try:
            self.s.close()
        except Exception:
            pass

    def _volta(self, primeira=False):
        falhas = 0
        while not self.parar:
            if falhas or not primeira:
                fim = time.time() + min(2.0 + 2.0 * falhas, 10.0) + random.random() * 0.5
                while time.time() < fim:
                    if self.parar:
                        return False
                    time.sleep(0.05)
            t0 = time.time()
            r = self.conectar(10.0)
            if falhas or not primeira:
                self.voltas.append((t0, r))
            if r["ok"]:
                for tp in self.subs:
                    self.sub(tp)
                if self.ao_conectar:
                    self.ao_conectar(self)
                return True
            falhas += 1
        return False

    # ---------- fechar ----------
    def _para_linha(self):
        self.parar = True
        th = self.th
        if th is not None and th is not threading.current_thread():
            th.join(3.0)
        return th is not None and th.is_alive()

    def fechar(self):
        """fecha educado: manda o que estava na fila e DISCONNECT (o servidor descarta o último aviso)"""
        presa = self._para_linha()
        if self.s is not None:
            if self.vivo and not presa:
                try:
                    while self.q:
                        self._enviar(self.q.popleft())
                    self._pkt(0xE0, b"")
                except Exception:
                    pass
            try:
                self.s.close()
            except Exception:
                pass
        self.vivo = False

    def abortar(self, rst=False):
        """fecha o socket sem DISCONNECT (sem fechar o TLS nem o WebSocket); rst = derruba com RST em vez de FIN"""
        self._para_linha()
        try:
            if rst:
                self.s.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
            self.s.close()
        except Exception:
            pass
        self.vivo = False


class Fluxo:
    """mensagens numeradas com a hora do envio (o atraso é medido no mesmo relógio: as duas pontas estão aqui)"""

    def __init__(self, nome, topico, por_seg, tam, t_ini, t_fim):
        self.nome, self.topico, self.por_seg, self.tam = nome, topico, por_seg, tam
        self.t_ini, self.t_fim = t_ini, t_fim
        self.n = 0

    def tarefa(self):
        return [1.0 / self.por_seg, self.t_ini, self.envia]

    def envia(self, con):
        agora = time.time()
        if agora < self.t_ini or agora >= self.t_fim:
            return
        cab = '{"s":"%s","i":%d,"t":%.4f,"p":"' % (self.nome, self.n, agora)
        self.n += 1
        con.pubb(self.topico, (cab + "x" * max(0, self.tam - len(cab) - 2) + '"}').encode())

    def previstas(self):
        return int(round((self.t_fim - self.t_ini) * self.por_seg))


def estat(ch, n_env, t_ini, t_fim):
    """ch: [(seq, hora de envio, hora de chegada)] na ordem de chegada"""
    vistos, dup, fora, maior, lat = set(), 0, 0, -1, []
    for seq, te, tc in ch:
        if seq in vistos:
            dup += 1
            continue
        vistos.add(seq)
        if seq < maior:
            fora += 1
        else:
            maior = seq
        lat.append((tc - te) * 1000.0)
    pontos = [t_ini] + sorted(tc for _, _, tc in ch) + [t_fim]
    vaos = [b - a for a, b in zip(pontos, pontos[1:])]
    falta = sorted(set(range(n_env)) - vistos)
    return {"n": n_env, "rec": len(vistos), "pct": (100.0 * len(vistos) / n_env) if n_env else None,
            "p50": pc(lat, 50), "p95": pc(lat, 95), "max": max(lat) if lat else None, "fora": fora, "dup": dup,
            "buracos": sum(1 for v in vaos if v > 2.0), "maior": max(vaos), "falta1": falta[0] if falta else None}


def fpct(x):
    return "-" if x is None else ("100%" if x >= 100.0 else "%.1f%%" % x)


def aguarda(c, pred, timeout):
    """conexão com linha de execução própria: espera aparecer em c.msgs uma mensagem que bate com pred"""
    fim = time.time() + timeout
    i = 0
    while True:
        ms = c.msgs[:]
        for m in ms[i:]:
            if pred(m):
                return m
        i = len(ms)
        if time.time() >= fim:
            return None
        time.sleep(0.02)


def vigia_ok(vig, t0):
    """o vigia ficou conectado desde t0? (se caiu, o tempo medido para o aviso não vale)"""
    return vig.vivo and not any(t >= t0 for t, _ in vig.quedas)


def le_todas(cons, ate_t):
    """sem linha de execução: lê várias conexões ao mesmo tempo até a hora ate_t"""
    while time.time() < ate_t:
        for c in cons:
            if c.vivo:
                try:
                    c._ler_uma(0.005)
                except Exception as e:
                    c._caiu(e)


def cabecalho(txt):
    FASE[0] = txt
    print("\n== " + txt, flush=True)


def linha(txt):
    print("   " + txt, flush=True)


def resultado(teste, txt):
    print("RESULTADO %s: %s" % (teste, txt), flush=True)


def seguro(nomes, f, *a):
    """roda um teste; se o próprio script quebrar, imprime o erro e o RESULTADO dele e segue para o próximo"""
    try:
        return f(*a)
    except Exception as e:
        traceback.print_exc(file=sys.stdout)
        for n in ([nomes] if isinstance(nomes, str) else nomes):
            resultado(n, "erro no script: " + motivo(e))
    return None


def vigia_tempo():
    time.sleep(max(1.0, resta()))
    print("\nRESULTADO tempo: passou de %d s durante \"%s\"; parou aqui (o que faltava não rodou)"
          % (LIMITE, FASE[0]), flush=True)
    os._exit(0)


# =====================================================================================================================
def teste_0():
    cabecalho("0. DNS e uma conexão simples (%s:%d%s)" % (HOST, PORT, PATH))
    try:
        ips = sorted({a[4][0] for a in socket.getaddrinfo(HOST, PORT, socket.AF_INET, socket.SOCK_STREAM)})
        linha("IPs do nome: " + ", ".join(ips))
    except Exception as e:
        linha("DNS falhou: " + motivo(e))
    r = {}
    for k in range(3):
        c = Con("simples")
        r = c.conectar(10.0)
        c.fechar()
        if r["ok"]:
            linha("conectou em %s ms (TLS pronto em %s ms), IP %s" % (fms(r["ms"]), fms(r["tls"]), r["ip"]))
            resultado("0-conexao", "ok em %s ms" % fms(r["ms"]))
            return True
        linha("tentativa %d falhou: %s" % (k + 1, r["erro"]))
        time.sleep(2.0)
    resultado("0-conexao", "NÃO conecta em %s:%d (%s)" % (HOST, PORT, r.get("erro")))
    return False


def rodada(n, intervalo, segurar):
    """abre n conexões (juntas ou uma a cada intervalo s), segura, confere com PINGREQ e fecha todas"""
    cons = [Con("rajada") for _ in range(n)]
    res = [None] * n
    vai = threading.Event()

    def um(i):
        vai.wait()
        if intervalo:
            time.sleep(i * intervalo)
        res[i] = cons[i].conectar(10.0)

    ths = [threading.Thread(target=um, args=(i,), daemon=True) for i in range(n)]
    for t in ths:
        t.start()
    vai.set()
    for t in ths:
        t.join(14.0 + n * intervalo)
    ok = [c for c, r in zip(cons, res) if r and r["ok"]]
    time.sleep(segurar)
    mortes = collections.Counter()
    pend = []
    for c in ok:
        try:
            c._ping_agora()
            pend.append(c)
        except Exception as e:
            c._caiu(e)
            mortes[motivo(e)] += 1
    fim = time.time() + 4.0
    while pend and time.time() < fim:
        for c in list(pend):
            try:
                c._ler_uma(0.01)
                if c.rtt:
                    pend.remove(c)
            except Exception as e:
                c._caiu(e)
                pend.remove(c)
                mortes[motivo(e)] += 1
    if pend:
        mortes["sem PINGRESP em 4 s"] += len(pend)
    vivas = sum(1 for c in ok if c.rtt)
    for c in cons:
        c.fechar()
    return res, vivas, mortes


def conta_rodada(rot, n, res, vivas, mortes):
    oks = [r for r in res if r and r["ok"]]
    recus, erros = collections.Counter(), collections.Counter()
    for r in res:
        if r is None:
            erros["travou (passou de 14 s)"] += 1
        elif not r["ok"]:
            if r["rc"] not in (None, 0):
                recus["CONNACK %s" % r["rc"]] += 1
            else:
                erros[r["erro"]] += 1
    tempos = [r["ms"] for r in oks]
    linha("%-15s CONNACK 0: %2d/%-2d | tempo p50 %s máx %s ms | vivas %d s depois: %d/%d"
          % (rot, len(oks), n, fms(pc(tempos, 50)), fms(max(tempos) if tempos else None),
             1 if RAPIDO else 2, vivas, len(oks)))
    if recus:
        linha("   recusadas: " + ", ".join("%s x%d" % kv for kv in recus.items()))
    if erros:
        linha("   erros: " + "; ".join("%s x%d" % kv for kv in erros.items()))
    if mortes:
        linha("   caíram depois de aceitas: " + "; ".join("%s x%d" % kv for kv in mortes.items()))
    if len(oks) < n:
        por_ip = collections.defaultdict(lambda: [0, 0])
        for r in res:
            if r and r["ip"]:
                por_ip[r["ip"]][0 if r["ok"] else 1] += 1
        linha("   por IP do servidor (ok/falhou): " + ", ".join("%s %d/%d" % (ip, a, b) for ip, (a, b) in
                                                               sorted(por_ip.items())))
    probs = list(recus.items()) + list(erros.items()) + list(mortes.items())
    return len(oks), tempos, probs


def teste_1():
    cabecalho("1. Rajada de conexões do mesmo IP (2 celulares na mesma Wi-Fi abrem até 12)")
    pausa = 1.0 if RAPIDO else 5.0
    segurar = 1.0 if RAPIDO else 2.0
    partes, problemas, todos = [], [], []
    for rot, cur, n, iv in [("%d juntas" % k, "%d" % k, k, 0.0) for k in (4, 8, 12, 16)] + [
            ("12 a cada 300ms", "12 espaçadas", 12, 0.3)]:
        FASE[0] = "1. rajada " + rot
        res, vivas, mortes = rodada(n, iv, segurar)
        ok, tempos, probs = conta_rodada(rot, n, res, vivas, mortes)
        todos += tempos
        partes.append("%s: %d/%d%s" % (cur, ok, n, "" if vivas == ok else " (vivas %d)" % vivas))
        if probs:
            problemas.append("%s: %s" % (rot, ", ".join("%s x%d" % kv for kv in probs[:3])))
        time.sleep(pausa)
    txt = "aceitas " + ", ".join(partes) + " | conexão p50 %s máx %s ms" % (fms(pc(todos, 50)),
                                                                           fms(max(todos) if todos else None))
    txt += (" | PROBLEMAS: " + " / ".join(problemas)) if problemas else " | nenhum limite por IP visto até 16"
    resultado("1-rajada", txt)


# =====================================================================================================================
def teste_2_3():
    dur = 20.0 if RAPIDO else 150.0
    dur = max(12.0 if RAPIDO else 40.0, min(dur, resta() - 150.0))     # guarda tempo para o 4, 5 e 6
    ping_s = 5.0 if RAPIDO else 20.0
    cabecalho("2+3. Dois celulares (A e B) x 6 conexões = 12, por %d s, PINGREQ a cada %d s; partida, voz e social "
              "trocando mensagens" % (dur, ping_s))
    ids = {"A": sorteio(6), "B": sorteio(6)}
    M, V = BASE + "m3/x/", BASE + "vz/x/"
    t_start = time.time()
    t_ini = t_start + (3.0 if RAPIDO else 5.0)
    t_fim = t_start + dur - 4.0
    t_end = t_start + dur
    cons = {}
    S = BASE + "soc/"
    for ph, ou in (("A", "B"), ("B", "A")):
        me, outro = ids[ph], ids[ou]
        on_tp, card_tp, ped_tp = S + "u/%s/on" % me, S + "u/%s/card" % me, S + "p/%s/%s" % (outro, me)
        ilha_tp = BASE + "esp/v3/k/s/" + me
        rank_tp = BASE + "rank/u/" + me
        RETIDAS.update((on_tp, card_tp, ped_tp, ilha_tp, rank_tp))
        kw = {"ka": 40, "ping_s": ping_s, "reconectar": True}

        def social_entrou(c, me=me, on_tp=on_tp, card_tp=card_tp, ped_tp=ped_tp):
            # como o social.gd (_hello): status online e cartão retidos; o pedido de amizade guardado vai uma vez
            c.pubb(on_tp, js({"on": 1, "g": 0, "t": int(time.time())}), True)
            c.pubb(card_tp, js({"n": "diag", "lvl": 7, "b": 3, "t": int(time.time())}), True)
            if ped_tp not in PEDIDOS:
                PEDIDOS[ped_tp] = time.time()
                c.pubb(ped_tp, js({"k": "fr", "from": me, "n": "diag", "t": int(time.time())}), True)

        cons[ph + ".social"] = Con(
            ph + ".social", will=(on_tp, '{"on":0}', True), ao_conectar=social_entrou,
            subs=[S + "u/%s/in" % me, S + "p/%s/+" % me, S + "u/%s/card" % outro, S + "u/%s/on" % outro,
                  BASE + "rank/u/" + outro], **kw)
        cons[ph + ".ilha"] = Con(
            ph + ".ilha", subs=[BASE + "esp/v3/k/#"],
            ao_conectar=lambda c, t=ilha_tp: c.pubb(t, '{"n":"diag","x":12.5,"z":-3.25,"m":"m01"}', True), **kw)
        cons[ph + ".fila"] = Con(ph + ".fila", subs=[BASE + "q3/k/#"], **kw)
        cons[ph + ".partida"] = Con(ph + ".partida", subs=[M + "#"], **kw)
        cons[ph + ".voz"] = Con(ph + ".voz", subs=[V + "#"], **kw)
        cons[ph + ".rank"] = Con(
            ph + ".rank", subs=[BASE + "rank/u/+"],
            ao_conectar=lambda c, t=rank_tp: c.pubb(t, js({"p": 1234, "t": int(time.time())}), True), **kw)
    fluxos = {
        "pA": (Fluxo("pA", M + "s/" + ids["A"], 15, 260, t_ini, t_fim), "A.partida"),
        "pB": (Fluxo("pB", M + "s/" + ids["B"], 15, 260, t_ini, t_fim), "B.partida"),
        "vB": (Fluxo("vB", V + ids["B"], 25, 200, t_ini, t_fim), "B.voz"),
        "sA": (Fluxo("sA", S + "u/%s/in" % ids["B"], 1, 150, t_ini, t_fim), "A.social"),
        "sB": (Fluxo("sB", S + "u/%s/in" % ids["A"], 1, 150, t_ini, t_fim), "B.social"),
    }
    for fl, quem in fluxos.values():
        cons[quem].tarefas.append(fl.tarefa())
    for c in cons.values():
        c.iniciar()
        time.sleep(0.05)
    limite = time.time() + 15.0
    while time.time() < limite and not all(c.vivo for c in cons.values()):
        time.sleep(0.1)
    t_todas = time.time()
    while time.time() < t_end:
        time.sleep(0.2)
    for c in cons.values():
        c.parar = True                       # para tudo junto (fechar uma por uma deixa as outras esperando)
    for c in cons.values():
        c.fechar()

    # ---- 2: conexões ----
    entraram = sum(1 for c in cons.values() if c.primeira and c.primeira["ok"])
    linha("entraram de primeira: %d/12; todas prontas %.1f s depois do começo" % (entraram, t_todas - t_start))
    rtts, quedas, perdidos, pings = [], [], 0, 0
    for nome, c in cons.items():
        p = c.primeira or {}
        perd = c.ping_perdido + sum(1 for x in c.pings if t_end - x > 10.0)
        perdidos += perd
        pings += c.ping_n
        rtts += c.rtt
        q = []
        for tq, mot in c.quedas:
            volta = next((tv + (r["ms"] or 0) / 1000.0 for tv, r in c.voltas if tv >= tq and r["ok"]), None)
            q.append("%.0f s %s%s" % (tq - t_start, mot, ", voltou em %.1f s" % (volta - tq) if volta else
                                      ", não voltou"))
            quedas.append("%s aos %.0f s (%s)" % (nome, tq - t_start, mot))
        ent = ("%s ms" % fms(p.get("ms"))) if p.get("ok") else ("FALHOU: %s" % p.get("erro"))
        linha("%-9s entrou %s | ping %d/%d p50 %s máx %s ms | IP %s | quedas: %s"
              % (nome, ent, len(c.rtt), c.ping_n, fms(pc(c.rtt, 50)), fms(max(c.rtt) if c.rtt else None),
                 p.get("ip") or "-", "; ".join(q) or "nenhuma"))
    peds = []
    for ph, ou in (("A", "B"), ("B", "A")):
        c = cons[ph + ".social"]
        tp = S + "u/%s/on" % ids[ou]
        seq = ["%.0fs:%s" % (m[3] - t_start, status_txt(m[1])) for m in c.msgs if m[0] == tp]
        linha("status de %s visto por %s (lista de amigos): %s" % (ou, ph, " > ".join(seq[:8]) or "NADA"))
        tp = S + "p/%s/%s" % (ids[ph], ids[ou])
        m = next((x for x in c.msgs if x[0] == tp and x[1]), None)
        if m and tp in PEDIDOS:
            peds.append("%s>%s %.1f s" % (ou, ph, m[3] - PEDIDOS[tp]))
            linha("pedido de amizade %s>%s: chegou %.1f s depois de sair (%s)" % (ou, ph, m[3] - PEDIDOS[tp],
                                                                                  "retido" if m[2] else "ao vivo"))
        else:
            peds.append("%s>%s NÃO" % (ou, ph))
            linha("pedido de amizade %s>%s: NÃO chegou%s" % (ou, ph, "" if tp in PEDIDOS else " (nem saiu)"))
    resultado("2-conexoes", "%d/12 entraram; quedas do servidor: %s; PINGRESP p50 %s p95 %s máx %s ms; sem resposta "
              "%d de %d; pedido de amizade %s" % (
                  entraram, ("%d (%s)" % (len(quedas), "; ".join(quedas[:4]))) if quedas else "0", fms(pc(rtts, 50)),
                  fms(pc(rtts, 95)), fms(max(rtts) if rtts else None), perdidos, pings, ", ".join(peds)))

    # ---- 3: entrega ----
    FASE[0] = "3. contas da entrega"
    rotas = [("partida A>B", "pA", "B.partida"), ("partida B>A", "pB", "A.partida"), ("voz B>A", "vB", "A.voz"),
             ("social A>B", "sA", "B.social"), ("social B>A", "sB", "A.social")]
    partes, buracos, fora = [], 0, 0
    for rot, f, rec in rotas:
        fl = fluxos[f][0]
        st = estat(cons[rec].rx.get(f, []), fl.n, t_ini, t_fim)
        buracos += st["buracos"]
        fora += st["fora"]
        env = "%d env" % fl.n + ("" if fl.n >= fl.previstas() * 0.97 else " de %d previstas" % fl.previstas())
        linha("%-11s %2d/s: %s, chegou %s, atraso p50/p95/máx %s/%s/%s ms, fora de ordem %d%s, buracos>2s %d "
              "(maior %.1f s)" % (rot, fl.por_seg, env, fpct(st["pct"]), fms(st["p50"]), fms(st["p95"]),
                                  fms(st["max"]), st["fora"], (", repetidas %d" % st["dup"]) if st["dup"] else "",
                                  st["buracos"], st["maior"]))
        partes.append("%s %s (p95 %s ms)" % (rot, fpct(st["pct"]), fms(st["p95"])))
    ecos = []
    for rot, f, rec in (("partida A", "pA", "A.partida"), ("partida B", "pB", "B.partida"), ("voz B", "vB", "B.voz")):
        st = estat(cons[rec].rx.get(f, []), fluxos[f][0].n, t_ini, t_fim)
        ecos.append("%s %s p50 %s" % (rot, fpct(st["pct"]), fms(st["p50"])))
    linha("ecos (a mensagem voltando para quem mandou): " + " | ".join(ecos))
    resultado("3-entrega", " | ".join(partes) + " | fora de ordem %d | buracos>2s %d" % (fora, buracos))


# =====================================================================================================================
def teste_4():
    cabecalho("4. Mensagem retida (status online, chaves, ranking)")
    tp = BASE + "ret/r"
    RETIDAS.add(tp)
    abertas = []

    def nova(nome):
        c = Con(nome)
        abertas.append(c)
        r = c.conectar()
        if not r["ok"]:
            raise Queda("conexão %s não entrou: %s" % (nome, r["erro"]))
        return c

    try:
        p = nova("ret-pub")
        p.pubb(tp, '{"v":1}', True)
        p.espera(1.0)
        # a) conexão nova assina
        f = nova("ret-a")
        t = time.time()
        f.sub(tp)
        m = f.ate(lambda x: x[0] == tp, 5.0)
        a_ms = (m[3] - t) * 1000.0 if m else None
        linha("conexão nova assina o tópico: " + (("chegou em %s ms%s" % (fms(a_ms), "" if m[2] else
                                                  " (SEM a marca de retida)")) if m else "NÃO chegou em 5 s"))
        # b) com curinga, como os pedidos de amizade guardados (o jogo assina soc/p/<eu>/+)
        peds = [BASE + "ret/p/eu/%d" % i for i in range(3)]
        RETIDAS.update(peds)
        for i, tq in enumerate(peds):
            p.pubb(tq, js({"k": "fr", "from": "x%d" % i}), True)
        p.espera(1.0)
        g = nova("ret-b")
        t = time.time()
        g.sub(BASE + "ret/p/eu/+")
        g.ate(lambda x: len({y[0] for y in g.msgs if y[0] in peds}) >= 3, 5.0)
        got = sorted({y[0]: y[3] for y in g.msgs if y[0] in peds}.values())
        cur = "%d/3%s" % (len(got), (" em %s ms" % fms((got[-1] - t) * 1000.0)) if got else "")
        linha("conexão nova assina com curinga (p/eu/+, 3 pedidos guardados): chegaram " + cur)
        # c) assina de novo na mesma conexão
        t = time.time()
        f.sub(tp)
        m = f.ate(lambda x: x[0] == tp and x[3] >= t, 3.0)
        resub = ("sim, em %s ms" % fms((m[3] - t) * 1000.0)) if m else "NÃO"
        linha("assina de novo na mesma conexão: reenviada? " + resub)
        # d) troca de valor v1 -> v2: conexões que assinam logo depois veem qual?
        hs = [nova("ret-d%d" % i) for i in range(6)]
        t_pub = time.time()
        p.pubb(tp, '{"v":2}', True)
        le_todas([f] + hs, t_pub + 0.3)
        for h in hs[:3]:
            h.sub(tp)
        le_todas([f] + hs, t_pub + 2.5)
        for h in hs[3:]:
            h.sub(tp)
        le_todas([f] + hs, t_pub + 4.0)

        def valor(c):
            m = next((x for x in c.msgs if x[0] == tp), None)
            return "nada" if m is None else ("v2" if b'"v":2' in m[1] else ("v1" if b'"v":1' in m[1] else "?"))

        vivo = next((x for x in f.msgs if x[0] == tp and b'"v":2' in x[1]), None)
        v03 = [valor(h) for h in hs[:3]]
        v25 = [valor(h) for h in hs[3:]]
        linha("trocou v1 > v2: assinante ao vivo recebeu em %s ms; assinaram 0.3 s depois: %s; 2.5 s depois: %s"
              % (fms((vivo[3] - t_pub) * 1000.0) if vivo else "NUNCA", ",".join(v03), ",".join(v25)))
        # e) apagar (retida vazia)
        t_del = time.time()
        p.pubb(tp, b"", True)
        le_todas([f], t_del + 1.0)
        vazia = next((x for x in f.msgs if x[0] == tp and x[3] >= t_del and not x[1]), None)
        k = nova("ret-e")
        k.sub(tp)
        m = k.ate(lambda x: x[0] == tp, 3.0)
        apagou = "sim" if m is None or not m[1] else "NÃO (veio %r)" % m[1][:40]
        linha("apagou (retida vazia): assinante ao vivo recebeu a vazia: %s; conexão nova recebeu: %s"
              % ("sim" if vazia else "não", "nada (apagada)" if m is None else ("vazia" if not m[1] else
                                                                                repr(m[1][:40]))))
        novo_ok = "sim" if all(v == "v2" for v in v03 + v25) else "NÃO (%s / %s)" % (",".join(v03), ",".join(v25))
        resultado("4-retida", "chega em %s ms; com curinga %s; reenviada ao assinar de novo: %s; valor novo visto na "
                              "hora: %s; apagar funciona: %s" % (fms(a_ms) if a_ms is not None else "NUNCA", cur,
                                                                resub.split(",")[0], novo_ok, apagou))
    except Exception as e:
        resultado("4-retida", "não deu para testar: %s" % motivo(e))
    finally:
        for c in abertas:
            c.fechar()


def aviso_silencio(vig, ka, res):
    """conexão com último aviso que para de mandar qualquer coisa mas deixa o socket aberto (celular sem rede)"""
    tp = BASE + "av/mudo%d" % ka
    RETIDAS.add(tp)
    w = Con("mudo%d" % ka, ka=ka, will=(tp, '{"on":0,"w":"ka%d"}' % ka, True))
    try:
        r = w.conectar()
        if not r["ok"]:
            res["txt"] = "keepalive %d: não conectou (%s)" % (ka, r["erro"])
            return
        w.pubb(tp, '{"on":1,"w":"ka%d"}' % ka, True)
        t_ult = time.time()
        esperado = 1.5 * ka
        lim = 3.0 if RAPIDO else esperado + 35.0
        m = aguarda(vig, lambda x: x[0] == tp and b'"on":0' in x[1] and x[3] > t_ult, lim)
        nota = "" if vigia_ok(vig, t_ult) else " (o vigia caiu no meio: não vale)"
        if m:
            try:
                w.espera(1.0)
                sock = "deixou o socket aberto"
            except Exception as e:
                sock = "fechou o socket (%s)" % motivo(e)
            res["s"] = m[3] - t_ult
            res["txt"] = "keepalive %d: aviso chegou %.1f s depois da última mensagem (esperado ~%.0f s); o " \
                         "servidor %s%s" % (ka, res["s"], esperado, sock, nota)
        else:
            res["txt"] = "keepalive %d: aviso NÃO chegou em %.0f s%s%s" % (
                ka, lim, " (o servidor local não tem keepalive nem aviso)" if LOCAL else "", nota)
        res["nota"] = nota
    except Exception as e:
        res["txt"] = "keepalive %d: não deu para testar (%s)" % (ka, motivo(e))
    finally:
        w.abortar()


def teste_5a(vig):
    lim = 2.0 if RAPIDO else 20.0
    cabecalho("5a. Último aviso quando a conexão cai (socket fechado sem DISCONNECT, como o jogo fechado à força)")
    partes = []
    for rot, rst in (("FIN", False), ("RST", True)):
        tp = BASE + "av/queda_" + rot.lower()
        RETIDAS.add(tp)
        w = Con("queda" + rot, ka=40, will=(tp, '{"on":0,"w":"%s"}' % rot, True))
        r = w.conectar()
        if not r["ok"]:
            linha("%s: não conectou (%s)" % (rot, r["erro"]))
            partes.append("%s não conectou" % rot)
            continue
        try:
            w.pubb(tp, '{"on":1,"w":"%s"}' % rot, True)
        except Exception as e:
            linha("%s: caiu antes do teste (%s)" % (rot, motivo(e)))
            partes.append("%s caiu antes" % rot)
            w.abortar()
            continue
        viu = aguarda(vig, lambda x: x[0] == tp and b'"on":1' in x[1], 3.0)
        t_c = time.time()
        w.abortar(rst)
        m = aguarda(vig, lambda x: x[0] == tp and b'"on":0' in x[1] and x[3] >= t_c, lim)
        nota = "" if vigia_ok(vig, t_c - 3.0) else " (o vigia caiu no meio: não vale)"
        if m:
            txt = "%.2f s%s" % (m[3] - t_c, nota)
            if rot == "FIN":            # o aviso ficou guardado (quem abrir a lista de amigos depois vê offline)?
                f = Con("confere")
                g = None
                if f.conectar()["ok"]:
                    f.sub(tp)
                    g = f.ate(lambda x: x[0] == tp, 3.0)
                f.fechar()
                txt += ", ficou retido: " + ("sim" if g and b'"on":0' in g[1] else
                                             ("NÃO (retido: %r)" % g[1][:40] if g else "NÃO (nada)"))
            linha("%s: aviso chegou em %s" % (rot, txt))
            partes.append("%s %s" % (rot, txt))
        else:
            linha("%s: aviso NÃO chegou em %.0f s%s%s" % (rot, lim, " (o servidor local não manda aviso)" if LOCAL
                                                        else "", nota))
            partes.append("%s NÃO chegou em %.0f s%s" % (rot, lim, nota))
        if not viu:
            linha("   (o vigia nem viu o on:1 antes do corte)")
    resultado("5a-aviso-queda", "; ".join(partes))


def teste_5c(vig):
    rodadas = 1 if RAPIDO else 3
    jan = 1.5 if RAPIDO else 4.0
    cabecalho("5c. A mesma id entra de novo (o jogo reconecta com a mesma id; a conexão velha pode estar viva)")
    tot = collections.Counter()
    for k in range(rodadas):
        FASE[0] = "5c. rodada %d" % (k + 1)
        tp = BASE + "av/troca%d" % k
        RETIDAS.add(tp)
        cid = "dzdiag_" + sorteio(8)
        velha = Con("velha", cid=cid, ka=40, will=(tp, '{"on":0,"w":"velha"}', True), ping_s=20.0)
        r = velha.conectar()
        if not r["ok"]:
            linha("r%d: a velha não conectou (%s)" % (k + 1, r["erro"]))
            continue
        velha.pubb(tp, '{"on":1,"w":"velha"}', True)
        velha.iniciar()
        aguarda(vig, lambda x: x[0] == tp and b'"velha"' in x[1], 3.0)
        time.sleep(0.5)
        nova = Con("nova", cid=cid, ka=40, will=(tp, '{"on":0,"w":"nova"}', True), ping_s=20.0)
        t0 = time.time()
        r2 = nova.conectar()
        t_ack = time.time()
        if not r2["ok"]:
            linha("r%d: a nova (mesma id) NÃO entrou: %s" % (k + 1, r2["erro"]))
            velha.fechar()
            continue
        nova.pubb(tp, '{"on":1,"w":"nova"}', True)        # o jogo publica o "on":1 logo que entra
        nova.iniciar()
        time.sleep(jan)
        tot["rodadas"] += 1
        ms = [m for m in vig.msgs[:] if m[0] == tp and m[3] >= t0]
        av = next((m for m in ms if b'"on":0' in m[1] and b'"velha"' in m[1]), None)
        on = next((m for m in ms if b'"on":1' in m[1] and b'"nova"' in m[1]), None)
        if velha.quedas:
            tot["fechou"] += 1
            fech = "velha derrubada %+.2f s (%s)" % (velha.quedas[0][0] - t_ack, velha.quedas[0][1])
        else:
            fech = "a velha CONTINUA aberta"
        if av:
            tot["aviso"] += 1
            ordem = "sem o on:1 novo no vigia"
            if on:
                ordem = "DEPOIS do on:1 novo" if av[3] > on[3] else "antes do on:1 novo"
                tot["depois"] += av[3] > on[3]
            avt = "SIM %+.2f s, %s" % (av[3] - t_ack, ordem)
        else:
            avt = "não"
        f = Con("confere")
        g = None
        if f.conectar()["ok"]:
            f.sub(tp)
            g = f.ate(lambda x: x[0] == tp, 3.0)
        f.fechar()
        if g is None:
            fim = "nada guardado"
        elif b'"on":1' in g[1] and b'"nova"' in g[1]:
            fim = "online (certo)"
            tot["online"] += 1
        elif b'"on":0' in g[1]:
            fim = "OFFLINE (%s)" % ("aviso velho por cima" if b'"velha"' in g[1] else "aviso da nova")
            tot["offline"] += 1
        else:
            fim = repr(g[1][:40])
        nv = "sim" if nova.vivo and not nova.quedas else "NÃO (%s)" % (nova.quedas[0][1] if nova.quedas else "?")
        nota = "" if vigia_ok(vig, t0 - 3.0) else " | o vigia caiu no meio: não vale"
        linha("r%d: %s | aviso velho chegou: %s | guardado no fim: %s | a nova segue conectada: %s%s"
              % (k + 1, fech, avt, fim, nv, nota))
        if not nova.vivo or nova.quedas:
            tot["nova_caiu"] += 1
        nova.fechar()
        velha.fechar()
    n = tot["rodadas"]
    if not n:
        resultado("5c-aviso-troca", "não deu para testar (conexões não entraram)")
        return
    resultado("5c-aviso-troca", "aviso velho entregue %d/%d (depois do on:1 novo em %d) | status guardado no fim: "
                                "online %d, OFFLINE %d de %d | servidor fecha a conexão velha %d/%d%s"
              % (tot["aviso"], n, tot["depois"], tot["online"], tot["offline"], n, tot["fechou"], n,
                 (" | a nova caiu %d/%d" % (tot["nova_caiu"], n)) if tot["nova_caiu"] else ""))


def teste_6():
    dur = 3.0 if RAPIDO else 10.0
    cabecalho("6. Vazão de uma conexão: 50 msg/s (~250 bytes) por %d s, outra conexão assinando" % dur)
    tp = BASE + "vazao/x"
    s, p = Con("vazao-sub"), Con("vazao-pub")
    try:
        rs, rp = s.conectar(), p.conectar()
        if not (rs["ok"] and rp["ok"]):
            resultado("6-vazao", "não conectou: %s" % (rs["erro"] or rp["erro"]))
            return
        s.sub(tp)
        s.iniciar()
        t_ini = time.time() + 1.0
        t_fim = t_ini + dur
        fl = Fluxo("v50", tp, 50, 250, t_ini, t_fim)
        p.tarefas.append(fl.tarefa())
        p.iniciar()
        while time.time() < t_fim + 3.0:
            time.sleep(0.1)
        s._para_linha()
        p._para_linha()
        st = estat(s.rx.get("v50", []), fl.n, t_ini, t_fim)
        quedas = ["quem manda: " + m for _, m in p.quedas] + ["quem assina: " + m for _, m in s.quedas]
        perda = (" | 1a perda na msg %d (~%.1f s)" % (st["falta1"], st["falta1"] / 50.0)) if st["falta1"] is not None \
            else ""
        linha("enviadas %d, chegaram %d (%s), atraso p50 %s p95 %s máx %s ms, fora de ordem %d, buracos>2s %d%s"
              % (fl.n, st["rec"], fpct(st["pct"]), fms(st["p50"]), fms(st["p95"]), fms(st["max"]), st["fora"],
                 st["buracos"], perda))
        resultado("6-vazao", "50 msg/s por %d s: %d/%d (%s), atraso p50 %s p95 %s máx %s ms; quedas: %s"
                  % (dur, st["rec"], fl.n, fpct(st["pct"]), fms(st["p50"]), fms(st["p95"]), fms(st["max"]),
                     "; ".join(quedas) or "nenhuma"))
    finally:
        s.fechar()
        p.fechar()


def fase_4_6():
    FASE[0] = "4-6. vigia dos avisos"
    vig = Con("vigia", ping_s=20.0, subs=[BASE + "av/#"], reconectar=True)       # caiu: volta e assina de novo
    r = vig.conectar()
    if not r["ok"]:
        r = vig.conectar()
    if r["ok"]:
        vig.sub(BASE + "av/#")
        vig.espera(0.5)
        vig.iniciar()
    else:
        print("\n   (a conexão que vigia os avisos não entrou: %s)" % r["erro"], flush=True)
        vig = None
    res40, res10 = {}, {}
    th40 = None
    if vig:                     # o keepalive do jogo (40 s: ~60 s até o aviso) corre por trás do 4, 5a, 5c e 6
        th40 = threading.Thread(target=aviso_silencio, args=(vig, 40, res40), daemon=True)
        th40.start()
    seguro("4-retida", teste_4)
    if vig:
        seguro("5a-aviso-queda", teste_5a, vig)
        seguro("5c-aviso-troca", teste_5c, vig)
    else:
        resultado("5a-aviso-queda", "não testado (o vigia não conectou)")
        resultado("5c-aviso-troca", "não testado (o vigia não conectou)")
    seguro("6-vazao", teste_6)
    if not vig:
        resultado("5b-aviso-silencio", "não testado (o vigia não conectou)")
        return
    cabecalho("5b. Último aviso de um celular mudo (para de mandar tudo, socket aberto, como sem rede)")
    aviso_silencio(vig, 10, res10)
    linha(res10.get("txt", "keepalive 10: erro"))
    FASE[0] = "5b. esperando o keepalive 40"
    th40.join(max(1.0, min(100.0, resta() - 10.0)))
    linha(res40.get("txt", "keepalive 40: ainda esperando (sem resposta a tempo)"))
    partes = []
    for ka, rr in ((10, res10), (40, res40)):
        partes.append(("keepalive %d -> %.1f s (esperado ~%.0f)%s" % (ka, rr["s"], 1.5 * ka, rr.get("nota", "")))
                      if "s" in rr else ("keepalive %d -> NÃO chegou%s" % (ka, rr.get("nota", ""))))
    resultado("5b-aviso-silencio", "; ".join(partes))
    if vig.quedas:
        linha("(o vigia dos avisos caiu %d vez(es): %s)" % (len(vig.quedas), "; ".join(m for _, m in vig.quedas[:3])))
    vig.fechar()


def limpeza():
    """apaga as retidas que este teste deixou no servidor público"""
    FASE[0] = "limpeza"
    c = Con("limpeza")
    if c.conectar()["ok"]:
        for tp in sorted(RETIDAS):
            c.pubb(tp, b"", True)
        c.espera(1.0)
    c.fechar()


def main():
    threading.Thread(target=vigia_tempo, daemon=True).start()
    print("== Teste do jogo no servidor MQTT %s:%d%s (WebSocket%s), tráfego de 2 celulares na mesma Wi-Fi"
          % (HOST, PORT, PATH, "" if LOCAL else " seguro"))
    print("   tópicos %s... | ids dzdiag_...%s" % (BASE, " | MODO RÁPIDO" if RAPIDO else ""), flush=True)
    if not seguro("0-conexao", teste_0):
        for t in ("1-rajada", "2-conexoes", "3-entrega", "4-retida", "5a-aviso-queda", "5b-aviso-silencio",
                  "5c-aviso-troca", "6-vazao"):
            resultado(t, "não testado (sem conexão com o servidor)")
        return
    seguro("1-rajada", teste_1)
    seguro(("2-conexoes", "3-entrega"), teste_2_3)
    fase_4_6()
    try:
        limpeza()
    except Exception:
        pass
    print("\n== fim em %d s" % (time.time() - T0), flush=True)


if __name__ == "__main__":
    main()
