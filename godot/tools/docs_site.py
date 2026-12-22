#!/usr/bin/env python3
"""Monta as páginas do site (site/termos.html e site/privacidade.html) com o MESMO texto que o jogo mostra na tela
de Termos/Privacidade (godot/docs/pt.json, tela_docs.gd). O jogo não abre mais essas páginas: elas ficam no ar só
porque a Google e a Play Store pedem um endereço público da Política de privacidade.
Uso: python3 godot/tools/docs_site.py   (da raiz do repositório)"""
import html, json, os, re

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DOCS = os.path.join(RAIZ, "godot", "docs", "pt.json")
SITE = os.path.join(RAIZ, "site")

def inline(s):
    s = html.escape(s, quote=False)
    return re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)

def blocos(bs):
    out, lista = [], []
    def fecha():
        if lista:
            out.append("<ul>\n" + "\n".join("<li>%s</li>" % inline(x) for x in lista) + "\n</ul>")
            lista.clear()
    for b in bs:
        if b.startswith("- "):
            lista.append(b[2:])
            continue
        fecha()
        if b.startswith("> "):
            out.append('<div class="aviso">%s</div>' % inline(b[2:]))
        else:
            out.append("<p>%s</p>" % inline(b))
    fecha()
    return "\n".join(out)

def pagina(chave, arquivo, ui):
    d = json.load(open(DOCS, encoding="utf-8"))
    D, ui = d[chave], d.get("ui", {})
    t = D["titulo"]
    sec = D["secoes"]
    partes = []
    partes.append('<p class="data">%s</p>' % inline(D.get("atualizado", "")))
    if D.get("intro"):
        partes.append('<p class="intro">%s</p>' % inline(D["intro"]))
    if D.get("resumo"):
        partes.append('<div class="resumo"><b>%s</b>\n<ul>\n%s\n</ul></div>' % (
            html.escape(ui.get("resumo", "Resumo rápido")),
            "\n".join("<li>%s</li>" % inline(x) for x in D["resumo"])))
    partes.append('<nav class="indice"><b>%s</b>\n<ol>\n%s\n</ol></nav>' % (
        html.escape(ui.get("nesta", "Nesta página")),
        "\n".join('<li><a href="#s%d">%s</a></li>' % (i + 1, html.escape(s.get("c", s["t"]))) for i, s in enumerate(sec))))
    for i, s in enumerate(sec):
        partes.append('<h2 id="s%d"><span class="num">%02d</span> %s</h2>\n%s' % (i + 1, i + 1, html.escape(s["t"]), blocos(s["b"])))
    partes.append('<p class="fim">%s</p>' % html.escape(ui.get("fim", "Fim do documento")))
    doc = """<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s · DEADZONE</title>
<link rel="stylesheet" href="estilo.css">
</head>
<body>
<nav class="menu"><a href="index.html">Início</a><a href="privacidade.html">Privacidade</a><a href="termos.html">Termos de uso</a><a href="excluir.html">Excluir conta</a></nav>
<main class="texto doc">
<div class="logo">Deadzone</div>
<h1>%s</h1>
%s
</main>
</body>
</html>
""" % (html.escape(t), html.escape(t), "\n\n".join(partes))
    open(os.path.join(SITE, arquivo), "w", encoding="utf-8").write(doc)
    print("ok", arquivo, len(sec), "seções")

if __name__ == "__main__":
    pagina("termos", "termos.html", None)
    pagina("privacidade", "privacidade.html", None)
