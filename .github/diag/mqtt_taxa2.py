#!/usr/bin/env python3
"""Limites de vazão do servidor MQTT público, versão 2 (DZ_CONTA=taxa2). Diferença da 1: cada assinante só conta
depois do SUBACK (na 1 o servidor lento demorava segundos para ativar a assinatura e a mensagem enviada antes
parecia perdida). Só biblioteca padrão; tópicos dz3d/diag/<sorteio>/ e ids dzdiag_<sorteio>.

 1 envio: 1 conexão mandando 5, 7 e 9 msg/s (200 bytes) por 8 s (ping a cada 1 s em quem manda)
 2 recebe: 2, 3 e 4 conexões mandando 7 msg/s cada para 1 assinante (14, 21 e 28 msg/s chegando nele)
 3 espalha: 1 conexão mandando 7 msg/s para 4 assinantes
 4 voz: 7 msg/s com 1400 e 2300 bytes
 5 conexão e assinatura: tempos de CONNACK e SUBACK de todas as conexões deste teste"""
import os, sys, time, threading, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_jogo as J  # noqa: E402
import mqtt_taxa as T  # noqa: E402

BASE = J.BASE
CON_MS, CON_FALHA, SUB_MS, SUB_FALHA = [], [0], [], [0]


def con(nome, ping=0.0):
    """conecta (até 3 tentativas: o servidor às vezes não responde a entrada)"""
    erro = ""
    for _ in range(3):
        c = J.Con(nome, ping_s=ping)
        t0 = time.time()
        r = c.conectar()
        if r["ok"]:
            CON_MS.append((time.time() - t0) * 1000.0)
            return c
        CON_FALHA[0] += 1
        erro = r["erro"]
        T.fechar(c)
    raise RuntimeError("%s não conectou em 3 tentativas: %s" % (nome, erro))


def assina(c, tp, espera=15.0):
    """assina e espera o SUBACK (antes de iniciar a linha de execução da conexão)"""
    c.suback = None
    t0 = time.time()
    c.sub(tp)
    fim = t0 + espera
    while c.suback is None and time.time() < fim:
        c._ler_uma(0.05)
    if c.suback is None:
        SUB_FALHA[0] += 1
        return False
    SUB_MS.append((time.time() - t0) * 1000.0)
    return True


def subs_prontos(subs, tp):
    ok = [assina(s, tp) for s in subs]
    return sum(1 for x in ok if x)


def teste_1():
    J.cabecalho("1. Envio: 5, 7 e 9 msg/s (200 bytes) por 8 s, assinante confirmado")
    partes = []
    for taxa in (5, 7, 9):
        s = p = None
        try:
            s, p = con("e1-sub-%d" % taxa), con("e1-pub-%d" % taxa, ping=1.0)
            tp = BASE + "t2/e1/%d" % taxa
            if not assina(s, tp):
                partes.append("r%d: assinatura sem SUBACK em 15 s" % taxa)
                J.linha(partes[-1])
                continue
            t0 = time.time() + 0.5
            fl = J.Fluxo("r%d" % taxa, tp, taxa, 200, t0, t0 + 8.0)
            T.roda([(p, [fl])], [s], [fl], 8.5, 4.0)
            partes.append(T.txt_fluxo(s, fl) + " | " + T.rtt_txt(p))
            J.linha(partes[-1])
        except Exception as e:
            partes.append("r%d: erro %s" % (taxa, e))
            J.linha(partes[-1])
        finally:
            T.fechar(*[x for x in (s, p) if x])
    J.resultado("1-envio", " || ".join(partes))


def teste_2():
    J.cabecalho("2. Recebe: 2, 3 e 4 conexões x 7 msg/s para 1 assinante confirmado")
    partes = []
    for n in (2, 3, 4):
        s = None
        ps = []
        try:
            s = con("e2-sub-%d" % n, ping=1.0)
            ps = [con("e2-pub-%d-%d" % (n, i)) for i in range(n)]
            fls = []
            t0 = None
            ok = True
            for i in range(n):
                tq = BASE + "t2/e2/%d/%d" % (n, i)
                if not assina(s, tq):
                    ok = False
            if not ok:
                partes.append("%dx7: alguma assinatura sem SUBACK" % n)
            t0 = time.time() + 0.5
            for i in range(n):
                fls.append(J.Fluxo("n%d_%d" % (n, i), BASE + "t2/e2/%d/%d" % (n, i), 7, 200, t0, t0 + 8.0))
            T.roda([(pp, [f]) for pp, f in zip(ps, fls)], [s], fls, 8.5, 4.0)
            txt = "%dx7 (%d/s): " % (n, 7 * n) + " | ".join(T.txt_fluxo(s, f) for f in fls) + " | assinante " + T.rtt_txt(s)
            partes.append(txt)
            J.linha(txt)
        except Exception as e:
            partes.append("%dx7: erro %s" % (n, e))
            J.linha(partes[-1])
        finally:
            T.fechar(*([s] if s else []), *ps)
    J.resultado("2-recebe", " || ".join(partes))


def teste_3():
    J.cabecalho("3. Espalha: 1 x 7 msg/s para 4 assinantes confirmados")
    p = None
    subs = []
    try:
        p = con("e3-pub", ping=1.0)
        subs = [con("e3-sub%d" % i) for i in range(4)]
        tp = BASE + "t2/e3"
        k = subs_prontos(subs, tp)
        t0 = time.time() + 0.5
        fl = J.Fluxo("m", tp, 7, 200, t0, t0 + 8.0)
        T.roda([(p, [fl])], subs, [fl], 8.5, 4.0)
        partes = [T.txt_fluxo(s, fl).replace("m:", "assinante%d:" % i, 1) for i, s in enumerate(subs)]
        J.linha(" | ".join(partes))
        J.resultado("3-espalha", "%d/4 SUBACK | " % k + " | ".join(partes) + " | " + T.rtt_txt(p))
    except Exception as e:
        J.resultado("3-espalha", "erro: %s" % e)
    finally:
        T.fechar(*([p] if p else []), *subs)


def teste_4():
    J.cabecalho("4. Voz: 7 msg/s com 1400 e 2300 bytes")
    partes = []
    for tam in (1400, 2300):
        s = p = None
        try:
            s, p = con("e4-sub-%d" % tam), con("e4-pub-%d" % tam, ping=1.0)
            tp = BASE + "t2/e4/%d" % tam
            if not assina(s, tp):
                partes.append("b%d: assinatura sem SUBACK" % tam)
                continue
            t0 = time.time() + 0.5
            fl = J.Fluxo("b%d" % tam, tp, 7, tam, t0, t0 + 8.0)
            T.roda([(p, [fl])], [s], [fl], 8.5, 4.0)
            partes.append(T.txt_fluxo(s, fl) + " | " + T.rtt_txt(p))
            J.linha(partes[-1])
        except Exception as e:
            partes.append("b%d: erro %s" % (tam, e))
        finally:
            T.fechar(*[x for x in (s, p) if x])
    J.resultado("4-voz", " || ".join(partes))


def teste_5():
    J.cabecalho("5. Conexão e assinatura neste teste")
    J.resultado("5-tempos", "CONNACK %d ok p50 %s p95 %s máx %s ms, %d tentativas sem resposta | SUBACK %d ok p50 %s p95 %s "
                "máx %s ms, %d sem resposta em 15 s" % (
                    len(CON_MS), J.fms(J.pc(CON_MS, 50)), J.fms(J.pc(CON_MS, 95)), J.fms(max(CON_MS) if CON_MS else None),
                    CON_FALHA[0], len(SUB_MS), J.fms(J.pc(SUB_MS, 50)), J.fms(J.pc(SUB_MS, 95)),
                    J.fms(max(SUB_MS) if SUB_MS else None), SUB_FALHA[0]))


def main():
    threading.Thread(target=J.vigia_tempo, daemon=True).start()
    print("== Limites de vazão v2 do servidor MQTT %s:%d%s" % (J.HOST, J.PORT, J.PATH), flush=True)
    for nome, f in (("1-envio", teste_1), ("2-recebe", teste_2), ("3-espalha", teste_3), ("4-voz", teste_4),
                    ("5-tempos", teste_5)):
        try:
            f()
        except Exception as e:
            traceback.print_exc(file=sys.stdout)
            J.resultado(nome, "erro: %s" % e)
    print("\n== fim em %d s" % (time.time() - J.T0), flush=True)


if __name__ == "__main__":
    main()
