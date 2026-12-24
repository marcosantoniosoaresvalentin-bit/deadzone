#!/usr/bin/env python3
"""Diagnóstico da rede do jogo (servidor MQTT público por WebSocket seguro), rodado no CI com internet direta.
Só biblioteca padrão. Mede: DNS, conexão pelo nome e por cada IP (com o nome do servidor no TLS, como o jogo faz),
se mensagens passam entre as regiões do servidor (EUA x Europa), se mensagens retidas aparecem nas duas, e o
tráfego do jogo (quantos jogadores e salas aparecem em cada região). Não imprime nomes de jogadores."""
import base64, json, os, socket, ssl, struct, sys, threading, time

HOST = "broker.emqx.io"
PORT = 8084
LOCAL = os.environ.get("DZ_LOCAL", "")      # teste do próprio script: "porta" de um servidor local sem TLS
if LOCAL:
    HOST = "127.0.0.1"
    PORT = int(LOCAL)
PATH = "/mqtt"
VELHOS = [] if os.environ.get("DZ_LOCAL") else ["44.232.241.40", "34.243.217.54"]
CONTA = os.environ.get("DZ_CONTA", "")


class Cli:
    def __init__(self, alvo, nome_tls=HOST, cid=None, timeout=8.0):
        self.alvo = alvo
        self.cid = cid or ("dzdiag_" + base64.b32encode(os.urandom(5)).decode().lower())
        t0 = time.time()
        raw = socket.create_connection((alvo, PORT), timeout=timeout)
        if LOCAL:
            self.s = raw
        else:
            ctx = ssl.create_default_context()
            self.s = ctx.wrap_socket(raw, server_hostname=nome_tls)
        self.tls_ms = int((time.time() - t0) * 1000)
        key = base64.b64encode(os.urandom(16)).decode()
        host_hdr = "%s:%d" % (alvo, PORT)
        req = ("GET %s HTTP/1.1\r\nHost: %s\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
               "Sec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Protocol: mqtt\r\n\r\n") % (PATH, host_hdr, key)
        self.s.sendall(req.encode())
        resp = b""
        while b"\r\n\r\n" not in resp:
            ch = self.s.recv(4096)
            if not ch:
                raise RuntimeError("fechou no aperto de mão do WebSocket")
            resp += ch
        head, rest = resp.split(b"\r\n\r\n", 1)
        st = head.split(b"\r\n")[0].decode(errors="replace")
        if " 101 " not in st:
            raise RuntimeError("WebSocket recusado: " + st)
        self.wbuf = bytearray(rest)   # bytes do WebSocket ainda não lidos
        self.mbuf = bytearray()       # bytes do MQTT ainda não lidos
        self.pid = 1
        self.msgs = []
        self.connack = None
        body = self._str("MQTT") + bytes([4, 2, 0, 60]) + self._str(self.cid)
        self._pkt(0x10, body)
        fim = time.time() + timeout
        while self.connack is None and time.time() < fim:
            self._ler(0.3)
        if self.connack is None:
            raise RuntimeError("sem CONNACK")
        self.ms = int((time.time() - t0) * 1000)

    @staticmethod
    def _str(s):
        b = s.encode()
        return struct.pack(">H", len(b)) + b

    @staticmethod
    def _vl(n):
        out = bytearray()
        while True:
            b = n % 128
            n //= 128
            if n:
                b |= 128
            out.append(b)
            if not n:
                return bytes(out)

    def _ws(self, payload, op=0x2):
        hdr = bytearray([0x80 | op])
        n = len(payload)
        if n < 126:
            hdr.append(0x80 | n)
        elif n < 65536:
            hdr.append(0x80 | 126)
            hdr += struct.pack(">H", n)
        else:
            hdr.append(0x80 | 127)
            hdr += struct.pack(">Q", n)
        m = os.urandom(4)
        hdr += m
        self.s.sendall(bytes(hdr) + bytes(b ^ m[i % 4] for i, b in enumerate(payload)))

    def _pkt(self, head, body):
        self._ws(bytes([head]) + self._vl(len(body)) + body)

    def sub(self, topic):
        self.pid = self.pid % 60000 + 1
        self._pkt(0x82, struct.pack(">H", self.pid) + self._str(topic) + b"\x00")

    def pub(self, topic, data, retain=False):
        body = self._str(topic) + (json.dumps(data).encode() if data else b"")
        self._pkt(0x30 | (1 if retain else 0), body)

    def ping(self):
        self._pkt(0xC0, b"")

    def close(self):
        try:
            self._pkt(0xE0, b"")
            self.s.close()
        except Exception:
            pass

    def _ler(self, t):
        self.s.settimeout(t)
        try:
            ch = self.s.recv(65536)
            if not ch:
                raise RuntimeError("conexão fechada pelo servidor")
            self.wbuf += ch
        except socket.timeout:
            pass
        # quadros do WebSocket
        while len(self.wbuf) >= 2:
            b0, b1 = self.wbuf[0], self.wbuf[1]
            op = b0 & 0x0F
            n = b1 & 0x7F
            i = 2
            if n == 126:
                if len(self.wbuf) < 4:
                    break
                n = struct.unpack(">H", self.wbuf[2:4])[0]
                i = 4
            elif n == 127:
                if len(self.wbuf) < 10:
                    break
                n = struct.unpack(">Q", self.wbuf[2:10])[0]
                i = 10
            mk = None
            if b1 & 0x80:
                mk = self.wbuf[i:i + 4]
                i += 4
            if len(self.wbuf) < i + n:
                break
            pl = bytes(self.wbuf[i:i + n])
            if mk:
                pl = bytes(b ^ mk[k % 4] for k, b in enumerate(pl))
            del self.wbuf[:i + n]
            if op in (0x0, 0x2):
                self.mbuf += pl
            elif op == 0x8:
                raise RuntimeError("servidor fechou o WebSocket")
            elif op == 0x9:
                self._ws(pl, 0xA)
        # pacotes MQTT
        while len(self.mbuf) >= 2:
            mult, ln, i, ok = 1, 0, 1, False
            while i < len(self.mbuf) and i < 5:
                b = self.mbuf[i]
                ln += (b & 127) * mult
                mult *= 128
                i += 1
                if not b & 128:
                    ok = True
                    break
            if not ok or len(self.mbuf) < i + ln:
                break
            head = self.mbuf[0]
            body = bytes(self.mbuf[i:i + ln])
            del self.mbuf[:i + ln]
            k = head >> 4
            if k == 2:
                self.connack = body[1] if len(body) > 1 else -1
            elif k == 9:
                self.suback = list(body[2:])
            elif k == 4:
                self.puback = True
            elif k == 3:
                tl = struct.unpack(">H", body[:2])[0]
                topic = body[2:2 + tl].decode(errors="replace")
                off = 2 + tl + (2 if (head >> 1) & 3 else 0)
                self.msgs.append((topic, body[off:], bool(head & 1), time.time()))

    def poll(self, segundos):
        fim = time.time() + segundos
        ult_ping = time.time()
        while time.time() < fim:
            self._ler(0.25)
            if time.time() - ult_ping > 20:
                self.ping()
                ult_ping = time.time()
        out, self.msgs = self.msgs, []
        return out


def resolve(nome):
    ips = []
    for fam, _, _, _, sa in socket.getaddrinfo(nome, PORT, socket.AF_INET, socket.SOCK_STREAM):
        if sa[0] not in ips:
            ips.append(sa[0])
    return ips


def teste_conexoes(ips):
    print("\n== 2. Conexão (TLS com o nome do servidor + WebSocket + MQTT CONNECT)")
    for rot, alvo in [("pelo nome", HOST)] + [("IP do DNS " + ip, ip) for ip in ips] + [("IP antigo " + ip, ip) for ip in VELHOS]:
        try:
            c = Cli(alvo, timeout=8.0)
            print("  OK   %-28s TLS %4d ms, pronto %4d ms, CONNACK rc=%s" % (rot, c.tls_ms, c.ms, c.connack))
            c.close()
        except Exception as e:
            print("  FALHA %-27s %s: %s" % (rot, type(e).__name__, str(e)[:90]))


def teste_regioes(ips):
    print("\n== 3. Mensagem de uma região chega na outra? (A assina, B publica)")
    base = "dz3d/diag/" + base64.b32encode(os.urandom(5)).decode().lower()
    for ia in ips:
        for ib in ips:
            try:
                a = Cli(ia)
                b = Cli(ib)
                tp = base + "/x_" + ia.replace(".", "_") + "_" + ib.replace(".", "_")
                a.sub(tp)
                a.poll(1.5)
                for k in range(5):
                    b.pub(tp, {"k": k})
                    time.sleep(0.2)
                got = [m for m in a.poll(4.0) if m[0] == tp]
                lat = ""
                print("  A em %-15s  B em %-15s  chegaram %d de 5" % (ia, ib, len(got)))
                a.close()
                b.close()
            except Exception as e:
                print("  A em %s B em %s: erro %s" % (ia, ib, e))
    print("\n== 4. Mensagem RETIDA publicada numa região aparece na outra?")
    for ia in ips:
        try:
            tp = base + "/ret_" + ia.replace(".", "_")
            a = Cli(ia)
            a.pub(tp, {"r": 1}, retain=True)
            a.poll(1.0)
            a.close()
            time.sleep(1.5)
            for ib in ips:
                b = Cli(ib)
                b.sub(tp)
                got = [m for m in b.poll(3.0) if m[0] == tp]
                print("  retida em %-15s -> vista em %-15s: %s" % (ia, ib, "SIM" if got else "não"))
                b.close()
            c = Cli(ia)
            c.pub(tp, {}, retain=True)       # apaga
            c.poll(0.5)
            c.close()
        except Exception as e:
            print("  retida em %s: erro %s" % (ia, e))


def observa(ip, segundos, res):
    """tráfego do jogo nesta região: jogadores com status retido, cartões, ilha de espera (salas e estados)"""
    r = {"on": 0, "on1": 0, "on_1h": 0, "on_24h": 0, "rank": 0, "rank_24h": 0, "esp_ids": set(), "esp_salas": set(),
         "esp_chaves": {}, "soc_in": 0, "m3": 0, "conta": {}, "erro": ""}
    try:
        c = Cli(ip)
        for tp in ["dz3d/g1/soc/u/+/on", "dz3d/g1/rank/u/+", "dz3d/g1/esp/v3/#", "dz3d/g1/soc/u/+/in", "dz3d/g1/m3/+/+/hi",
                   "dz3d/g1/q3/#"]:
            c.sub(tp)
        if CONTA:
            c.sub("dz3d/g1/soc/u/%s/#" % CONTA)
        agora = time.time()
        fim = time.time() + segundos
        while time.time() < fim:
            for topic, pl, ret, t in c.poll(5.0):
                try:
                    d = json.loads(pl.decode()) if pl else {}
                except Exception:
                    d = {}
                if not isinstance(d, dict):
                    d = {}
                if CONTA and topic.startswith("dz3d/g1/soc/u/%s/" % CONTA):
                    k = topic.split("/")[-1]
                    if k in ("on", "card"):
                        r["conta"][k] = {x: d.get(x) for x in ("on", "g", "t", "b", "lvl") if x in d}
                if topic.startswith("dz3d/g1/soc/u/") and topic.endswith("/on"):
                    if ret and d:
                        r["on"] += 1
                        if int(d.get("on", 0)) == 1:
                            r["on1"] += 1
                        tt = float(d.get("t", 0) or 0)
                        if agora - tt < 3600:
                            r["on_1h"] += 1
                        if agora - tt < 86400:
                            r["on_24h"] += 1
                elif topic.startswith("dz3d/g1/rank/u/"):
                    if ret and d:
                        r["rank"] += 1
                        if agora - float(d.get("t", 0) or 0) < 86400:
                            r["rank_24h"] += 1
                elif topic.startswith("dz3d/g1/esp/v3/"):
                    p = topic.split("/")
                    if len(p) >= 6:
                        chave = p[4]
                        r["esp_chaves"][chave] = r["esp_chaves"].get(chave, 0) + 1
                        if p[5] == "s":
                            r["esp_ids"].add(p[-1])
                        elif p[5] == "room":
                            r["esp_salas"].add(p[-1])
                elif topic.endswith("/in"):
                    r["soc_in"] += 1
                else:
                    r["m3"] += 1
        c.close()
    except Exception as e:
        r["erro"] = str(e)
    res[ip] = r


def main():
    print("== 1. DNS de", HOST)
    ips = resolve(HOST)
    print("  ", ips)
    try:
        print("   CNAME/nomes:", socket.gethostbyname_ex(HOST))
    except Exception as e:
        print("   ", e)
    teste_conexoes(ips)
    teste_regioes(ips)
    seg = int(os.environ.get("DZ_OBS", "120"))
    print("\n== 5. Tráfego do jogo em cada região (%d s olhando as duas ao mesmo tempo)" % seg)
    res = {}
    th = [threading.Thread(target=observa, args=(ip, seg, res)) for ip in ips]
    for t in th:
        t.start()
    for t in th:
        t.join()
    for ip in ips:
        r = res.get(ip, {})
        if r.get("erro"):
            print("  %s: erro %s" % (ip, r["erro"]))
            continue
        print("  %s: status retidos %d (online agora %d, vistos 1h %d, 24h %d) | ranking retidos %d (24h %d)"
              % (ip, r["on"], r["on1"], r["on_1h"], r["on_24h"], r["rank"], r["rank_24h"]))
        print("     ilha de espera: %d jogadores, %d salas, chaves %s | pedidos/convites ao vivo %d | partidas %d"
              % (len(r["esp_ids"]), len(r["esp_salas"]), r["esp_chaves"], r["soc_in"], r["m3"]))
        if CONTA:
            print("     conta do dono:", json.dumps(r["conta"]))


if __name__ == "__main__":
    if CONTA in ("jogo", "taxa", "taxa2", "taxa3", "voz3", "ip"):   # jogo: tráfego do jogo; taxa*: vazão; voz3: voz
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # nova; ip: limite por conexão ou endereço
        try:
            if CONTA == "ip":
                import mqtt_ip
                mqtt_ip.main()
            elif CONTA == "voz3":
                import mqtt_voz3
                mqtt_voz3.main()
            elif CONTA == "taxa3":
                import mqtt_taxa3
                mqtt_taxa3.main()
            elif CONTA == "taxa2":
                import mqtt_taxa2
                mqtt_taxa2.main()
            elif CONTA == "taxa":
                import mqtt_taxa
                mqtt_taxa.main()
            else:
                import mqtt_jogo
                mqtt_jogo.main()
        except BaseException:
            import traceback
            traceback.print_exc()
        sys.stdout.flush()
        os._exit(0)
    main()
