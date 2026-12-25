#!/usr/bin/env python3
"""Passinho: batida de funk com bateria eletrônica 808, atabaques, baixo grave que escorrega, metais
sintetizados, picotes de coro e um refrão curto de sintetizador (melodia original). Tudo no ritmo da dança
(120 BPM, batida 0 em 0,3 s):
  - palmas nas pisadas (0,8 / 1,8 / 2,8), bumbo nas pontas (1,3 / 2,3)
  - "hey" do coro no joelho alto (2,55)
  - estalos de calcanhar (3,3 - 4,05) com claves e o coro subindo nota a nota
  - giros (4,3 / 4,8) com varridas
  - afundada (5,3): o baixo escorrega para baixo e a bateria segura
  - pancada final (5,8) com parada seca
Saída: assets/sfx/emotes/passinho.ogg
"""
import sys
import os
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402
import kit  # noqa: E402
fx = kit.fx

T = kit.TEMPOS["passinho"]
L = T["LEN"]
B0 = T["inicio"]                      # batida 0
BT = 60.0 / T["bpm"]                  # 0,5 s
ST = BT / 4                           # semicolcheia
FIM = B0 + (T["batidas"] - 1) * BT    # 5,8: pancada final


def pos(c, k):
    """compasso c (0, 1, 2), semicolcheia k (0-15)"""
    return B0 + c * 4 * BT + k * ST


def musica():
    m = kit.Musica(bpm=T["bpm"], inicio=B0)
    m.bateria("tr808", volume=120, reverb=18)
    m.instrumento(0, "baixo_synth", volume=118, reverb=8)
    m.instrumento(1, "metais_synth", volume=92, reverb=40, pan=56)
    m.instrumento(2, "lead_quadrada", volume=88, reverb=45, pan=72, chorus=30)
    m.instrumento(3, "coro_ah", volume=110, reverb=55)
    m.instrumento(4, "orquestra_hit", volume=118, reverb=60)
    m.instrumento(5, "tom_808", volume=100, reverb=20)

    # ---------- entrada (0 - 0,3): toques de 808 descendo ----------
    for i, k in enumerate(("A3", "E3", "A2")):
        m.n(5, 0.02 + i * 0.09, 0.1, k, 96 + i * 8)

    # ---------- bateria ----------
    for c in range(3):
        ultimo = 16 if c < 2 else 12              # o 3º compasso para na pancada final (semicolcheia 12)
        for k in range(ultimo):
            t = pos(c, k)
            if c == 2 and k >= 8:                 # afundada: só bumbo segurando até a pancada
                if k == 8:
                    m.bat(t, "bumbo", 127)
                continue
            if k in (0, 3, 8, 11) or (k == 14 and c == 1):
                m.bat(t, "bumbo", 124 if k in (0, 8) else 108)
            if k in (4, 12):
                m.bat(t, "palma", 122)
                m.bat(t, "caixa", 90)
            if k in (6, 10, 14):                  # atabaque na síncope
                m.bat(t, "conga_alta" if k != 10 else "conga_baixa", 112)
            if k in (7, 15):
                m.bat(t, "conga_abafada", 84)
            if k % 2 == 0:
                m.bat(t, "chimbal", 96 if k % 4 == 2 else 70)
            elif k in (5, 13):
                m.bat(t, "chimbal", 52)
            if k % 4 == 2:
                m.bat(t, "maracas", 70)
        if c == 0:
            m.bat(pos(0, 0), "prato", 104)
    # estalos de calcanhar: claves batendo junto
    for tc in T["calcanhar"]:
        m.bat(tc, "claves", 118 if tc > 1 else 100)
    # giros: prato aberto + toms descendo
    for tg in T["giros"]:
        m.bat(tg, "chimbal_aberto", 110, dur=0.35)
    for i, k in enumerate(("tom_agudo", "tom_alto", "tom_medio", "tom_baixo")):
        m.bat(pos(2, 4) + 0.25 + i * ST / 2, k, 100 + i * 6)
    # pancada final
    m.bat(FIM, "bumbo", 127)
    m.bat(FIM, "bumbo2", 127)
    m.bat(FIM, "prato", 127, dur=1.0)
    m.bat(FIM, "palma", 127)

    # ---------- baixo (lá menor) ----------
    linha = [(0, [(0, "A1", 3), (3, "A1", 2), (6, "C2", 2), (8, "A1", 3), (11, "G1", 1), (12, "A1", 2),
                  (14, "C2", 2)]),
             (1, [(0, "F1", 3), (3, "F1", 2), (6, "A1", 2), (8, "G1", 3), (11, "G1", 1), (12, "B1", 2),
                  (14, "D2", 2)]),
             (2, [(0, "A1", 3), (3, "A1", 1), (4, "C2", 2), (6, "E2", 2)])]
    for c, notas in linha:
        for k, nm, d in notas:
            m.n(0, pos(c, k), d * ST * 0.92, kit.nota(nm) + 12, 120)
    # afundada: nota longa que escorrega uma oitava abaixo (pitch bend com faixa de 12 semitons)
    a = T["afunda"]
    m.cc(0, a - 0.02, 101, 0)
    m.cc(0, a - 0.02, 100, 0)
    m.cc(0, a - 0.02, 6, 12)                     # faixa do bend: 12 semitons
    m.n(0, a, FIM - a - 0.01, "A3", 124)
    m.bend_curva(0, a + 0.02, FIM - 0.03, 0, -8191, passos=40, forma="suave")
    m.bend(0, FIM, 0)
    m.n(0, FIM, 0.45, "A2", 127)

    # ---------- metais: acordes curtos no contratempo ----------
    am = ["A3", "C4", "E4"]
    fa = ["F3", "A3", "C4"]
    sol = ["G3", "B3", "D4"]
    mi = ["E3", "G#3", "B3"]
    for c, k, ac in [(0, 2, am), (0, 6, am), (0, 10, am), (0, 14, am),
                     (1, 2, fa), (1, 6, fa), (1, 10, sol), (1, 14, sol),
                     (2, 2, am), (2, 6, mi)]:
        forte = abs(pos(c, k) - T["joelho"]) < 0.03
        m.acorde(1, pos(c, k), ST * 0.8, ac, 118 if forte else 96)

    # ---------- refrão de sintetizador (melodia original) ----------
    refrao = [(0, 0, "E5", 2), (0, 3, "E5", 1), (0, 4, "D5", 2), (0, 6, "C5", 2), (0, 8, "A4", 3),
              (0, 11, "C5", 1), (0, 12, "D5", 2), (0, 14, "E5", 2),
              (1, 0, "F5", 2), (1, 3, "E5", 1), (1, 4, "C5", 2), (1, 6, "A4", 2), (1, 8, "B4", 2),
              (1, 10, "D5", 2), (1, 12, "G4", 4)]
    for c, k, nm, d in refrao:
        m.n(2, pos(c, k), d * ST * 0.85, nm, 104)
    m.vibrato(2, pos(1, 12) + 0.08, pos(1, 15) + 0.1, prof=500, freq=6.0)

    # ---------- coro: "hey" no joelho, notas subindo nos calcanhares, giros e final ----------
    m.acorde(3, T["joelho"], 0.16, ["A4", "E5"], 124)
    for i, tc in enumerate(T["calcanhar"][1:]):
        m.acorde(3, tc, 0.14, [["C5", "E5", "G5", "A5"][i], ["E4", "G4", "B4", "C5"][i]], 112 + i * 4)
    for tg, (n1, n2) in zip(T["giros"], (("A4", "E5"), ("C5", "G5"))):
        m.acorde(3, tg, 0.3, [n1, n2], 118)
    m.acorde(3, FIM, 0.5, ["A3", "E4", "A4"], 127)

    # ---------- pancada final: orquestra ----------
    m.acorde(4, FIM, 0.6, ["A2", "A3", "E4", "A4"], 127)
    m.acorde(1, FIM, 0.4, ["A3", "C4", "E4", "A4"], 127)
    # metais e refrão: só o lado esquerdo e sem chorus. Esses timbres do FluidR3 têm duas camadas um pouco
    # desafinadas (uma de cada lado): na média mono elas se cancelam e cada nota "bate" (vales de ~15 dB no
    # meio da nota). Com um lado só o volume da nota fica estável
    can = m.render_canais(L, [0, 3, 4, 5, 9], ganho=0.55)
    can.update(m.render_canais(L, [1, 2], ganho=0.55, chorus=False, lado="esq"))
    return can


# volume de cada canal na mistura (dB) e nomes para o relatório
GANHOS = {0: 0.0, 1: 7.0, 2: 9.0, 3: 3.0, 4: 2.0, 5: 4.0, 9: -3.0}
NOMES = {0: "baixo", 1: "metais", 2: "refrão", 3: "coro", 4: "orquestra", 5: "toms 808", 9: "bateria"}


def efeitos():
    y = kit.vazio(L)
    for tc in T["calcanhar"]:
        kit.mix(y, tc - 0.003, fx.estalo_calcanhar(), -10)
    for tp in T["pisa"]:
        kit.mix(y, tp - 0.004, fx.toque_pe(1.0 if tp < 6 else 0.5), -12 if tp < 6 else -20)
    for tg in T["giros"]:                     # varrida de cada giro
        kit.mix(y, tg - 0.05, fx.whoosh(0.42, pico=0.5, f_lo=500, f_hi=3600, q=2.2), -9)
    # afundada: varrida grave descendo
    kit.mix(y, T["afunda"] - 0.04, fx.whoosh(0.45, pico=0.25, f_lo=900, f_hi=180, q=1.6, peso=0.6), -12)
    return y


def main():
    can = musica()
    can[0] = kit.harmonicos(can[0], drive=3.0, mistura=0.8)    # baixo aparecendo no celular
    can[9] = kit.harmonicos(can[9], drive=2.0, mistura=0.35)   # bumbo com mais "soco" no celular
    if "--relatorio" in sys.argv:
        kit.relatorio(can, GANHOS, NOMES)
    y = kit.soma(can, GANHOS) + efeitos()
    if "--espectro" in sys.argv:
        kit.espectro(y, sys.argv[sys.argv.index("--espectro") + 1], "passinho")
    kit.grava("passinho", y, alvo=-15.0)


if __name__ == "__main__":
    main()
