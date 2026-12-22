# Deadzone no Godot — plano da migração

Objetivo: o jogo inteiro do Deadzone (versão JavaScript, 107 arquivos) recriado no Godot 4,
com TODAS as funções, itens, construções e mapas, e melhor (mais leve e mais bonito).
O jogo atual continua no ar até a versão Godot ter tudo.

## Etapas (cada uma gera um APK para testar)

| # | Etapa | O que entra | Situação |
|---|-------|-------------|----------|
| 1 | Base | nome/ícone/abertura, perfil salvo, **lobby igual ao atual**, escolha de modo, tela de carregamento, configurações, presente diário, conquistas/missões | **feito** |
| 2 | Mapa real | o mapa de 4×4 km do jogo (terreno, cidades, vilas, porto, presídio, hospital, Zênite, estradas, árvores, ruínas) exportado do jogo, otimizado por região, colisões e portas | **feito** (portas que abrem entram com o personagem) |
| 3 | Personagem | movimento estilo Free Fire, agachar/deitar/pular/escalar, câmera de ombro, olhadinha, 15 skins, roupas, paraquedas (skins) | |
| 4 | Combate | 20 armas reais (modelos e sons), tiro, recarga com carregador, miras 2x/8x, mira que cola + capa, soco/faca, granadas/fumaça/gel, escudo, recuo | |
| 5 | Loot e mochila | loot nas casas, mochila estilo PUBG, munição por calibre, colete/capacete, cura, zona de loot melhor, caixa de abate, airdrop | |
| 6 | Bots | IA dos bots (pegam arma, caçam, linha de visão, portas), derrubado/reanimar | |
| 7 | Battle Royale | avião, salto, paraquedas, zona, minimapa e mapa grande, marcações, killfeed, espectador, tela de fim e vitória, 50 jogadores | |
| 8 | Veículos | buggy, carro, helicóptero (Zênite), planadores | |
| 9 | Modos | Contra Squad (compras, rodadas, placar), Duelo, Sala de Treino + Vila de Treino | |
| 10 | Online | grupo/convite/amigos, pareamento, partidas online, Vila online, verificação de internet | |
| 11 | Progresso e loja | ranqueada/patentes, passe de batalha, loja, inventário de skins, missões, conquistas completas | |
| 12 | Atualização | atualização obrigatória na tela de carregamento (pacote .pck) | |

## Atualização sem reinstalar
- O APK publicado é a **base** (godot/version.json com `build == base`). As versões seguintes (`build > base`)
  viram só um pacote com os arquivos que mudaram (Deadzone-Godot-update-<build>.pck) — o GitHub monta sozinho.
- Na abertura (scripts/boot.gd, que fica fixo no APK) o jogo confere godot-version.json; se tiver versão nova,
  baixa o pacote numa linha separada (dá para sair do jogo e ele continua; se cair, continua de onde parou),
  confere, instala e abre o carregamento do jogo (scenes/Start.tscn).
- Regras para não quebrar a atualização: **não criar `class_name` novo** (usar `const X = preload(...)`),
  **não mudar o project.godot** (autoload, cena inicial, configurações). Se precisar, sobe o `base` = `build`
  (novo APK base).
- Para a atualização ficar pequena, quando ela passar de uns 40 MB vale fazer um APK base novo.
