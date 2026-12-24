#!/usr/bin/env python3
"""Limite do servidor MQTT público: por conexão ou somando as conexões do mesmo endereço (DZ_CONTA=ip)?
Dois celulares na mesma casa saem pelo mesmo endereço. Tudo daqui sai do mesmo endereço do GitHub, então:
se 3 conexões x 4/s chegam bem e 1 conexão x 12/s não, o limite é por conexão; se as duas formas sofrem igual,
o servidor soma o endereço. Só biblioteca padrão; tópicos dz3d/diag/<sorteio>/ e ids dzdiag_<sorteio>.

 1 uma conexão x 12 msg/s (250 bytes) por 12 s, 1 assinante
 2 três conexões x 4 msg/s (os mesmos 12/s somados) por 12 s, 1 assinante
 3 uma conexão x 20 msg/s (150 bytes) por 10 s, 1 assinante
 4 sala de 2 a 10 msg/s cada (como a partida antiga): cada um assina a sala inteira (recebe 20/s)
 5 sala de 4 a 4 msg/s cada (como a partida de hoje com 4): cada um recebe 16/s
 6 de novo o 1 (o servidor mudou durante o teste?)"""
import os, sys, time, threading, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_jogo as J  # noqa: E402
import mqtt_taxa as T  # noqa: E402
import mqtt_taxa2 as T2  # noqa: E402

B = J.BASE + "ip/"


def fluxos_para_um(nome, n_pub, taxa, tam, dur):
    """n_pub conexões mandando taxa/s cada (tópicos próprios) para 1 assinante"""
    s = None
    pubs = []
    try:
        s = T2.con("%s-sub" % nome)
        if not T2.assina(s, B + nome + "/#"):
            return "%s: assinatura sem SUBACK" % nome
        pubs = [T2.con("%s-p%d" % (nome, i), ping=1.0) for i in range(n_pub)]
        t0 = time.time() + 0.6
        fls = [J.Fluxo("%s_%d" % (nome, i), B + nome + "/%d" % i, taxa, tam, t0 + 0.05 * i, t0 + 0.05 * i + dur)
               for i in range(n_pub)]
        T.roda([(p, [f]) for p, f in zip(pubs, fls)], [s], fls, dur + 0.6, 4.0)
        partes = [T.txt_fluxo(s, f) for f in fls]
        partes += [T.rtt_txt(p) for p in pubs]
        return " ; ".join(partes)
    except Exception as e:
        return "%s: erro %s" % (nome, e)
    finally:
        T.fechar(*([s] if s else []) + pubs)


def sala(nome, n, taxa, tam, dur):
    """n conexões: cada uma manda no próprio tópico e assina a sala inteira (recebe a própria e a dos outros)"""
    cons = []
    try:
        cons = [T2.con("%s-%d" % (nome, i), ping=1.0) for i in range(n)]
        ok = T2.subs_prontos(cons, B + nome + "/#")
        if ok < n:
            return "%s: %d/%d SUBACK" % (nome, ok, n)
        t0 = time.time() + 0.6
        fls = [J.Fluxo("%s_%d" % (nome, i), B + nome + "/%d" % i, taxa, tam, t0 + 0.07 * i, t0 + 0.07 * i + dur)
               for i in range(n)]
        T.roda([(c, [f]) for c, f in zip(cons, fls)], [], fls, dur + 0.6, 4.0)
        pior, melhor, p95s = 101.0, -1.0, []
        for c in cons:
            for f in fls:
                st = J.estat(c.rx.get(f.nome, []), f.n, f.t_ini, f.t_fim)
                pct = st["pct"] or 0.0
                pior, melhor = min(pior, pct), max(melhor, pct)
                if st["p95"] is not None:
                    p95s.append(st["p95"])
        return "%s: chegou pior %s melhor %s | atraso p95 pior %s ms | %s" % (
            nome, J.fpct(pior), J.fpct(melhor), J.fms(max(p95s) if p95s else None),
            " ".join(T.rtt_txt(c) for c in cons))
    except Exception as e:
        return "%s: erro %s" % (nome, e)
    finally:
        T.fechar(*cons)


TESTES = [
    ("1-um-12", "1. Uma conexão x 12 msg/s (250 bytes) por 12 s", lambda: fluxos_para_um("u12", 1, 12, 250, 12.0)),
    ("2-tres-4", "2. Três conexões x 4 msg/s (12/s somados) por 12 s", lambda: fluxos_para_um("t4", 3, 4, 250, 12.0)),
    ("3-um-20", "3. Uma conexão x 20 msg/s (150 bytes) por 10 s", lambda: fluxos_para_um("u20", 1, 20, 150, 10.0)),
    ("4-sala2x10", "4. Sala de 2 a 10 msg/s cada (250 bytes), cada um recebe 20/s", lambda: sala("s2", 2, 10, 250, 12.0)),
    ("5-sala4x4", "5. Sala de 4 a 4 msg/s cada (250 bytes), cada um recebe 16/s", lambda: sala("s4", 4, 4, 250, 12.0)),
    ("6-um-12", "6. De novo: uma conexão x 12 msg/s", lambda: fluxos_para_um("u12b", 1, 12, 250, 12.0)),
]


def main():
    threading.Thread(target=J.vigia_tempo, daemon=True).start()
    print("== Limite por conexão ou por endereço, servidor MQTT %s:%d%s" % (J.HOST, J.PORT, J.PATH), flush=True)
    for nome, cab, f in TESTES:
        try:
            J.cabecalho(cab)
            t = f()
            J.linha(t)
            J.resultado(nome, t)
        except Exception as e:
            traceback.print_exc(file=sys.stdout)
            J.resultado(nome, "erro: %s" % e)
    print("\n== fim em %d s" % (time.time() - J.T0), flush=True)


if __name__ == "__main__":
    main()
