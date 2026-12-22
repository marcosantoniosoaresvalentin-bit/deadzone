#!/usr/bin/env python3
"""O que cada servidor MQTT público aceita hoje: assinatura com curinga (+ e #), mensagem retida, muitas
assinaturas, ritmo de mensagens, e se a conexão continua viva. Usa o cliente do mqtt_diag.py."""
import os, sys, time, struct, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_diag as D

LOCAL = os.environ.get("DZ_LOCAL", "")
SERVIDORES = [
    ("emqx EUA", "44.227.136.32", 8084, "/mqtt", "broker.emqx.io"),
    ("emqx Europa", "54.246.5.169", 8084, "/mqtt", "broker.emqx.io"),
    ("emqx IP antigo", "44.232.241.40", 8084, "/mqtt", "broker.emqx.io"),
    ("hivemq", "broker.hivemq.com", 8884, "/mqtt", "broker.hivemq.com"),
    ("mosquitto", "test.mosquitto.org", 8081, "/mqtt", "test.mosquitto.org"),
    ("eclipse", "mqtt.eclipseprojects.io", 443, "/mqtt", "mqtt.eclipseprojects.io"),
]
if LOCAL:
    SERVIDORES = [("local", "127.0.0.1", int(LOCAL), "/mqtt", "")]
PADROES = ["dz3d/diag/a/b", "dz3d/diag/a/+", "dz3d/diag/+/b", "dz3d/diag/a/#", "dz3d/diag/#",
           "dz3d/g1/rank/u/+", "dz3d/g1/soc/u/+/on", "dz3d/g1/esp/v3/br_solo_r/#", "dz3d/g1/m3/+/+/hi", "#"]


def cli(srv, timeout=10.0):
    nome, alvo, porta, path, sni = srv
    D.PORT = porta
    D.PATH = path
    c = D.Cli(alvo, nome_tls=sni or alvo, timeout=timeout)
    c.suback = None
    c.puback = False
    return c


def espera(c, segundos):
    fim = time.time() + segundos
    while time.time() < fim:
        c._ler(0.25)


def teste_sub(srv, p):
    try:
        c = cli(srv)
    except Exception as e:
        return "não conectou: " + str(e)[:60]
    try:
        c.sub(p)
        espera(c, 2.0)
        c.ping()
        espera(c, 1.5)
        cod = c.suback
        c.close()
        return ("SUBACK %s" % cod if cod is not None else "sem SUBACK") + ", conexão viva"
    except Exception as e:
        return "CAIU (%s), SUBACK antes: %s" % (str(e)[:50], c.suback)


def teste_retida(srv, qos, curinga):
    tp = "dz3d/diag/r%d/%s" % (qos, os.urandom(4).hex())
    try:
        a = cli(srv)
        body = a._str(tp)
        if qos:
            body += struct.pack(">H", 7)
        body += json.dumps({"r": qos}).encode()
        a._pkt(0x30 | (qos << 1) | 1, body)
        espera(a, 1.5)
        pa = a.puback
        a.close()
        time.sleep(1.0)
        b = cli(srv)
        b.sub(tp.rsplit("/", 1)[0] + "/+" if curinga else tp)
        espera(b, 3.0)
        got = [m for m in b.msgs if m[0] == tp]
        b.close()
        z = cli(srv)
        z.pub(tp, None, retain=True)
        espera(z, 0.5)
        z.close()
        r = "volta" if got else "NÃO volta"
        if got and not got[0][2]:
            r += " (sem a marca de retida)"
        return r + (" | PUBACK ok" if qos and pa else (" | sem PUBACK" if qos else ""))
    except Exception as e:
        return "erro " + str(e)[:70]


def teste_muitas(srv, n):
    try:
        c = cli(srv)
        for i in range(n):
            c.sub("dz3d/diag/muitas/%d/on" % i)
        espera(c, 2.5)
        c.ping()
        espera(c, 1.0)
        c.close()
        return "ok, conexão viva"
    except Exception as e:
        return "CAIU: " + str(e)[:60]


def teste_ritmo(srv, por_seg, segundos):
    tp = "dz3d/diag/ritmo/" + os.urandom(3).hex()
    try:
        s = cli(srv)
        s.sub(tp)
        espera(s, 1.0)
        p = cli(srv)
        n = int(por_seg * segundos)
        t0 = time.time()
        for i in range(n):
            p.pub(tp, {"i": i, "pad": "x" * 200})
            alvo = t0 + (i + 1) / por_seg
            while time.time() < alvo:
                p._ler(0.01)
                s._ler(0.0001)
        espera(s, 2.0)
        got = len([m for m in s.msgs if m[0] == tp])
        vivo = "viva"
        try:
            p.ping()
            espera(p, 1.0)
        except Exception as e:
            vivo = "CAIU (" + str(e)[:40] + ")"
        p.close()
        s.close()
        return "%d de %d chegaram, conexão de quem manda: %s" % (got, n, vivo)
    except Exception as e:
        return "erro " + str(e)[:70]


def main():
    for srv in SERVIDORES:
        print("\n== %s (%s:%d)" % (srv[0], srv[1], srv[2]), flush=True)
        try:
            c = cli(srv)
            print("   conectou em %d ms, CONNACK %s" % (c.ms, c.connack), flush=True)
            c.close()
        except Exception as e:
            print("   NÃO conectou:", str(e)[:100], flush=True)
            continue
        for p in PADROES:
            print("   assinar %-30s %s" % (p, teste_sub(srv, p)), flush=True)
        for q in (0, 1):
            for cur in (False, True):
                print("   retida QoS%d %-22s %s" % (q, "(assina com curinga)" if cur else "(assina o tópico)",
                                                  teste_retida(srv, q, cur)), flush=True)
        for n in (10, 40, 120):
            print("   %3d assinaturas numa conexão: %s" % (n, teste_muitas(srv, n)), flush=True)
        for r in (5, 20, 50):
            print("   ritmo %2d msg/s por 4 s: %s" % (r, teste_ritmo(srv, r, 4)), flush=True)


if __name__ == "__main__":
    main()
