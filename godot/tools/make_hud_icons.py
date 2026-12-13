#!/usr/bin/env python3
"""Ícones dos botões do HUD (desenho próprio): traço branco arredondado, viewBox 48 x 48, como a águia e a troca
de banco. O botão (círculo escuro com borda clara, amarelo quando apertado) é montado no hud.gd (_ibtn).
Gera em res://assets/icons/hud: jump crouch prone run sit stand chute swim_up swim_down fire fire2 fist revive bag
pager cart weapon_swap eye gas reverse brake telescope chat send leap.
uso: python3 tools/make_hud_icons.py [pasta]
"""
import os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "icons", "hud")
HEAD = ('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48" fill="none" '
        'stroke="#fff" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round">')

def svg(name, body, w=3):
    s = HEAD.format(w=w) + body + '</svg>\n'
    open(os.path.join(OUT, name + '.svg'), 'w').write(s)

def dot(x, y, r):
    return '<circle cx="%g" cy="%g" r="%g" fill="#fff" stroke="none"/>' % (x, y, r)

def pl(pts, w=None):
    d = 'M' + ' L'.join('%g %g' % p for p in pts)
    return '<path d="%s"%s/>' % (d, (' stroke-width="%g"' % w) if w else '')

def p(d, extra=''):
    return '<path d="%s"%s/>' % (d, extra)

LIMB = 4.2      # membros das figuras (bonequinho de pictograma)

# ---------------- figuras ----------------
# pular: corpo encolhido no alto, braços para cima, chão embaixo com a sombra
svg('jump',
    dot(28.5, 7.6, 3.9) +
    pl([(27.2, 13.4), (24.2, 23.6)], LIMB) +                       # tronco
    pl([(26.6, 15.4), (21.0, 12.6), (18.6, 7.4)], LIMB) +          # braço de trás para cima
    pl([(26.6, 15.4), (32.4, 13.8), (36.4, 9.0)], LIMB) +          # braço da frente para cima
    pl([(24.2, 23.6), (31.0, 26.8), (28.2, 33.4)], LIMB) +         # perna da frente dobrada
    pl([(24.2, 23.6), (18.4, 28.6), (21.4, 34.6)], LIMB) +         # perna de trás dobrada
    p('M15 43.5h18', ' stroke-width="3"') +                        # chão
    p('M20 39.4h8', ' stroke-width="2.4" stroke-opacity="0.7"'))   # sombra

# agachar: de cócoras, um joelho no chão, seta para baixo
svg('crouch',
    dot(22.0, 12.4, 3.9) +
    pl([(21.2, 18.2), (18.2, 28.4)], LIMB) +                       # tronco inclinado
    pl([(20.6, 20.0), (27.4, 23.0), (32.0, 21.4)], LIMB) +         # braço para a frente
    pl([(18.2, 28.4), (27.6, 30.8), (27.6, 40.4)], LIMB) +         # perna da frente (pé no chão)
    pl([(18.2, 28.4), (15.4, 37.4), (21.4, 40.4)], LIMB) +         # joelho de trás no chão
    p('M10 44h28', ' stroke-width="3"') +
    p('M37.6 9v10.4M33.8 15.4l3.8 4 3.8-4', ' stroke-width="3"'))  # seta para baixo

# deitar: de bruços, rente ao chão
svg('prone',
    dot(10.6, 27.6, 3.9) +
    pl([(15.6, 30.2), (33.6, 32.4)], LIMB) +                       # corpo
    pl([(33.6, 32.4), (42.0, 33.4)], LIMB) +                       # pernas
    pl([(16.4, 30.4), (12.8, 34.6), (6.4, 35.2)], LIMB) +          # braço para a frente apoiado
    p('M4 39.6h40', ' stroke-width="3"') +
    p('M24 12v9.2M20.2 17.4l3.8 4 3.8-4', ' stroke-width="3"'))

# correr: passada larga com as linhas de velocidade
svg('run',
    dot(30.4, 7.8, 3.9) +
    pl([(28.6, 13.6), (24.4, 24.4)], LIMB) +                       # tronco inclinado para a frente
    pl([(27.6, 16.0), (33.2, 20.6), (38.2, 18.4)], LIMB) +         # braço da frente
    pl([(27.6, 16.0), (21.6, 17.4), (18.0, 22.8)], LIMB) +         # braço de trás
    pl([(24.4, 24.4), (31.0, 30.0), (30.0, 39.6)], LIMB) +         # perna da frente
    pl([(24.4, 24.4), (19.4, 32.4), (12.2, 33.6)], LIMB) +         # perna de trás
    p('M5 18h8M3 24.6h9M6 31h5', ' stroke-width="2.6" stroke-opacity="0.85"'))

# sentar: no banquinho
svg('sit',
    dot(21.0, 9.4, 3.9) +
    pl([(20.6, 15.4), (20.6, 26.4)], LIMB) +                       # tronco reto
    pl([(20.6, 17.6), (27.0, 22.0)], LIMB) +                       # braço no colo
    pl([(20.6, 26.4), (30.6, 26.4), (30.6, 37.6)], LIMB) +         # coxa e canela
    p('M30.6 37.6h4', ' stroke-width="4.2"') +                     # pé
    p('M13 14v24M13 28.6h20M17 28.6v9.6M31 31v7', ' stroke-width="2.8"'))   # banco (encosto, assento, pés)

# levantar: em pé com a seta para cima
svg('stand',
    dot(18.4, 8.6, 3.9) +
    pl([(18.4, 14.6), (18.4, 27.0)], LIMB) +                       # tronco
    pl([(18.4, 16.6), (13.6, 24.4)], LIMB) +
    pl([(18.4, 16.6), (23.2, 24.4)], LIMB) +                       # braços
    pl([(18.4, 27.0), (14.8, 41.0)], LIMB) +
    pl([(18.4, 27.0), (22.0, 41.0)], LIMB) +                       # pernas
    p('M34.4 40V16M28.4 22l6-6.2 6 6.2', ' stroke-width="3.2"'))

# paraquedas: velame com gomos, cordas e a pessoa pendurada
svg('chute',
    p('M6 19.4C6 10.4 14 4.4 24 4.4S42 10.4 42 19.4') +
    p('M6 19.4c3-2.6 6-2.6 9 0c3-2.6 6-2.6 9 0c3-2.6 6-2.6 9 0c3-2.6 6-2.6 9 0') +
    p('M24 4.4c-4.2 3.6-5.6 9.6-4.8 15M24 4.4c4.2 3.6 5.6 9.6 4.8 15', ' stroke-width="2.2" stroke-opacity="0.75"') +
    p('M6.6 20.6L21.6 33M41.4 20.6L26.4 33M18.4 21L22.4 32.6M29.6 21L25.6 32.6', ' stroke-width="1.8"') +
    dot(24, 33.8, 3.0) +
    pl([(24, 37.6), (24, 41.4)], 3.8) +
    pl([(24, 41.4), (21.6, 45.0)], 3.0) + pl([(24, 41.4), (26.4, 45.0)], 3.0))

# ---------------- natação ----------------
WAVES = 'M6 31c3-2.4 6-2.4 9 0s6 2.4 9 0 6-2.4 9 0 6 2.4 9 0M6 39c3-2.4 6-2.4 9 0s6 2.4 9 0 6-2.4 9 0 6 2.4 9 0'
svg('swim_up', p('M24 25V6M16.6 13.2L24 5.8l7.4 7.4', ' stroke-width="3.4"') + p(WAVES, ' stroke-width="2.8"'))
svg('swim_down', p(WAVES.replace('31c', '9c').replace('M6 39c', 'M6 17c'), ' stroke-width="2.8"') +
    p('M24 23v19M16.6 34.8l7.4 7.4 7.4-7.4', ' stroke-width="3.4"'))

# ---------------- combate ----------------
# atirar: cartucho inclinado (o da esquerda espelhado)
def bullet(rot):
    # cartucho cheio: ponta, folga da boca, estojo, canelura e aro (silhueta lê bem pequena)
    return ('<g transform="rotate(%g 24 24)" fill="#fff" stroke="none">' % rot +
            p('M19.4 17.8V14.6C19.4 9.8 21.4 6.4 24 3.8c2.6 2.6 4.6 6 4.6 10.8v3.2z') +
            p('M19.4 19.6h9.2v16.6h-9.2z') +
            p('M20.6 36.2h6.8v1.6h-6.8z') +
            p('M18.4 37.8h11.2v3.4H18.4z') +
            '</g>' +
            '<g transform="rotate(%g 24 24)">' % rot + p('M22.2 22.6v10.4', ' stroke="#000" stroke-opacity="0.28" stroke-width="1.8"') + '</g>')
svg('fire', bullet(35))
svg('fire2', bullet(-35))

# soco: punho fechado de frente (quatro dedos dobrados, polegar por cima, pulso)
svg('fist',
    p('M13.6 21.4v-4.2a3.4 3.4 0 0 1 6.8 0v3.4') +
    p('M20.4 18.6v-3a3.4 3.4 0 0 1 6.8 0v3.6') +
    p('M27.2 19.2v-2.4a3.4 3.4 0 0 1 6.8 0v4.6') +
    p('M34 21.4v-1.4a3.2 3.2 0 0 1 6.4 0v8.2c0 7.4-4.6 12.4-11.4 12.4h-4.6c-6.8 0-11.4-4.8-11.4-11.4v-7.8') +
    p('M13 22.6c4.6-1.4 9.6-0.6 12.8 2.4c-2 2.4-5.4 3.4-8.6 3') +                            # polegar
    p('M17.4 41.2v4.2M31.6 41.2v4.2', ' stroke-width="2.6"'))                                # pulso

# reanimar: coração com o traço do batimento
svg('revive',
    p('M24 41.4C11.6 33 5.4 25.8 5.4 17.8 5.4 12 9.8 7.6 15.4 7.6c3.6 0 6.6 1.8 8.6 4.8 2-3 5-4.8 8.6-4.8 5.6 0 10 4.4 10 10.2 0 8-6.2 15.2-18.6 23.6z') +
    p('M9 24.6h8.4l2.8-5.6 4.6 11.6 3.2-8.4 2 2.4H39', ' stroke-width="2.8"'))

# mochila: corpo, alça de mão, bolso da frente com a tampa e as alças dos lados
svg('bag',
    p('M12.4 21.4c0-6.4 5-11 11.6-11s11.6 4.6 11.6 11v17.2c0 2.6-2 4.4-4.4 4.4H16.8c-2.4 0-4.4-1.8-4.4-4.4z') +
    p('M19.6 10.8V8.2c0-1.4 1-2.4 2.4-2.4h4c1.4 0 2.4 1 2.4 2.4v2.6') +
    p('M17.2 29.4h13.6v8.2c0 1-0.8 1.8-1.8 1.8H19c-1 0-1.8-0.8-1.8-1.8z') +
    p('M17.2 33.2h13.6M24 33.2v2.4', ' stroke-width="2.4"') +
    p('M17 22.6h14', ' stroke-width="2.4"') +
    p('M12.4 25.6H9.6v9.6h2.8M35.6 25.6h2.8v9.6h-2.8', ' stroke-width="2.4"'))

# pager: aparelho com antena, visor com texto e três teclas
svg('pager',
    p('M14.6 12.4h18.8c2 0 3.6 1.6 3.6 3.6v24.4c0 2-1.6 3.6-3.6 3.6H14.6c-2 0-3.6-1.6-3.6-3.6V16c0-2 1.6-3.6 3.6-3.6z') +
    p('M31 12.4V4.6') +
    p('M15.6 16.8h16.8v11.6H15.6z', ' stroke-width="2.4"') +
    p('M18.8 21h10.4M18.8 24.6h6.4', ' stroke-width="2.2"') +
    dot(17.8, 35.6, 2.0) + dot(24, 35.6, 2.0) + dot(30.2, 35.6, 2.0))

# loja: carrinho com a alça, cesto com divisões e rodas
svg('cart',
    p('M4.6 9.4h5.4l5.2 22.8h21.6') +
    p('M11.4 15.4h30.2l-3.8 11.8H13.8') +
    p('M21.2 15.4l1.4 11.8M31.2 15.4l-1 11.8', ' stroke-width="2.2"') +
    p('M12.8 21.4h27', ' stroke-width="2.2"') +
    '<circle cx="17.6" cy="38.4" r="3.4"/><circle cx="33.4" cy="38.4" r="3.4"/>')

# trocar de arma: arma (desenho próprio, cheia) com as duas setas girando em volta
svg('weapon_swap',
    p('M7 20.6L15.4 21.6V20.4H17.2L17.8 18.8H20.2L20.8 20.4H29.2V21.2H35L35.2 21.8H38.4L38.6 20.4H39.6L39.8 21.8H41.8V23.4H35.2L35 25H28.2'
      'L28.6 30.8L24.6 31.4L23.8 25H22.4L20.8 31.2H17.6L19.2 25H15.4L7 28z', ' fill="#fff" stroke-width="1"') +
    p('M9.6 14.4C13.2 9.2 18.2 6.6 24 6.6c6.4 0 11.8 3.2 14.8 8.4', ' stroke-width="2.8"') +
    p('M39.6 9.4l-0.6 5.8-5.6-1.2', ' stroke-width="2.8"') +
    p('M38.4 34C34.8 39 29.8 41.4 24 41.4c-6.4 0-11.8-3.2-14.8-8.4', ' stroke-width="2.8"') +
    p('M8.4 38.6l0.6-5.8 5.6 1.2', ' stroke-width="2.8"'))

# olhadinha: olho com íris, pupila e o brilho
svg('eye',
    p('M5 24c4.6-7.4 11.4-11.4 19-11.4S38.4 16.6 43 24c-4.6 7.4-11.4 11.4-19 11.4S9.6 31.4 5 24z') +
    '<circle cx="24" cy="24" r="6.6"/>' + dot(24, 24, 2.8) + dot(26.4, 21.6, 1.1))

# ---------------- veículo ----------------
# acelerador: velocímetro com o ponteiro lá em cima
svg('gas',
    p('M8.2 33.6A16.4 16.4 0 1 1 39.8 33.6') +
    p('M12.4 27.8l2.6 1M14.8 18.6l2.2 1.8M21.6 13.2l0.8 2.6M30.6 13.6l-1 2.6M37.4 19.6l-2.4 1.6', ' stroke-width="2.4"') +
    p('M24 29.4l10.6-9.8', ' stroke-width="3.4"') +
    dot(24, 29.4, 3.4) +
    p('M15.4 39.6h17.2', ' stroke-width="3"'))

# ré: carro de lado com a seta para trás
svg('reverse',
    p('M9.6 26.4v-4.2c0-1.2 0.8-2 2-2.2l5-0.8 4.4-5.2c0.8-1 2-1.4 3.2-1.4h7.2c1.2 0 2.2 0.6 2.8 1.6l3.2 5 2.4 0.6c1.2 0.4 2 1.4 2 2.6v4', ' stroke-width="2.8"') +
    p('M9.6 26.4h4M21.6 26.4h6.4M35.8 26.4h2.6', ' stroke-width="2.8"') +
    '<circle cx="17.6" cy="26.8" r="3.6" stroke-width="2.8"/><circle cx="31.8" cy="26.8" r="3.6" stroke-width="2.8"/>' +
    p('M38 38.6H11.4M17 33l-5.6 5.6 5.6 5.6', ' stroke-width="3.2"'))

# freio: disco com os furos e a pinça por cima
svg('brake',
    '<circle cx="22" cy="26" r="15.4"/>' +
    '<circle cx="22" cy="26" r="5"/>' +
    dot(22, 15.8, 1.6) + dot(30.8, 21.0, 1.6) + dot(30.8, 31.0, 1.6) + dot(22, 36.2, 1.6) + dot(13.2, 31.0, 1.6) + dot(13.2, 21.0, 1.6) +
    p('M30.8 8.2c5.4 2 9.4 6.6 10.6 12.2l-5 1.2c-0.8-3.8-3.4-7-7-8.6z', ' fill="#fff" stroke-width="2"'))

# ---------------- ilha / chat ----------------
# luneta: tubo no tripé
svg('telescope',
    p('M8.6 24.6l22-11.2 3.6 7.2-22 11.2z') +
    p('M30.6 13.4l6.8-3.4 3.6 7.2-6.8 3.4', ' stroke-width="3"') +
    p('M8.6 24.6l-2.8 1.4 1.8 3.6 2.8-1.4', ' stroke-width="2.6"') +
    p('M22.4 27.4l-6.4 15M23.6 27l6.4 15.4M23 27.2V43', ' stroke-width="2.8"'))

# conversar: balão com os três pontinhos
svg('chat',
    p('M10.8 8.8h26.4c2.6 0 4.6 2 4.6 4.6v15.4c0 2.6-2 4.6-4.6 4.6H22.4l-8.4 7v-7h-3.2c-2.6 0-4.6-2-4.6-4.6V13.4c0-2.6 2-4.6 4.6-4.6z') +
    dot(16.4, 21.2, 2.4) + dot(24, 21.2, 2.4) + dot(31.6, 21.2, 2.4))

# enviar: aviãozinho de papel
svg('send',
    p('M5.4 22.6L42.4 6.4 33.2 41.6l-9.8-11.4z') +
    p('M42.4 6.4L23.4 30.2v9.6l5.2-5.6', ' stroke-width="2.8"'))

# saltar do avião: a pessoa pulando para fora pela porta, com a seta da queda
svg('leap',
    p('M6.4 42.6V6.4h12.4v36.2', ' stroke-width="2.8"') +
    dot(27.4, 13.2, 3.6) +
    pl([(25.4, 18.0), (21.6, 26.6)], LIMB) +
    pl([(24.6, 19.6), (30.6, 21.6), (34.6, 18.4)], 3.6) +
    pl([(21.6, 26.6), (27.0, 31.4)], 3.6) + pl([(21.6, 26.6), (16.4, 31.0)], 3.6) +
    p('M30.4 34.4c4.4 1.4 7.6 4 9.4 7.8M40.4 36.2l-0.4 6.4-6-2', ' stroke-width="2.6"'))
print('ok', os.path.normpath(OUT))
