#!/usr/bin/env python3
"""Limites de vazão do servidor MQTT público do jogo (broker.hivemq.com, WebSocket seguro 8884). Roda no lugar do
diagnóstico normal quando o mqtt_diag.py recebe DZ_CONTA=taxa. Só biblioteca padrão; tópicos dz3d/diag/<sorteio>/ e
ids dzdiag_<sorteio> (nenhuma conta, nome ou e-mail). Cada teste termina com uma linha "RESULTADO <teste>: ...".

 1 quem manda: 1 conexão mandando 6, 9, 12 e 20 msg/s (200 bytes) por 6 s, outra assinando (ping a cada 1 s em quem manda)
 2 quem recebe: 3 conexões mandando 6 msg/s cada para 1 conexão (18 msg/s chegando nela)
 3 tamanho: 6 msg/s com 1500 e com 4000 bytes (9 e 24 KB/s)
 4 rajada: 25 mensagens de uma vez, depois parada
 5 duas conexões do mesmo IP mandando 9 msg/s cada ao mesmo tempo
 6 um tópico x vários: 15 msg/s divididas em 3 tópicos (5 cada) numa conexão
 7 recebe muito: 1 conexão mandando 8 msg/s para 4 assinantes (cada um recebe 8/s) + 1 assinante de 3 fluxos de 8/s"""
import os, sys, time, threading, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_jogo as J  # noqa: E402

BASE = J.BASE


def con(nome, ping=0.0):
    c = J.Con(nome, ping_s=ping)
    r = c.conectar()
    if not r["ok"]:
        raise RuntimeError("%s não conectou: %s" % (nome, r["erro"]))
    return c


def fechar(*cs):
    for c in cs:
        try:
            c.fechar()
        except Exception:
            pass


def rtt_txt(c):
    r = c.rtt[:]
    return "ping %d/%d p50 %s máx %s ms" % (len(r), c.ping_n, J.fms(J.pc(r, 50)), J.fms(max(r) if r else None))


def roda(pubs, subs, fluxos, dur, extra=1.5):
    """pubs: [(con, [Fluxo...])]; subs: [con]; espera dur + extra s depois de iniciar tudo"""
    for s in subs:
        s.iniciar()
    for p, fls in pubs:
        for fl in fls:
            p.tarefas.append(fl.tarefa())
        p.iniciar()
    fim = time.time() + dur + extra
    while time.time() < fim:
        time.sleep(0.05)
    for c in subs + [p for p, _ in pubs]:
        c._para_linha()


def txt_fluxo(s, fl):
    st = J.estat(s.rx.get(fl.nome, []), fl.n, fl.t_ini, fl.t_fim)
    return "%s: env %d/%d, chegou %s, atraso p50 %s p95 %s máx %s ms" % (
        fl.nome, fl.n, fl.previstas(), J.fpct(st["pct"]), J.fms(st["p50"]), J.fms(st["p95"]), J.fms(st["max"]))


def teste_1():
    J.cabecalho("1. Quem manda: 6, 9, 12 e 20 msg/s (200 bytes) por 6 s")
    partes = []
    for taxa in (6, 9, 12, 20):
        s, p = con("t1-sub-%d" % taxa), con("t1-pub-%d" % taxa, ping=1.0)
        try:
            tp = BASE + "taxa/t1/%d" % taxa
            s.sub(tp)
            t0 = time.time() + 1.0
            fl = J.Fluxo("r%d" % taxa, tp, taxa, 200, t0, t0 + 6.0)
            roda([(p, [fl])], [s], [fl], 7.0, 4.0)
            t = txt_fluxo(s, fl) + " | " + rtt_txt(p)
            J.linha(t)
            partes.append(t)
        finally:
            fechar(s, p)
    J.resultado("1-quem-manda", " || ".join(partes))


def teste_2():
    J.cabecalho("2. Quem recebe: 3 conexões x 6 msg/s para 1 conexão (18/s chegando)")
    s = con("t2-sub", ping=1.0)
    ps = []
    try:
        ps = [con("t2-pub%d" % i) for i in range(3)]
        t0 = time.time() + 1.0
        fls = []
        for i, p in enumerate(ps):
            tp = BASE + "taxa/t2/%d" % i
            s.sub(tp)
            fls.append(J.Fluxo("f%d" % i, tp, 6, 200, t0, t0 + 8.0))
        roda([(p, [fl]) for p, fl in zip(ps, fls)], [s], fls, 9.0, 4.0)
        partes = [txt_fluxo(s, fl) for fl in fls]
        for t in partes:
            J.linha(t)
        J.resultado("2-quem-recebe", " | ".join(partes) + " | assinante " + rtt_txt(s))
    finally:
        fechar(s, *ps)


def teste_3():
    J.cabecalho("3. Tamanho: 6 msg/s com 1500 e 4000 bytes")
    partes = []
    for tam in (1500, 4000):
        s, p = con("t3-sub-%d" % tam), con("t3-pub-%d" % tam, ping=1.0)
        try:
            tp = BASE + "taxa/t3/%d" % tam
            s.sub(tp)
            t0 = time.time() + 1.0
            fl = J.Fluxo("b%d" % tam, tp, 6, tam, t0, t0 + 6.0)
            roda([(p, [fl])], [s], [fl], 7.0, 4.0)
            t = txt_fluxo(s, fl) + " | " + rtt_txt(p)
            J.linha(t)
            partes.append(t)
        finally:
            fechar(s, p)
    J.resultado("3-tamanho", " || ".join(partes))


def teste_4():
    J.cabecalho("4. Rajada: 25 mensagens de uma vez")
    s, p = con("t4-sub"), con("t4-pub")
    try:
        tp = BASE + "taxa/t4"
        s.sub(tp)
        s.iniciar()
        time.sleep(1.0)
        t0 = time.time()
        for i in range(25):
            p.pubb(tp, ('{"s":"raj","i":%d,"t":%.4f,"p":"%s"}' % (i, time.time(), "x" * 150)).encode())
        fim = time.time() + 12.0
        while time.time() < fim and len(s.rx.get("raj", [])) < 25:
            time.sleep(0.05)
        s._para_linha()
        ch = s.rx.get("raj", [])
        cheg = sorted(tc - t0 for _, _, tc in ch)
        marcos = []
        for k in (5, 10, 15, 20, 25):
            if len(cheg) >= k:
                marcos.append("%d em %d ms" % (k, cheg[k - 1] * 1000))
        J.resultado("4-rajada", "chegaram %d/25: %s" % (len(ch), ", ".join(marcos) or "nenhuma"))
    finally:
        fechar(s, p)


def teste_5():
    J.cabecalho("5. Duas conexões do mesmo IP mandando 9 msg/s cada")
    s = con("t5-sub")
    p1, p2 = con("t5-pub1", ping=1.0), con("t5-pub2", ping=1.0)
    try:
        t0 = time.time() + 1.0
        fls = []
        for i in (1, 2):
            tp = BASE + "taxa/t5/%d" % i
            s.sub(tp)
            fls.append(J.Fluxo("d%d" % i, tp, 9, 200, t0, t0 + 8.0))
        roda([(p1, [fls[0]]), (p2, [fls[1]])], [s], fls, 9.0, 4.0)
        partes = [txt_fluxo(s, fl) for fl in fls]
        J.resultado("5-mesmo-ip", " | ".join(partes) + " | %s | %s" % (rtt_txt(p1), rtt_txt(p2)))
    finally:
        fechar(s, p1, p2)


def teste_6():
    J.cabecalho("6. 15 msg/s em 3 tópicos (5 cada) numa conexão")
    s, p = con("t6-sub"), con("t6-pub", ping=1.0)
    try:
        t0 = time.time() + 1.0
        fls = []
        for i in range(3):
            tp = BASE + "taxa/t6/%d" % i
            s.sub(tp)
            fls.append(J.Fluxo("k%d" % i, tp, 5, 200, t0, t0 + 8.0))
        roda([(p, fls)], [s], fls, 9.0, 4.0)
        partes = [txt_fluxo(s, fl) for fl in fls]
        J.resultado("6-topicos", " | ".join(partes) + " | " + rtt_txt(p))
    finally:
        fechar(s, p)


def teste_7():
    J.cabecalho("7. Recebe muito: 1 x 8 msg/s para 4 assinantes; 1 assinante de 3 fluxos de 8/s (24/s)")
    p = con("t7-pub")
    subs = []
    ps = []
    try:
        subs = [con("t7-sub%d" % i) for i in range(4)]
        tp = BASE + "taxa/t7/a"
        for s in subs:
            s.sub(tp)
        t0 = time.time() + 1.0
        fl = J.Fluxo("m", tp, 8, 200, t0, t0 + 8.0)
        roda([(p, [fl])], subs, [fl], 9.0, 4.0)
        partes = [txt_fluxo(s, fl).replace("m:", "assinante%d:" % i, 1) for i, s in enumerate(subs)]
        J.linha(" | ".join(partes))
        fechar(p, *subs)
        subs = []
        s = con("t7-big", ping=1.0)
        subs = [s]
        ps = [con("t7-pb%d" % i) for i in range(3)]
        t0 = time.time() + 1.0
        fls = []
        for i, pp in enumerate(ps):
            tq = BASE + "taxa/t7/b%d" % i
            s.sub(tq)
            fls.append(J.Fluxo("g%d" % i, tq, 8, 200, t0, t0 + 8.0))
        roda([(pp, [f]) for pp, f in zip(ps, fls)], [s], fls, 9.0, 4.0)
        p2 = [txt_fluxo(s, f) for f in fls]
        J.resultado("7-recebe-muito", "1 para 4: " + " | ".join(partes) + " || 24/s numa: " + " | ".join(p2)
                    + " | " + rtt_txt(s))
    finally:
        fechar(p, *(subs + ps))


def main():
    threading.Thread(target=J.vigia_tempo, daemon=True).start()
    print("== Limites de vazão do servidor MQTT %s:%d%s" % (J.HOST, J.PORT, J.PATH), flush=True)
    for nome, f in (("1-quem-manda", teste_1), ("2-quem-recebe", teste_2), ("3-tamanho", teste_3),
                    ("4-rajada", teste_4), ("5-mesmo-ip", teste_5), ("6-topicos", teste_6),
                    ("7-recebe-muito", teste_7)):
        try:
            f()
        except Exception as e:
            traceback.print_exc(file=sys.stdout)
            J.resultado(nome, "erro: %s" % e)
    print("\n== fim em %d s" % (time.time() - J.T0), flush=True)


if __name__ == "__main__":
    main()
