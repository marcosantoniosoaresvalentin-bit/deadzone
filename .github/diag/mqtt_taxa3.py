#!/usr/bin/env python3
"""Limites do servidor MQTT público, versão 3 (DZ_CONTA=taxa3): bytes e salas como as da partida. Cada assinante só
conta depois do SUBACK. Só biblioteca padrão; tópicos dz3d/diag/<sorteio>/ e ids dzdiag_<sorteio>.

 1 bytes: 1 conexão mandando 5 msg/s com 300, 600, 900 e 1200 bytes por 8 s (ping a cada 1 s em quem manda)
 2 recebe bytes: 3 conexões x 5 msg/s para 1 assinante, com 200 e com 500 bytes
 3 sala: 2, 3 e 4 conexões mandando ~350 bytes no próprio tópico e assinando a sala inteira (como a partida, com a
   volta da própria mensagem), em 8, 6 e 4,5 msg/s cada (16 a 18 msg/s chegando em cada uma)
 4 voz: 7 msg/s com 800 bytes
 5 conexão e assinatura: tempos de CONNACK e SUBACK de todas as conexões deste teste"""
import os, sys, time, threading, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_jogo as J  # noqa: E402
import mqtt_taxa as T  # noqa: E402
import mqtt_taxa2 as T2  # noqa: E402

BASE = J.BASE


def um_fluxo(nome, tp, taxa, tam, dur=8.0):
    """1 conexão manda, 1 assina: 'chegou / atraso | ping de quem manda'"""
    s = p = None
    try:
        s, p = T2.con("%s-sub" % nome), T2.con("%s-pub" % nome, ping=1.0)
        if not T2.assina(s, tp):
            return "%s: assinatura sem SUBACK em 15 s" % nome
        t0 = time.time() + 0.5
        fl = J.Fluxo(nome, tp, taxa, tam, t0, t0 + dur)
        T.roda([(p, [fl])], [s], [fl], dur + 0.5, 4.0)
        return T.txt_fluxo(s, fl) + " | " + T.rtt_txt(p)
    except Exception as e:
        return "%s: erro %s" % (nome, e)
    finally:
        T.fechar(*[x for x in (s, p) if x])


def teste_1():
    J.cabecalho("1. Bytes: 5 msg/s com 300, 600, 900 e 1200 bytes por 8 s")
    partes = []
    for tam in (300, 600, 900, 1200):
        partes.append(um_fluxo("b%d" % tam, BASE + "t3/e1/%d" % tam, 5, tam))
        J.linha(partes[-1])
        time.sleep(3.0)
    J.resultado("1-bytes", " || ".join(partes))


def teste_2():
    J.cabecalho("2. Recebe bytes: 3 conexões x 5 msg/s para 1 assinante, 200 e 500 bytes")
    partes = []
    for tam in (200, 500):
        s = None
        ps = []
        try:
            s = T2.con("e2-sub-%d" % tam, ping=1.0)
            ps = [T2.con("e2-pub-%d-%d" % (tam, i)) for i in range(3)]
            ok = all(T2.assina(s, BASE + "t3/e2/%d/%d" % (tam, i)) for i in range(3))
            t0 = time.time() + 0.5
            fls = [J.Fluxo("q%d_%d" % (tam, i), BASE + "t3/e2/%d/%d" % (tam, i), 5, tam, t0, t0 + 8.0) for i in range(3)]
            T.roda([(pp, [f]) for pp, f in zip(ps, fls)], [s], fls, 8.5, 4.0)
            txt = "3x5x%dB (%.1f KB/s)%s: " % (tam, 15 * tam / 1000.0, "" if ok else " (sem algum SUBACK)") + \
                " | ".join(T.txt_fluxo(s, f) for f in fls) + " | assinante " + T.rtt_txt(s)
        except Exception as e:
            txt = "3x5x%dB: erro %s" % (tam, e)
        finally:
            T.fechar(*([s] if s else []), *ps)
        partes.append(txt)
        J.linha(txt)
        time.sleep(3.0)
    J.resultado("2-recebe-bytes", " || ".join(partes))


def teste_3():
    J.cabecalho("3. Sala: cada um manda no próprio tópico e assina a sala inteira (com a própria volta)")
    partes = []
    for n, taxa in ((2, 8.0), (3, 6.0), (4, 4.5)):
        cs = []
        try:
            cs = [T2.con("e3-%d-%d" % (n, i), ping=1.0) for i in range(n)]
            sala = BASE + "t3/e3/%d/" % n
            ok = sum(1 for c in cs if T2.assina(c, sala + "#"))
            t0 = time.time() + 0.5
            fls = [J.Fluxo("s%d_%d" % (n, i), sala + "s/%d" % i, taxa, 350, t0, t0 + 10.0) for i in range(n)]
            T.roda([(c, [f]) for c, f in zip(cs, fls)], [], fls, 10.5, 4.0)
            pior = []
            for i, c in enumerate(cs):
                for j, f in enumerate(fls):
                    if i != j:
                        st = J.estat(c.rx.get(f.nome, []), f.n, f.t_ini, f.t_fim)
                        pior.append((st["pct"] if st["pct"] is not None else 0.0, st["p50"], st["p95"], st["max"]))
            pcts = sorted(x[0] for x in pior)
            p50s = sorted(x[1] for x in pior if x[1] is not None)
            p95s = sorted(x[2] for x in pior if x[2] is not None)
            mxs = [x[3] for x in pior if x[3] is not None]
            rtts = " ".join(T.rtt_txt(c).replace("ping ", "") for c in cs)
            txt = "%d x %.1f/s (%.0f/s chegando em cada) %d/%d SUBACK: chegou pior %s melhor %s | atraso p50 pior %s, " \
                "p95 pior %s, máx %s ms | pings %s" % (
                    n, taxa, n * taxa, ok, n, J.fpct(pcts[0] if pcts else None), J.fpct(pcts[-1] if pcts else None),
                    J.fms(p50s[-1] if p50s else None), J.fms(p95s[-1] if p95s else None),
                    J.fms(max(mxs) if mxs else None), rtts)
        except Exception as e:
            txt = "%d x %.1f/s: erro %s" % (n, taxa, e)
        finally:
            T.fechar(*cs)
        partes.append(txt)
        J.linha(txt)
        time.sleep(3.0)
    J.resultado("3-sala", " || ".join(partes))


def teste_4():
    J.cabecalho("4. Voz: 7 msg/s com 800 bytes")
    t = um_fluxo("v800", BASE + "t3/e4", 7, 800)
    J.linha(t)
    J.resultado("4-voz", t)


def main():
    threading.Thread(target=J.vigia_tempo, daemon=True).start()
    print("== Limites v3 (bytes e sala) do servidor MQTT %s:%d%s" % (J.HOST, J.PORT, J.PATH), flush=True)
    for nome, f in (("1-bytes", teste_1), ("2-recebe-bytes", teste_2), ("3-sala", teste_3), ("4-voz", teste_4),
                    ("5-tempos", T2.teste_5)):
        try:
            f()
        except Exception as e:
            traceback.print_exc(file=sys.stdout)
            J.resultado(nome, "erro: %s" % e)
    print("\n== fim em %d s" % (time.time() - J.T0), flush=True)


if __name__ == "__main__":
    main()
