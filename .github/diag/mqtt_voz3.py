#!/usr/bin/env python3
"""Voz v3 (0.99.227) no servidor MQTT público (DZ_CONTA=voz3): o ritmo da voz nova, com a volta da própria fala
(quem fala assina o tópico da equipe, então o servidor devolve a própria voz). Só biblioteca padrão; tópicos
dz3d/diag/<sorteio>/ e ids dzdiag_<sorteio>.

 1 fala sozinho: 5 msg/s de 809 bytes por 12 s (pacote de 200 ms a 8 kHz), 1 parceiro ouve
 2 dois falando juntos: 2 conexões assim ao mesmo tempo (cada uma recebe a própria e a do outro), 1 parceiro ouve
 3 fala sem a volta: quem fala só assina o tópico do parceiro (comparar com o 1)
 4 voz antiga (v2, 0.99.222-226) no mesmo dia, para comparar: 7 msg/s de 1500 bytes"""
import os, sys, time, threading, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mqtt_jogo as J  # noqa: E402
import mqtt_taxa as T  # noqa: E402
import mqtt_taxa2 as T2  # noqa: E402

SALA = J.BASE + "vz/0123456789abcdef/v3/"   # o tópico do jogo tem esse comprimento
TAM = 809                                    # [bits][seq u32] + ADPCM (4 + 800 bytes)
DUR = 12.0


def teste_1():
    J.cabecalho("1. Fala sozinho: 5 msg/s de %d bytes por %d s, com a volta da própria fala" % (TAM, DUR))
    a = b = None
    try:
        a, b = T2.con("v1-a", ping=1.0), T2.con("v1-b")
        if T2.subs_prontos([a, b], SALA + "e/0/+") < 2:
            J.resultado("1-sozinho", "assinatura sem SUBACK")
            return
        t0 = time.time() + 0.5
        fl = J.Fluxo("A1", SALA + "e/0/DZ-AAAAAA", 5, TAM, t0, t0 + DUR)
        T.roda([(a, [fl])], [b], [fl], DUR + 0.5, 4.0)
        t = "ouvinte: %s | volta: %s | %s" % (T.txt_fluxo(b, fl), T.txt_fluxo(a, fl), T.rtt_txt(a))
        J.linha(t)
        J.resultado("1-sozinho", t)
    finally:
        T.fechar(*[x for x in (a, b) if x])


def teste_2():
    J.cabecalho("2. Dois falando juntos: 5 + 5 msg/s de %d bytes, cada um recebe a própria e a do outro" % TAM)
    a = c = b = None
    try:
        a, c, b = T2.con("v2-a", ping=1.0), T2.con("v2-c", ping=1.0), T2.con("v2-b")
        if T2.subs_prontos([a, c, b], SALA + "e/1/+") < 3:
            J.resultado("2-dois", "assinatura sem SUBACK")
            return
        t0 = time.time() + 0.5
        fa = J.Fluxo("A2", SALA + "e/1/DZ-AAAAAA", 5, TAM, t0, t0 + DUR)
        fc = J.Fluxo("C2", SALA + "e/1/DZ-CCCCCC", 5, TAM, t0 + 0.1, t0 + 0.1 + DUR)
        T.roda([(a, [fa]), (c, [fc])], [b], [fa, fc], DUR + 0.6, 4.0)
        t = "ouvinte: %s ; %s | A ouve C: %s | C ouve A: %s | A %s | C %s" % (
            T.txt_fluxo(b, fa), T.txt_fluxo(b, fc), T.txt_fluxo(a, fc), T.txt_fluxo(c, fa), T.rtt_txt(a),
            T.rtt_txt(c))
        J.linha(t)
        J.resultado("2-dois", t)
    finally:
        T.fechar(*[x for x in (a, c, b) if x])


def teste_3():
    J.cabecalho("3. Fala sem a volta: 5 msg/s de %d bytes, quem fala só assina o parceiro" % TAM)
    a = b = None
    try:
        a, b = T2.con("v3-a", ping=1.0), T2.con("v3-b")
        if not (T2.assina(a, SALA + "e/2/DZ-BBBBBB") and T2.assina(b, SALA + "e/2/+")):
            J.resultado("3-sem-volta", "assinatura sem SUBACK")
            return
        t0 = time.time() + 0.5
        fl = J.Fluxo("A3", SALA + "e/2/DZ-AAAAAA", 5, TAM, t0, t0 + DUR)
        T.roda([(a, [fl])], [b], [fl], DUR + 0.5, 4.0)
        t = "ouvinte: %s | %s" % (T.txt_fluxo(b, fl), T.rtt_txt(a))
        J.linha(t)
        J.resultado("3-sem-volta", t)
    finally:
        T.fechar(*[x for x in (a, b) if x])


def teste_4():
    J.cabecalho("4. Voz antiga (v2) para comparar: 7 msg/s de 1500 bytes por 8 s")
    a = b = None
    try:
        a, b = T2.con("v4-a", ping=1.0), T2.con("v4-b")
        if not T2.assina(b, SALA + "e/3/+"):
            J.resultado("4-antiga", "assinatura sem SUBACK")
            return
        t0 = time.time() + 0.5
        fl = J.Fluxo("A4", SALA + "e/3/DZ-AAAAAA", 7, 1500, t0, t0 + 8.0)
        T.roda([(a, [fl])], [b], [fl], 8.5, 4.0)
        t = "ouvinte: %s | %s" % (T.txt_fluxo(b, fl), T.rtt_txt(a))
        J.linha(t)
        J.resultado("4-antiga", t)
    finally:
        T.fechar(*[x for x in (a, b) if x])


def main():
    threading.Thread(target=J.vigia_tempo, daemon=True).start()
    print("== Voz v3 no servidor MQTT %s:%d%s" % (J.HOST, J.PORT, J.PATH), flush=True)
    for nome, f in (("1-sozinho", teste_1), ("2-dois", teste_2), ("3-sem-volta", teste_3), ("4-antiga", teste_4)):
        try:
            f()
        except Exception as e:
            traceback.print_exc(file=sys.stdout)
            J.resultado(nome, "erro: %s" % e)
    print("\n== fim em %d s" % (time.time() - J.T0), flush=True)


if __name__ == "__main__":
    main()
