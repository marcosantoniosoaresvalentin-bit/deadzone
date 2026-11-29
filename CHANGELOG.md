# Histórico de versões

## 3.57.0 — mapa novo de 4 × 4 km e 50 jogadores
- **Mapa novo (Ilha Zona Morta, 4 × 4 km contando a Ilha Zênite):** substitui o mapa antigo de 8 km. Mais leve e com tudo mais perto.
  - **Cidades:** Nova Esperança (a maior, com estádio), São Jorge, Rio Claro, Lagoa Seca e Campo Belo.
  - **Vilas só de casas (até 2 andares):** Vila Serena, Cerro Azul, Monte Alto e Recanto.
  - **Ilha Zênite:** o arranha-céu com o único helicóptero do mapa no topo.
  - **Locais:** Porto na beira da água (contêineres, 2 guindastes, píeres; uma estrada só passa na frente dele), Presídio novo (muro alto, 4 torres de vigia, celas, pátio), Hospital novo (prédio de 3 andares, heliponto, estacionamento), Escola, Base Militar, Fazenda, Pedreira, Usina, Posto e Galpões; ruínas e casinhas pelo campo; árvores, serras e lagoas.
- **50 jogadores por partida:** jogadores reais têm prioridade e os bots completam até 50.
- **Estradas de asfalto e de terra:** as vilas e o interior ganharam estradas de terra (sem faixa pintada). Toda estrada agora é desenhada colada no terreno: nenhuma flutua.
- **Nenhuma construção em cima de estrada:** casas, prédios e garagens que encostavam numa pista foram retirados.
- **Zona de loot melhor:** a cada partida um lugar é sorteado, recebe loot de nível alto a mais e aparece em amarelo ("LOOT MELHOR") no minimapa e no mapa grande. Saiu o loot espalhado na praia.
- **Veículos:** cerca de 11 no mapa, bem espalhados; 3 planadores.
- **Som dos passos:** no 2º andar e dentro de prédios agora é piso (não mais metal); na estrada é asfalto e na estrada de terra é terra.

## 3.56.2 — 60 FPS liberado e munição do treino corrigida
- **60 FPS:** no celular o jogo vinha travado em 30 FPS por padrão (limite para economizar bateria), por isso nunca passava de 30. Agora o padrão é 60 para todos; nas configurações dá para voltar a 30.
- **Placa de vídeo mais leve no celular:** a resolução de cada qualidade foi ajustada para telas de celular (Ultra desenhava em 2×, agora 1,5×; Alta 1,2×; Média 1×; Baixa 0,8×). A grama da Alta/Ultra fica num raio menor no celular.
- **Treino:** o pente volta a acabar e recarregar normalmente. Só a munição reserva é infinita, e aparece como ∞ (não 999).

## 3.56.1 — partida em grupo corrigida e pareamento no quadro do mapa
- **Partida em grupo:** o amigo convidado voltou a entrar na mesma partida do líder. A fila separada do Rush (de quando havia dois estilos) fazia o sistema do grupo ignorar o líder, que entrava sozinho com bots.
- **Pareamento estilo PUBG:** ao tocar em Iniciar, o lobby continua na tela. O quadro do mapa mostra o mapa escolhido e, ao lado, "PAREANDO 00:05" (tempo desde que você iniciou) e o tempo estimado.
  - Quando o líder inicia, todos do grupo veem o mesmo no quadro deles.
  - Tocar no quadro do mapa (ou em Iniciar) durante o pareamento pergunta se você quer cancelar.
  - A tela de carregamento só aparece quando a partida começa de verdade.

## 3.56.0 — desempenho, munição infinita no treino, soco e postura mais rápida no online
- **Desempenho (o maior ganho até agora):**
  - O jogo não recalcula mais, a cada quadro, a posição de dezenas de milhares de objetos parados (prédios, muros, ruas, árvores) nem de objetos escondidos (bots longe, peças desligadas). Era quase metade do processamento.
  - Saiu a resolução dinâmica, que mudava o tamanho da imagem no meio do jogo e causava travões de 3 a 5 FPS.
  - No teste, o tempo de processamento por quadro caiu cerca de 42%.
- **Treino:** munição infinita (só na Sala de Treino e na Vila de Treino).
- **Soco/faca:** agora acerta em todos os modos: bots e jogadores do Contra Squad e Duelo, jogadores do Battle Royale online, bonecos e jogadores do treino. O botão de tiro sem arma não é mais anulado.
- **Online mais rápido:** agachar e deitar aparecem quase na hora para os outros (a postura é enviada assim que muda, e a transição ficou mais rápida). O pulo agora também aparece para os outros jogadores.

## 3.55.3 — imagem nítida, personagem novo de longe e deitado no online
- **Imagem não embaça mais:** na qualidade Alta/Ultra, o jogo não baixa a resolução nem encurta a distância/neblina sozinho. Saiu a qualidade automática da 3.55.1. Na Baixa/Média, a resolução dinâmica só desce até 85%.
- **De longe aparece o personagem novo:** antes, a partir de 30 a 70 m, jogadores e bots viravam o boneco antigo, verde e quadrado. Agora é sempre o personagem novo; de longe, a animação só atualiza com menos frequência para não pesar.
- **Postura no online:** o jogo agora envia se você está em pé, agachado ou deitado (Battle Royale online, Contra Squad, Duelo e Vila de Treino). Quem está deitado aparece deitado para os outros (antes aparecia agachado), e quem está em pé não fica mais agachado sozinho.

## 3.55.2 — contador de FPS no canto
- O contador de FPS saiu de cima da barra de armas e foi para o canto de cima, à esquerda, ao lado do contador de abates e moedas, menor.

## 3.55.1 — qualidade automática quando o FPS cai
- **Qualidade automática:** se o FPS ficar muito baixo por 6 segundos seguidos numa partida (abaixo de 20 com limite de 30 FPS, ou abaixo de 30 sem limite), o jogo baixa sozinho um nível de qualidade (resolução, grama, efeitos) e guarda essa escolha. Não aparece mensagem.
- A resolução dinâmica agora pode descer mais (até 60%) quando o celular está pesado.

## 3.55.0 — o jogo inteiro no estilo Rush (Free Fire)
- **Um estilo só:** saiu a escolha Realista/Rush. O jogo todo (Battle Royale, Contra Squad, Duelo e Treinamento) agora usa o sistema do Rush:
  - mira em ponto;
  - mira que cola no inimigo e capa no botão de tiro;
  - o botão de tiro não abre a mira;
  - recuo menor;
  - movimento 30% mais rápido.
- **Treinamento:** é a Sala de Treino + Vila de Treino online.
- **Patente:** volta a ser uma só (a do jogo).
- **Configurações:** a aba "Modo Rush" virou "Sensibilidade". Saiu a opção antiga "mirar ao atirar".
- **Olhadinha:** o botão do olho saiu de perto do botão de tiro e foi para o canto direito, embaixo do minimapa.

## 3.54.2 — tiro atravessa a faixa da Sala de Treino e Rush mais rápido
- **Sala de Treino:** tirei a parede invisível da linha de tiro (a bala batia nela e não chegava nos bonecos). O jogador continua sem poder passar da faixa.
- **Rush:** o personagem anda e corre 30% mais rápido (o modo Realista continua igual).

## 3.54.1 — Sala de Treino online, teto novo e números de dano
- **Sala de Treino online:** todo mundo que está na sala se vê (área segura: lá ninguém leva dano). O contador mostra quantos jogadores estão na sala. A troca de tiro continua só na Vila. Na sala, a mira do Rush não cola em jogadores.
- **Teto do galpão** refeito: inteiro, claro por dentro e com luminárias (sem as faixas bugadas).
- **Números de dano sem emoji:** cabeça em **vermelho**, corpo em **amarelo** e braços/pernas em **branco**. No registro de abates, o tiro na cabeça aparece como "CAPA" em vermelho.

## 3.54.0 — Treinamento do Rush: Sala de Treino + Vila online
- **Sala de Treino** (onde o treinamento começa): galpão fechado com
  - **ARSENAL (lojinha grátis)**: chegue perto do balcão e toque em ARSENAL. Abas Fuzis, Escopetas, Snipers, Pistolas e Itens, com a foto de cada arma. A arma vem com munição e troca a do mesmo espaço;
  - **bonecos de treino** a 6, 7, 10, 12 e 20 m atrás de uma barreira (não dá para chegar perto). Caem quando "morrem" e levantam sozinhos. A mira do Rush cola neles para treinar a capa;
  - **boneco correndo** de um lado para o outro lá no fundo (29 m), atrás de outra barreira;
  - **porta VILA DE TREINO**: entre nela e a tela de carregamento leva você para a Vila.
- **Vila de Treino agora é ONLINE**: todo mundo que entra se encontra e troca tiro (cabeça conta em dobro). Morreu, volta em outro ponto da Vila. Mostra quantos jogadores estão online e seus abates, e você ouve os tiros dos outros. Uma porta SALA DE TREINO leva de volta.
- **Vila**: saíram as mesas e os bots. Entraram 2 casas de 2 andares (porta, janelas abertas para atirar, escada e segundo andar) e mais containers (alguns empilhados).

## 3.53.1 — placar menor e área de espera menor
- **Placar do topo e moedas menores** (Contra Squad e Duelo).
- **Área de espera bem menor** (cerca de 10 × 4 m) e só com as laterais amarelas baixas, sem o chão pintado. O espaço em que você fica preso diminuiu junto.

## 3.53.0 — Vila de Treino (Rush) e atualização com barra de verdade
- **Atualização:** agora o jogo confere e baixa a atualização ANTES de carregar. Antes, o carregamento do jogo travava a tela e escondia a barra. A barra mostra "Baixando atualização X MB / Y MB" e a porcentagem do começo ao fim, instala e abre o jogo sozinho. Sem atualização, entra direto.
- **Treinamento do Rush: Vila de Treino** (mapa novo, ilha própria):
  - cidadezinha de 100 × 100 m fechada por muro de 10 m com parede invisível por cima;
  - galpão grande, 7 casas, containers, caixotes, barris e muretas;
  - arsenal na entrada: 4 mesas com todas as armas, munição, miras, colete e capacete (o que você pega volta para a mesa);
  - 2 bots parados na frente do arsenal para treinar a capa, e 4 bots correndo de um lado para o outro no pátio do meio;
  - os bots não atiram; derrubados, somem e voltam em 1,5 s. Você não morre. Botão Sair volta ao lobby.
- Na tela de modos, a aba Treinamento mostra a Vila de Treino no Rush e o Campo de Treino no Realista.

## 3.52.2 — Contra Squad e Duelo: timer novo, moedas no topo e área amarela
- **Compras em 10 s** (antes 20 s), com relógio de verdade: o tempo não atrasa mais quando o celular pesa.
- **Um timer só, no placar do topo** (estilo Free Fire, no visual do Deadzone): sua equipe (pontos e quem está vivo) | RODADA · tempo · fase | equipe inimiga. Mostra as compras, a zona fechando e "FORA DA ZONA". Sumiram o placar antigo, o texto da zona e a bússola nesses modos.
- **Moedas sempre visíveis** no topo durante a partida, com animação quando você ganha.
- **Área de espera com bordas amarelas** de novo (chão, faixa e paredes amarelas e faíscas subindo). Ela estava escondida embaixo do chão das arenas.
- Vale para o Contra Squad e o Duelo, nos modos Realista e Rush.

## 3.52.1 — Rush: trava de mira refeita (estilo Free Fire)
- **Tocou no tiro perto do inimigo:** a mira cola no corpo (uns 60 cm de tolerância, um pouco mais de longe) e segue ele andando a cada quadro. O ponto fica exatamente em cima do personagem: a mira agora corrige pela câmera de ombro.
- **Puxou o botão de tiro para cima:** a mira sobe e PARA na cabeça (capa) e o tiro sai. Puxar demais não passa da cabeça.
- **O dedo do botão de tiro não tira mais a mira do inimigo.** Para soltar, passe o outro dedo na tela para o lado ou solte o botão.
- **Pistola, sniper e escopeta:** 1 tiro por puxada; desça um pouco o dedo (volta ao corpo) e puxe de novo. Mais tempo para puxar antes do tiro sair (0,23 s).
- **Fuzil:** começa a atirar na hora, colado no corpo; puxou, vai para a cabeça e continua atirando.

## 3.52.0 — jogo só online
- **Só online:** sem internet, o jogo não abre. Aparece a tela "Erro de conexão" com "Tentar novamente", como no Free Fire e no PUBG Mobile.
- **Caiu a internet no meio do jogo:** a tela "Conexão perdida · Reconectando..." bloqueia o jogo. Se voltar em até 30 segundos, você continua; passou disso, a partida é encerrada e você volta ao lobby.
- A conexão é conferida a cada 5 segundos com um pedido mínimo, sem nenhum dado do jogador.

## 3.51.5 — barra de atualização com MB
- A barra da atualização na tela de carregamento mostra quanto já baixou e o total (ex.: 7,2 MB / 9,5 MB) e a porcentagem, como no PUBG Mobile.

## 3.51.4 — atualização automática na tela de carregamento
- **Atualização obrigatória e automática:** ao abrir o jogo, ele confere se há versão nova antes de deixar entrar. Se houver, baixa e instala sozinho na tela de carregamento, com barra de progresso, sem perguntar nada.
- **Reabre sozinho:** ao terminar, o jogo abre já atualizado. Não precisa fechar e abrir o app.
- **Sem internet** não entra; o jogo tenta de novo sozinho a cada 5 segundos (ou no botão "Tentar de novo").
- Com o jogo aberto no lobby, se sair versão nova, ele atualiza do mesmo jeito.

## 3.51.3 — Rush: mira em ponto e capa no botão de tiro
- **Mira em ponto:** no Rush, a mira agora é um pontinho (sem o "+").
- **Sem grude automático:** a mira não fica mais presa no inimigo. Passar o dedo na tela mexe a mira normalmente.
- **Capa:** toque no botão de tiro e puxe para cima com a mira bem perto do inimigo (uns 35 cm do corpo). A mira trava na cabeça e o tiro sai. Longe disso, ela não trava.
- **Para soltar:** passe o dedo para o lado (no botão ou na tela) ou solte o botão.
- **Pistola, sniper e escopeta:** 1 tiro por puxada. Desça o dedo um pouco e puxe de novo para o próximo. O fuzil vai atirando colado enquanto você segura.
- **Sensibilidade do Rush:** os controles de Configurações > Modo Rush não valiam depois de mexer neles; agora valem na hora e ficam salvos.

## 3.51.2 — mira do Rush colada de verdade
- **Rush:** o botão de atirar NÃO puxa mais a mira (o "mirar ao atirar" vale só no modo Realista). No Rush, só o botão de mirar abre a mira.
- **Mira colada:** a assistência agora roda dentro de cada quadro do jogo e segue o inimigo andando (corpo ou pé, nunca a cabeça sozinha). O tiro sai exatamente no ponto travado.
- **Capa:** com a mira colada, puxar para cima leva a mira à cabeça e dispara. Pistola, sniper e escopeta dão 1 tiro por puxada (puxa, atira, puxa, atira). O fuzil continua atirando enquanto você segura o dedo depois de puxar.
- Contra Squad 4x4 volta a ter o tamanho certo; bots das arenas desviam das paredes.

## 3.51.1 — mira do Rush estilo Free Fire e bots sem travar
- **Rush:** a mira agora GRUDA no inimigo perto do centro (no corpo, ou no pé se você mirar baixo), mesmo sem atirar, e fica mais "pesada" em cima dele.
- **Capa:** arrastar o dedo para cima solta a mira, ela sobe e TRAVA na cabeça; puxar para baixo solta a cabeça.
- A assistência não briga mais com o dedo (antes não dava para puxar a mira enquanto atirava).
- No Rush o tiro é do quadril: o botão de atirar não liga a mira sozinho.
- **Bots do Contra Squad/Duelo** desviam de paredes e contêineres em vez de ficarem empurrando a parede.
- **Contra Squad 3x3/4x4** voltou a funcionar (um script antigo transformava todo Contra Squad em 1x1).

## 3.51.0 — Modo Rush (estilo Free Fire)
- Novo estilo **Rush**, escolhido na tela de modo (Realista | Rush). Mesmos mapas e modos: Battle Royale (Ranqueada/Normal), Contra Squad, Duelo e Treinamento.
- **Mira com assistência:** atirando (ou mirando) com um inimigo perto da mira, ela gruda no peito dele.
- **Dar capa:** arrastar o dedo para cima enquanto atira leva a mira até a cabeça.
- Recuo menor no Rush.
- **Olhadinha:** botão do olho (só no Rush) — segurando, a câmera gira em volta do personagem sem mudar para onde ele corre.
- **Configurações > Modo Rush:** sensibilidade Geral, Ponto vermelho/holográfica, Mira 2x, Mira AWM (8x) e Olhadinha (valem só no Rush).
- **Patente separada:** pontos do Rush não se misturam com os do modo realista.
- **Fila online separada:** jogador do Rush só cai com jogador do Rush.
- O modo realista continua exatamente como era.

## 3.50.1 — bots do Contra Squad e Duelo
- **Bots voltaram a atirar** (aliados e inimigos): esses mapas ficam numa ilha a 3 m de altura e a linha de tiro dos bots era testada a 1,3 m do nível do mar, dentro do chão — o tiro nunca saía.
- **Bots não atravessam mais contêineres/caixas**: a colisão deles lia o giro do corpo como se fosse a altura do pé e deixava passar.
- Tiros dos bots nesses modos agora usam os sons reais das armas.
- Tela de modo: Ranqueada/Normal só aparece no Battle Royale.

## 3.50.0 — nova tela de modo e mapa
- Tela nova, tudo num lugar só: abas **Battle Royale · Contra Squad · Duelo · Treinamento** no topo; cada aba mostra os mapas dela com foto, nome, tamanho e descrição.
- Lateral **Ranqueada / Normal** (Battle Royale): partida Normal não mexe na patente; as missões contam nas duas.
- Embaixo: tamanho da equipe (Solo/Duo/Trio/Squad, 3x3/4x4, 1x1/2x2), "Completar equipe", **Salas** (sala personalizada de Duelo/Contra Squad) e **CONFIRMAR**.
- Treinamento agora é escolhido aqui e começa pelo INICIAR do lobby.
- O cartão de modo do lobby mostra a foto e o nome do mapa escolhido.
- A tela já suporta mapas que precisam ser baixados (apagados, com botão Baixar e barra de progresso); hoje todos os mapas já vêm no jogo.

## 3.49.0 — sons de tiro reais em alta qualidade
- Todos os tiros refeitos a partir das gravações originais de armas reais (The Free Firearm Sound Library, CC0, 96 kHz): AR-15, AK-47, SKS, Carl Gustav 9 mm, PPSh, escopetas CD/Nova/Winchester 12/Mossberg, pistolas PPQ/Bersa/1911, rifles Springfield 1917/Mosin/Savage.
- Antes: mono, 80 kbps, cortados em ~1 s, sem eco. Agora: estéreo, 128 kbps, com o eco natural do tiro.
- Cada arma tem som de PERTO (estalo forte) e de LONGE (gravado a média distância); o jogo mistura os dois conforme a distância e abafa os tiros distantes.
- Limite de 12 tiros soando ao mesmo tempo (o automático não embola nem pesa no celular).

## 3.48.0 — correção geral de travamento
- **Portas:** as ~7.200 portas do mapa eram desenhadas uma a uma (folha + maçaneta = 2 desenhos cada); agora são poucas malhas instanciadas por região. Abrir/fechar continua igual.
- **Vidros:** as janelas eram 1 malha por prédio; agora são juntadas por região (e continuam quebrando com tiro).
- Perto de cidade, os desenhos por quadro caíram de ~410 para ~80–220 (depende para onde se olha).
- **Qualidade Baixa** mais leve: o chão lê 4 texturas por pixel em vez de 10; terreno detalhado só até 330 m; do avião/paraquedas os objetos somem a partir de 420 m (antes 650 m). No paraquedas, ~270 mil triângulos em vez de ~470 mil.

## 3.47.1 — bots usam as portas das casas
- Todas as casas com interior agora informam a porta da frente aos bots: eles caminham até a porta, abrem, entram e saem (antes tratavam a casa como parede e nunca entravam).
- Dentro da casa o bot ainda não conhece as divisórias dos cômodos: se não alcançar o loot em ~12 s, desiste e sai.

## 3.47.0 — bots mais inteligentes
- Os bots caem **sem arma** e vão atrás de arma; com arma mas **sem munição**, vão atrás de munição. Só caçam jogadores/bots depois de ter arma **e** munição (cada munição pega dá 90 tiros e acaba de verdade).
- Bot desarmado ou sem munição **não persegue** ninguém, mesmo vendo.
- Bot armado **enxerga até 180 m** e vai atrás do alvo para matar, mas **só atira com linha de visão livre**: não atira através de parede nem de fumaça. Se o alvo está atrás de uma parede, ele corre para ficar de frente.
- Dentro de uma casa, o bot não atira em quem está fora (só se o alvo estiver na mesma casa).
- Acerto cai com a distância (mais difícil de longe).
- Correção: em morros altos (mais de 60 m) os bots não enxergavam o jogador e os sons paravam; agora funciona em qualquer altura.

## 3.46.3 — coronha no ombro direito
- A arma estava no ombro esquerdo e acima do ombro; agora a coronha encosta no ombro **direito** do personagem. A mão de trás (pegada) é a do lado direito e a da frente é a esquerda.

## 3.46.2 — coronha no ombro
- Fuzis, escopetas, sniper e submetralhadoras agora ficam com a coronha apoiada no ombro direito e a arma na altura do ombro; a pistola é segurada com os dois braços esticados na frente.

## 3.46.1 — arma fora do corpo e recarga por tipo de arma
- A arma agora avança e a coronha vai para o lado, então sniper, rifle e escopeta não atravessam mais o corpo nem saem pelas costas.
- A mão da frente segura mais perto (o braço não precisa esticar além do alcance).
- **Recarga por tipo:** pistola e rifles trocam o pente (cai no chão e pega outro no cinto); escopeta (4 cartuchos) e sniper (2) recarregam cartucho por cartucho.

## 3.46.0 — arma na altura do peito e recarga de verdade
- O personagem segura a arma mais alta (altura do peito), com as duas mãos.
- **Recarga com troca de pente:** a arma inclina, a mão esquerda puxa o pente, ele cai no chão, a mão pega um pente novo no cinto, encaixa e volta ao apoio da frente.

## 3.45.0 — atualização na tela de carregamento
- O jogo confere a versão assim que abre (por cima da tela de carregamento, como o PUBG Mobile). Se houver versão nova, aparece "Atualização disponível" com o botão Atualizar, a barra de progresso e Reiniciar; não dá para pular a atualização.

## 3.44.1 — menos desenhos por quadro
- A munição e outros itens no chão tinham ~49 peças cada (49 desenhos por caixa); agora são poucas. Perto das cidades, os desenhos por quadro caíram de ~690 para ~420 (medido no jogo).
- As árvores agora também juntam as peças por material.
- Resolução interna da qualidade Baixa e Média voltou a ser mais nítida (85% e 110%).

## 3.44.0 — desempenho em celulares fracos
- Celulares com pouca memória (4 GB ou menos) ou poucos núcleos passam automaticamente para a qualidade **Baixa** (uma vez; dá para mudar nas configurações). Os demais ficam no **Médio**. Todos com 30 FPS.
- Resolução interna menor nas qualidades Baixa e Média; distância de visão menor (Baixa 150 m, Média 210 m); o ajuste automático de distância agora pode baixar mais quando o FPS cai.

## 3.43.1 — menos ruas nas cidades
- Dentro das cidades fica só a estrada principal (a que dá acesso à cidade); as travessas e rotatórias de asfalto foram removidas. As casas continuam espalhadas.

## 3.43.0 — cidades orgânicas e avião alto
- **Cidades sem malha quadrada**: 19 cidades agora têm avenida principal curva, travessas e rotatórias, com casas dos dois lados e atrás delas;
  acabou o asfalto cercando cada quarteirão e o contorno quadrado. Muito mais casas por cidade.
- **Avião**: voa a 900 m (antes 450 m, bem perto das montanhas) e mais rápido (120 m/s, antes 62).

## 3.42.0 — cidades maiores, bugs do arco e da luneta
- **Arco**: corrigido o estilhaço marrom na tela ao trocar de arma (o arco largado no chão era montado errado).
- **Luneta 2x e 8x**: voltou a mostrar a imagem na lente (o corte de peças coladas no olho cortava a própria lente, ficava só o tubo preto).
- **Cidades**: muito mais quarteirões nas maiores cidades, alguns quarteirões vazios nas bordas (praças/terrenos), e vielas de casas saindo
  das cidades para fora, então a cidade não termina mais em um quadrado de asfalto.
- **Fazenda grande**, porto, base, usina, galpões, escola, praia, posto e pedreira com vários prédios em volta (celeiros, casas, galpões, escritórios).
- **Menos distância desenhada** no avião e paraquedas (antes enxergava ~6 km, agora ~3 km) e nos objetos vistos de cima.
- Encostas com menos rocha branca e mais grama.

## 3.41.0 — relevo e estradas
- **Estradas não flutuam mais**: o terreno embaixo da pista agora segue exatamente a altura do asfalto (antes ficava até 1,6 m abaixo em ladeiras). Medido nas 39 estradas: de 6.777 pontos flutuando para 16.
- **Mais relevo**: cadeias de montanhas em cristas, morros ondulados e vales; planícies continuam planas e as cidades ficam em terreno nivelado.
- **Vegetação por regiões**: campos abertos sem árvore nenhuma, mata esparsa e florestas densas (bem menos árvores no total).
- Terreno detalhado até 900 m do jogador (antes 620 m) para a pista acompanhar o chão.

## 3.40.0 — mais casas e ruínas
- **Mais casas pelo campo**: ~90 casas em 40+ sítios e povoados pequenos, perto das estradas.
- **Locais em ruínas** (paredes quebradas, entulho, vigas caídas, loot e colisão): Vila Abandonada / Povoado Esquecido / Aldeia Velha,
  Igreja Velha (torre do sino partida), Forte Antigo (muralha e fortaleza), Fábrica Velha (chaminé e tanques) e Faróis na costa.
- Todos aparecem no mapa com nome e só são desenhados perto do jogador.

## 3.39.1 — ilha realista
- **Costa de ilha de verdade**: penínsulas, baías e pontas (não é mais um quadrado); praias largas de areia em alguns
  trechos, falésias de pedra em outros e praia normal no resto.
- **Relevo**: serra principal e mais 5 serras isoladas, morros, planaltos e 3 lagoas.
- **21 cidades e vilas** (maiores e menores, de 4 a 12 quarteirões) + 9 locais especiais, todos em terra firme e bem
  distantes; 39 estradas desviando de lagoas e serras; 146 veículos.
- A grama não nasce mais dentro d'água.

## 3.39.0 — mapa grande (8 x 8 km), primeira versão
- **Mapa de ~7,6 x 7,6 km** (antes ~0,9 km): ilha principal com serra, morros e vale, mais a Ilha Zênite ligada por uma ponte.
- **12 cidades e vilas** bem distantes (Nova Esperança, São Jorge, Lagoa Seca, Vila Nova, Campo Belo, Pinheiral, Rio Claro,
  Santa Luz, Vila Rubra, Cerro Azul, Monte Alto, Zênite) e os locais especiais (base militar, escola, porto, galpões, posto,
  fazenda, pedreira, praia, usina) espalhados pelo mapa.
- **Renderização por proximidade**: o terreno é dividido em 289 blocos que ficam detalhados só perto de você e simples
  longe; prédios, árvores, estradas e luzes somem quando estão longe.
- **24 estradas** ligando os locais, **104 veículos** pelas estradas, 55 mil árvores/arbustos/pedras, avião mais rápido,
  zona e mapa grande refeitos para o tamanho novo (zoom de até 40x).
- As arenas (duelo, mata-mata e treino) continuam iguais, em ilhas separadas.

## 3.38.0 — lunetas, miras de ferro e escudo destrutível
- **Lunetas (2x e 8x)**: como nos battle royales — o tubo da luneta aparece e a imagem ampliada fica só dentro da lente
  (antes a 8x deixava a tela preta em volta).
- **Miras de ferro**: a parte da arma colada no olho (coronha/caixa) não aparece mais cortada na tela de mira; nas armas
  sem mira de trás aparece um aro alinhado com a mira da frente; M870 e Serrada miram por cima com alça e bolinha e o
  cabo continua visível; luvas não tapam mais a mira.
- **Escudo**: mais alto (1,55 m, dá para ficar agachado atrás), placas um pouco mais estreitas e janela de tiro mais larga
  com vidro, na altura do olho agachado (dá para atirar por ela; o vidro trinca e deixa a bala passar).
- **Escudo destrutível**: cada tiro deixa uma marca no ponto exato onde pegou; vários tiros no mesmo ponto abrem um furo
  redondo ali (a bala passa). Pistola ~35 tiros, fuzil ~22, fuzil pesado ~14, escopeta ~9 disparos (mais longe = mais
  tiros). Snipers furam com um tiro só (pesadas até 150 m, comuns até 40 m) e acertam quem está atrás.
  Marcas e furos aparecem para todos no online.

## 3.37.4 — escopetas sem mira de trás
- M870 e Serrada (sem mira de trás no modelo): a mira passa por cima da arma e ganhou uma alça com bolinha na ponta do
  cano, exatamente no centro da tela (antes a tela de mira mostrava só um bloco preto).

## 3.37.3 — miras de ferro alinhadas
- O jogo mede, em cada arma, o centro do aro (ou entalhe) da mira de trás e inclina levemente a arma na tela de mira
  para que ele fique na mesma linha da ponta da mira da frente. Resultado: a ponta da frente aparece no meio do aro de
  trás, exatamente no centro da tela, onde o tiro vai. Feito nas 20 armas.

## 3.37.2 — arco ajustado
- Ao mirar/puxar, o braço do arco fica **esticado para a frente** e a mão da corda para no rosto (antes atravessava as costas).
- O anel de mira voltou a ficar **preso na lateral do arco**, com o ponto de mira no centro dele.
- A flecha fica **apoiada ao lado** da madeira (não atravessa mais o arco).

## 3.37.1 — sem travamentos, miras de ferro certas e arco novo
- **Travamentos corrigidos**: o visual novo brigava com o sol que segue o jogador (sombras tremendo e cena sendo refeita a
  cada 2 s) e a vinheta pesava no celular; agora fica só a correção de cor, que não custa nada.
- **Sombras**: opção em Configurações -> Gráficos (Ligadas/Desligadas); no celular começam desligadas.
- **Miras de ferro**: a altura da mira de cada uma das 20 armas é medida no próprio modelo; a ponta da massa de mira fica
  exatamente no centro da tela, onde o tiro vai (antes era preciso mirar mais alto). Snipers pesadas sem luneta miram por cima.
- **Arco novo** (modelo realista de madeira) no lugar do antigo: na mão, nas costas, no chão e na mira (ao lado, com a
  visão livre); a corda estica ao puxar.

## 3.37.0 — visual realista, sem clima
- **Sem sistema de clima**: a partida é sempre de dia (sem chuva, neblina, noite ou entardecer sorteados).
- **Visual novo**: correção de cor de cinema em todos os objetos (verdes naturais em vez de verde-limão, contraste e
  saturação equilibrados, sombras levemente frias e luzes quentes), céu azul mais profundo com névoa no horizonte,
  neblina da cor do horizonte (mais profundidade), sol mais quente, luz ambiente mais suave, sombras mais macias e
  vinheta leve nas bordas. Feito dentro do sombreador, sem custo extra de desempenho.

## 3.36.0 — atualização dentro do jogo
- **Atualizar sem baixar outro APK**: ao abrir o jogo (no lobby), ele confere se existe versão nova. Se houver, aparece
  "Atualização disponível" -> Atualizar (barra de progresso) -> Reiniciar, e o jogo abre já atualizado. O pacote é
  conferido (SHA-256) antes de instalar e os dados salvos continuam. Esta é a última versão que precisa ser instalada pelo APK.

## 3.35.1 — alças da mochila
- **Alças novas** feitas sob medida no corpo do personagem: saem do topo da mochila, passam por cima dos ombros, descem
  pela frente do peito (com fivela de ajuste) e voltam por baixo dos braços. As alças antigas do modelo, que ficavam
  por dentro do corpo, foram removidas.

## 3.35.0 — HUD novo, mapa novo, caixa de morte e mochila nível 1
- **Personagem**: sem a "touca" antiga por cima da cabeça.
- **Mapa grande** (no chão, avião e paraquedas): missões diárias ao vivo à esquerda (recolhíveis), zoom com + / − / barra /
  pinça, arrastar com o dedo, uma marcação só (tocar de novo apaga), botão Excluir e rota do avião.
- **HUD novo**: moedas e abates à esquerda (vivos só no avião); minimapa quadrado à direita com configurações, microfone,
  som e mensagens rápidas, e o botão de marcar embaixo; "Nos arredores" com foto do item e nome (2 por vez, rolagem,
  troca rápida quando a mochila está cheia); armas grandes + pistola menor, cura e arremessáveis só com ícones;
  barras de colete (em cima) e vida (embaixo).
- **Escopeta e sniper**: no botão com "mirar enquanto atira", segurar mira e soltar dispara; no outro botão, dispara no toque.
  Mira da escopeta não tapa mais a visão.
- **Caixa de morte**: bot ou jogador eliminado deixa uma caixa com o loot dele.
- **Mochila nível 1 nova** (modelo realista remodelado e pintado: verde-oliva, alças pretas, colchonete, bolso lateral);
  aparece nas costas do personagem e dos bots e no chão. Níveis 2 e 3 usam o mesmo visual por enquanto.
- A partida começa **sem mochila** (pouco espaço).
- **Planador**: o próprio personagem pilota sentado no banco; o boneco que ficava no planador depois de sair foi removido.
- Colete e mochila voltaram a aparecer/sumir no corpo conforme o equipamento.
- Lista de itens do chão atualiza menos vezes por segundo (mais leve).

## 3.34.0 — personagem próprio do Deadzone e mais ossos
- **Personagem próprio**: rosto remodelado (nariz mais largo, queixo e mandíbula mais fortes, maçãs do rosto e
  sobrancelhas mais marcadas, crânio mais largo), cabelo e sobrancelhas escuros, barba mais cheia, olhos castanhos,
  pele mais bronzeada, ombros mais largos, cintura e barriga mais secas com abdômen marcado e tatuagem de mira no braço.
- **Mais ossos em movimento**: os 30 ossos dos dedos agora mexem (a mão fecha na arma, relaxa parada, abre e espalma
  ao apoiar no obstáculo, segura o paraquedas), os punhos dobram, as clavículas sobem ao alcançar, os pés apontam no
  salto e no ar, e o personagem pisca os olhos.

## 3.33.0 — personagem novo realista
- **Personagem novo** no lugar do antigo (que era um avatar de desenho): homem realista — rosto, pele, olhos, barba e cabelo de foto, 1,80 m, corpo atlético — começando
  **só de cueca** (as roupas virão como skins). Texturas em alta (2048 px) com mapas de relevo, contraste e nitidez
  ajustados. Funciona em todas as animações: parado, andar, correr, agachar, deitar/rastejar, mirar, paraquedas,
  derrubado e no lobby; bots também usam o modelo novo.

## 3.32.1 — paraquedas DEADZONE RED novo
- **Paraquedas "Deadzone Red" refeito**: em cima, vermelho escuro com brilho no centro, fibra de carbono e colmeia,
  lâminas vermelhas com filetes dourados, pontas pretas com divisas e o nome DEADZONE (DEAD cromado, ZONE vermelho
  incandescente) numa placa angular preta com bordas vermelha e dourada. Embaixo, só cores (sem nome): faixas
  diagonais e um losango central preto, vermelho e dourado.
- O desenho agora acompanha a curva do velame e fica centralizado (antes ficava deslocado).

## 3.32.0 — paraquedas DEADZONE RED
- **Paraquedas "Deadzone Red"** (skin personalizada): em cima, fundo grafite com o nome **DEADZONE** grande
  (DEAD branco, ZONE vermelho), bordo de ataque vermelho com friso branco, pontas vermelhas em V e faixa de
  perigo vermelha e preta no bordo de fuga; embaixo, vermelho com emblema de mira no centro e faixas pretas
  nas pontas (sem nome). Grátis por enquanto (já disponível no inventário) e é a recompensa do **nível 1** do
  Passe Deadzone.

## 3.31.0 — campo de treino
- **Campo de Treino** (botão TREINO no menu do lobby): mapa separado, numa ilha própria, sem nenhum texto na tela.
  - 4 mesas com todas as armas, lunetas, silenciador, munição de todos os calibres, kits, granadas, escudo,
    capacete, colete e mochila — o que você pega volta para a mesa depois de alguns segundos.
  - Estande de tiro com bancada e baias: alvos-silhueta a 10, 25, 50, 100, 150 e 200 m (distância pintada no chão),
    mais um alvo que anda de um lado para o outro a 40 m. O alvo cai quando é atingido (som de metal, mais agudo
    na cabeça; granada também derruba) e levanta sozinho.
  - Muretas e containers no meio do campo para treinar cobertura.
  - Sem zona, sem bots, sem morrer, sem contar para patente/missões. Botão Sair volta ao lobby.
- Corrigido: o painel do Passe de Batalha no lobby tinha saído do lugar.

## 3.30.0 — passos por tipo de chão, portas arrombadas e planador no online
- **Sons de passos** seus e dos inimigos, diferentes para grama/terra, areia, asfalto, concreto, madeira (dentro
  das casas), metal (containers, torres, escadas) e água rasa. Os dos inimigos vêm com direção (esquerda/direita)
  e ficam mais altos quanto mais perto (até ~35 m); agachado pisa mais baixo, deitado não faz barulho.
- **Portas arrombadas**: tiro ou explosão abre a porta fechada na hora, com estrondo.
  (Os vidros das janelas já quebravam com tiro, explosão e ao passar por eles.)
- **Planador no online**: os 3 planadores ficam nos mesmos lugares para todos; quando alguém voa, os outros
  veem o planador no ar com o piloto sentado e a hélice girando; ninguém entra num planador que outro está pilotando.

## 3.29.0 — espectador melhor, clima e horário
- **Espectador** (botão ASSISTIR na tela de fim de partida): segue primeiro quem te eliminou, depois os
  aliados e depois os mais próximos. Câmera atrás do jogador assistido, acompanhando para onde ele olha
  (chega mais perto quando tem parede no caminho). Painel com etiqueta (SEU ASSASSINO / ALIADO), nome,
  vida e arma; botões ◀ ▶ para trocar e Resumo para voltar. Os botões de jogo somem enquanto assiste.
- **Clima e horário** sorteados a cada partida clássica: Dia, Entardecer (céu laranja, sol baixo), Noite
  (céu escuro com estrelas, lua, lanterna fraca em volta do jogador), Chuva (céu fechado, gotas e som de chuva)
  e Neblina (visão curta). No online todos da partida têm o mesmo clima. Duelo e Mata-mata ficam de dia.

## 3.28.0 — missões diárias e patente
- **Patente** (botão Ranking do lobby): Bronze, Prata, Ouro, Platina, Diamante e Mestre (a cada 1.200 pontos).
  Cada partida clássica dá pontos pela colocação e pelos abates, mas cobra mais pontos nas patentes altas —
  ir mal faz perder pontos e dá para cair de patente. O emblema da patente aparece no perfil do lobby e a
  variação de pontos aparece na tela de fim de partida.
- **Missões diárias** (botão Missões do lobby): 3 missões por dia, trocam à meia-noite. Mais difíceis que antes
  e com a meta multiplicada pela patente (Bronze ×1 até Mestre ×3); recompensa de XP e moedas também cresce.
  Exemplos: eliminar inimigos, causar dano, ficar no top 10/top 5, reanimar aliados, abrir caixas de
  suprimentos, tiros na cabeça, percorrer km, sobreviver 12 min, abates/dano numa única partida e (a partir
  do Ouro) vencer uma partida. Pontinho vermelho no botão quando há missão para resgatar.

## 3.27.0 — Passe Deadzone (níveis e recompensas) e skins de arma
- **Passe Deadzone** (toque no painel "Passe de Batalha" do lobby): 30 níveis, cada um com uma recompensa
  para resgatar — moedas, roupas, paraquedas e skins de arma. O nível vem do XP das partidas.
  Botão "Resgatar tudo"; pontinho vermelho no painel quando há recompensa esperando. Sem dinheiro de verdade.
- **Skins de arma** (aba no passe): Floresta, Deserto, Urbano, Ártico, Tigre, Carbono, Neon, Noturno e Ouro.
  A skin equipada aparece nas suas armas — na mão, nas costas e na mira (lunetas e silenciador ficam pretos).
- Roupas e paraquedas liberados pelo passe ficam disponíveis para equipar no inventário.

## 3.26.0 — tela de fim de partida nova
- **Tela de fim de partida** refeita (sem a imagem pronta antiga):
  - colocação grande (#12/100, dourada na vitória), ELIMINADO ou VITÓRIA!;
  - quem te eliminou e com qual arma (ou "Morreu na zona");
  - 6 cartões: abates, dano causado, tempo vivo, distância percorrida, reanimações e precisão dos tiros;
  - situação da equipe (vivo / derrubado / eliminado);
  - barra de nível que enche com o XP ganho (mostra quando sobe de nível) e as moedas ganhas;
  - botões ASSISTIR (segue quem ainda está vivo; "Resumo" volta para a tela) e VOLTAR AO LOBBY.
- Durante a partida o jogo passa a contar distância, tiros, acertos e reanimações.

## 3.25.0 — mapas separados para Duelo e Mata-mata, planador novo
- **Mapas separados**: o Duelo (Pátio de Containers) e o Mata-mata em Equipe (Armazéns do Porto) saíram da ilha
  principal. Cada um agora é um mapa próprio, numa ilha sozinha, muito longe (não aparece no mapa principal,
  não dá para ver nem chegar nelas na partida clássica). Cada arena tem seu terreno, mar, minimapa e mapa grande.
- **Planador novo, estilo PUBG**: ultraleve de asa-delta — carrinho de 3 rodas com 2 bancos, motor e hélice
  atrás e asa-delta de 10 m em cima; o piloto aparece sentado segurando a barra. Vela recolorida no nosso estilo
  (areia, oliva e laranja). Modelo do projeto Deltaplan (MIT).
- Tirado o texto de instrução do mapa grande.

## 3.24.0 — marcação para o time e comunicação rápida
- **Botão de marcar** (pino, ao lado da mochila): marca o ponto para onde a mira aponta.
  Se a mira estiver em cima de um inimigo, vira marcação vermelha de inimigo.
  - A marcação aparece no mundo (ícone + distância em metros + nome de quem marcou), no minimapa e no mapa grande.
  - Some sozinha (inimigo 10 s, as outras 25 s, ou quando você chega no ponto).
- **Botão de rádio** (balão): menu com Inimigo, Ir para cá, Item aqui e falas rápidas
  (Preciso de munição, Preciso de kit, Me ajuda!, Vamos!, Cuidado!).
  As falas aparecem só como um balãozinho ao lado do nome na lista da equipe, nada no meio da tela.
- **Bots companheiros** vão até a sua marcação "Ir para cá".
- **Online**: os parceiros da equipe veem as marcações e as falas (partida clássica e Mata-mata em Equipe).

## 3.23.0 — caixa de suprimentos e tela sem mensagens
- **Caixa de suprimentos** (partida clássica): um avião de carga cruza o céu e solta uma caixa de
  paraquedas listrado dentro da zona segura (a primeira 2 min após o salto, depois a cada 2 min e meio, até 4).
  - Cai devagar, solta uma coluna de fumaça vermelha e aparece no minimapa e no mapa (marcador vermelho).
  - Dentro: uma arma rara (M82, SCAR-H, AA-12 ou M110) com 2 caixas de munição, capacete, colete,
    2 kits médicos, luneta, silenciador ou granada, e escudo de campo ou bandagem.
  - Botão **Abrir** perto dela; a tampa abre e os itens ficam no chão em volta. A caixa serve de cobertura.
  - Bots inimigos por perto correm para a caixa.
  - Online: todos veem o mesmo avião e a mesma caixa; só quem abre fica com os itens.
- **Sem mensagens na tela**: o jogo não mostra mais nenhum texto no meio da tela (dicas, avisos, "pegue",
  "caixa aberta" etc.). O painel de derrubado/reanimação mostra só as barras e o nome de quem está reanimando.

## 3.22.0 — derrubado e reanimação no time
- **Derrubado**: na partida clássica com equipe, quem cai com algum aliado ainda de pé não morre na hora.
  Fica derrubado (deitado rastejando, sem arma, sem kit), com uma barra vermelha de sangramento (~45 s).
  Inimigos podem finalizar. Se ninguém da equipe estiver de pé, todos os derrubados são eliminados.
- **Reanimar**: perto de um aliado derrubado aparece o botão verde **Reanimar** (6 s parado ao lado,
  com barra de progresso). Ele volta com 25 de vida. Quem está derrubado vê "Fulano está te reanimando…".
- **Bots companheiros** também caem derrubados (de joelhos) e vão até você ou até outro aliado
  derrubado para reanimar.
- **Online**: todos da partida veem quem está derrubado, e o parceiro reanima pela rede.
  Também dá para reanimar os bots companheiros do parceiro.
- A lista da equipe (à esquerda) marca quem está "derrubado".
- Duelo e Mata-mata em Equipe continuam sem derrubado (rodadas rápidas).

## 3.21.1 — escudo no online
- **Escudo de campo no online**: quando alguém monta um escudo, todos os jogadores da partida veem
  ele abrindo (com som, mais baixo de longe) e ele bloqueia passagem e tiros para todos.
  Qualquer jogador pode recolher um escudo: ele fecha para todo mundo e vai para a mochila de quem recolheu.
  Funciona na partida clássica, no Mata-mata em Equipe e no Duelo.
- Colisão do escudo mais grossa: os tiros não "atravessam" mais a placa em alguns ângulos.

## 3.21.0 — escudo de campo
- **Escudo de campo** (novo item da mochila, 5 de peso): não é usado na mão; é montado no chão.
  - Toque em **Montar** na mochila ou no botão redondo **Escudo** (aparece quando há um na mochila).
  - Abre por etapas: primeiro sobe a placa do meio (com visor de vidro), depois abrem as duas
    escamas de aço de cada lado, uma de cada vez, cada uma da largura do escudo, com som de metal.
  - Montado, bloqueia a passagem e os tiros (dos dois lados), na altura do peito.
  - Perto dele aparece o botão **Recolher**: as escamas fecham e o escudo volta para a mochila,
    pronto para montar de novo.
- Escudos espalhados pelo mapa (mais nos locais de loot bom) e à venda na loja (Equipamento, 14 moedas).

## 3.20.1 — acessórios e itens realistas, mais calibres, sem gel
- **Lunetas 2x e 8x e silenciador**: modelos 3D baixados (Quaternius, CC0), encaixados certinho em cada
  arma (anéis no trilho, ocular virada para o olho; rosca do silenciador na ponta do cano). Os mesmos
  modelos aparecem no chão, na mochila e na loja.
- **Mira holográfica** nova (corpo com vidro, ponto vermelho, regulagem e trava de trilho).
- **Munição**: caixa aberta com os cartuchos em pé, um tipo e tamanho para cada calibre. Calibres:
  5.56 (M4A1, Galil ACE), **5.45** (AK-12), 7.62 (SCAR-H, M110, SVD), 9 mm (pistolas e submetralhadoras),
  **.45 ACP** (Micro UZI e P320), **calibre 12** só para as escopetas (cartuchos vermelhos) e .50 (M82, KSVK).
- **Granadas** de fragmentação e de fumaça com modelos novos (Kenney, CC0) e cores militares.
- **Kit médico** (bolsa vermelha com cruz, zíper e alça) e **bandagem** (rolo de gaze) novos.
- **Gel** removido do jogo.

## 3.20.0 — Loja de Suprimentos
- **Loja de Suprimentos** no estilo battle royale: categorias Armas, Equipamento, Acessórios e Consumíveis,
  cada item com a foto 3D do modelo e o preço, detalhe do item, carrinho e botão Comprar.
- **Clássico**: 7 lojinhas (quiosque com toldo listrado, balcão, prateleiras e placa LOJA) perto das
  entradas das cidades e locais, marcadas com um **carrinho** no minimapa e no mapa grande. Chegue perto e
  toque em **Loja**. Paga com **moedas** da partida: começa com 25, +10 por abate, +2 por minuto vivo.
- **Mata-mata em Equipe**: a fase de compras usa a mesma loja (com o dinheiro da rodada).
- **Duelo**: a escolha da arma da rodada usa a mesma tela (grátis).
- **Mapa**: veículos e o helicóptero não aparecem mais no minimapa nem no mapa grande.

## 3.19.1 — armas diferentes entre si
- Cada arma tem dano, cadência, alcance e tempo de recarga próprios (ex.: Micro UZI atira muito rápido e
  fraco; SCAR-H forte e mais lenta; AA-12 escopeta automática; M82 derruba com um tiro).
- Recarga: a mão esquerda vai até a boca do carregador de cada modelo, com o carregador novo na mão.

## 3.19.0 — tela do jogo, vegetação, mapas novos dos modos e asfalto
- **Tela do jogo** no estilo battle royale: bússola com graus, Vivos/Abates em quadrinhos, relógio da zona
  (fora da zona mostra a distância em vermelho), armas com foto 3D nos espaços, ícones de capacete e colete,
  painel de veículo (velocidade, combustível, estado). Sem instruções longas e sem emoji nas mensagens.
- **Vegetação**: bosques de árvores e pinheiros, arbustos e pedras nos campos (otimizado: some de longe).
- **Mapas novos dos modos**: **Duelo** no **Pátio de Containers** e **Mata-mata em Equipe** nos
  **Armazéns do Porto** (cada um numa ilhazinha própria, com muro em volta).
- **Telas de carregamento e abertura** com imagens do próprio jogo, logo, dica e barra fina; menu de mapa e
  modo com fotos.
- **Asfalto**: estradas chegam até a primeira rua das cidades (sem pedaço de grama no meio); estrada do
  porto sobe em diagonal até Cerro Azul; sem toco de estrada na praia; bem menos faixas de pedestre.
- **Nomes**: locais com nomes realistas (Base Militar, Escola, Porto, Galpões, Posto de Gasolina, Fazenda,
  Pedreira, Praia, Usina, Nova Esperança, Cerro Azul, Monte Alto, Vila Rubra, Zênite).

## 3.18.2 — luneta 2x e amigos
- **Luneta 2x**: a cruz da mira era desenhada na tela inteira e as pontinhas passavam da lente. Agora a
  retícula fica desenhada dentro da própria lente.
- **Amigos** (estilo battle royale): abas **Amigos** (lista com 🟢 Online / ⚪ Offline e convite para a
  equipe), **Adicionar** (busca por ID ou nome) e **Pedidos** (com contador). Depois de aceitar, o amigo
  aparece na lista na hora (antes continuava "Você ainda não adicionou amigos"). Na busca, quem já é amigo
  aparece como "✓ Amigo" e pedido já enviado como "Enviado". O cartão de convite fica 20 s na tela.

## 3.18.1 — multiplayer corrigido, convites na tela e correções
- **Multiplayer**: no chão cada jogador (e cada bot) era desenhado na altura 0 no aparelho do outro, ou
  seja, dentro da terra — por isso um não via o outro e quem foi convidado só ouvia os tiros dos bots.
  Agora todos aparecem em cima do chão, os tiros acertam onde o personagem está, e o **paraquedas do
  parceiro aparece** durante a descida (testado com 2 jogadores e 97 bots visíveis para o convidado).
- **Convites**: chegou convite de equipe ou pedido de amizade, aparece um cartão na tela com
  **Aceitar** e **Recusar** (continua também na cartinha). Acabou a caixa "A página em ... diz:" —
  as mensagens agora aparecem no estilo do jogo.
- **Planador**: ao sair, as armas e os botões voltam certinho (antes os espaços das armas sumiam).
- **Luneta 2x**: a imagem ampliada ficava de lado; agora fica certa.
- **Editor de botões**: Granada, Gel e Fumaça saíram (ficam só no menu rápido).

## 3.18.0 — planador, mochila e menus estilo battle royale, equipe junta
- **Planador (motoplanador)**: modelo baixado "UNDERPOLY: Free Sailplane Glider" (CC-BY 4.0), diferente do
  planador do PUBG, com motor e hélice nas costas da cabine. 3 no mapa, parados em retas de estrada.
  Botões **Acelerar** e **Frear**; analógico para cima sobe, para baixo desce, para os lados vira.
  Decola com ~50 km/h; sem velocidade perde sustentação; nivela sozinho perto do chão para pousar fácil.
  Sair no ar = salto de paraquedas. Painel com velocidade, altura, motor, combustível e estado.
- **Mochila estilo battle royale**: três colunas — Chão | Mochila | Equipamento — com a foto 3D de cada item,
  armas com acessórios, capacete, colete e mochila; **descartar com quantidade**.
- **Munição por calibre**: 5.56, 7.62, 9 mm, calibre 12 e .50; cada arma usa a sua e a munição que nasce
  ao lado de uma arma é do calibre dela.
- **Menus rápidos** ao lado das armas: **cura** (bandagem, kit) à esquerda e **arremessáveis** (granada,
  fumaça, gelo, faca) à direita, com lista vertical e ícones desenhados (sem emoji).
- **Equipe**: lista no lado esquerdo com o nome e a vida de cada um; nome do parceiro em cima da cabeça;
  no avião, botão **Seguir** (pula junto com o parceiro, cai do lado dele e abre o paraquedas junto).
- **Estradas**: o asfalto volta a ligar a ponte às estradas nas duas pontas (não fica mais pedaço solto).

## 3.17.2 — ilha Zênite pelo céu, dupla na mesma partida e nome do parceiro
- **Parede invisível no céu**: em queda livre/paraquedas não dava para atravessar o mar até a Ilha
  Zênite. Agora alto no céu passa por cima do mar; só bem perto da água é que não deixa cair no mar.
- **Dupla na mesma partida**: quem foi convidado e estava com Arena/Confronto selecionado ia para outro
  modo. Agora todos entram no Clássico, na mesma partida do líder (testado com 2 aparelhos).
- **Nome do parceiro** aparece em azul em cima da cabeça dele durante a partida.
- **App sempre com a versão nova**: o aplicativo não usa mais arquivos antigos guardados em cache.

## 3.17.1 — correção da câmera travada e dos bots presos no céu
- **Câmera travada / personagem longe / bots parados de paraquedas no céu**: um erro na navegação dos
  bots (porta inexistente em muros e guaritas) travava o quadro inteiro. Corrigido, e agora um bot com
  problema nunca mais trava a câmera nem os outros bots.
- **Mira holográfica nova**: vidro limpo (dá para ver através), armação fina e ponto vermelho no centro;
  antes havia uma placa escura tampando a mira.
- **Configurações** no estilo battle royale (abas Básico · Gráficos · Controles, opções lado a lado);
  sempre 100 jogadores na partida; distância de visão automática (diminui sozinha se o FPS cair).
- **Modos renomeados**: Arena e Confronto.
- **Tela de abertura** do Deadzone com barra de carregamento; tela de carregamento ao entrar em todos os modos.
- **Granada de fumaça**: a nuvem agora aparece no chão certo (antes nascia embaixo do terreno), bem maior,
  macia e dura mais; linha da trajetória com pontos e círculo onde vai cair.
- **Animação de bandagem** (mãos juntas enrolando no braço) e **kit médico** (agachado aplicando).

## 3.17.0 — armas reais, sons reais de tiro, zona mais lenta e mapa corrigido
- **Armas reais 3D**: 20 modelos baixados (licença livre) no lugar das armas feitas no código:
  8 fuzis/submetralhadoras (M4A1, AK-12, SCAR-H, Galil ACE, MPX, PP-19, Micro UZI, MP9),
  4 escopetas (M870, Serrada, Saiga-12, AA-12), 4 pistolas (Makarov, P320, CZ 75, M9) e
  4 snipers (M110, SVD, M82, KSVK). Tamanho real na mão, no chão e nas costas; cada uma tem
  empunhadura, mão de apoio e mira medidas no próprio modelo. Bots também usam modelos variados.
- **Arma nas costas** encostada no corpo, deitada de lado e na diagonal (não flutua mais).
- **Sacar a arma 2x mais rápido** (0,3 s).
- **Sons reais de tiro** (gravações de armas de verdade, licença CC0): um som por arma, mais
  abafado de longe, com direção; silenciador abafa o tiro.
- **Zona mais lenta**: primeiro fechamento só depois de ~4,5 min e círculo maior (não fecha mais a
  cidade toda); partida de ~16 min de zona; contador em minutos e segundos.
- **Mapa**: carro não explode mais na ponte (parede invisível removida); estradas sem rampas
  absurdas (máx. 8% de subida) e sem asfalto enterrado na base; escada da torre de vigia nova
  (reta, de aço, toda visível); menos carros (12).
- **Online**: amigo aparece no lobby mesmo com relógio do celular diferente; convidado carrega
  junto e cai na mesma partida do líder.

## 3.16.0 — desempenho, configurações gráficas, bots e jogar com amigos
- **Configurações → Gráficos**: Qualidade (**Baixa / Média / Alta / Ultra**), **Distância de
  renderização** (Curta 190 m / Média 300 m / Longa 450 m / Máxima 650 m), Sombras ligadas/desligadas,
  **Limite de FPS** (30 ou 60), **Mostrar FPS** na tela e **Bots na partida** (15 / 30 / 50).
  No celular começa em Média, distância Média e 30 FPS (não esquenta e não trava).
- **Otimização**: prédios, ruas e muros ficam "congelados" (o celular não recalcula a posição deles a
  cada quadro); o que passa da distância de renderização some; interior dos prédios, vidros, buggies,
  loot e bots caindo longe também somem de longe; cada arma no chão virou 1 peça só (antes até 8).
  No centro da Ilha Zênite: de ~900 para ~250 desenhos por quadro.
- **Loot de volta**: um ponto por andar nos prédios, barracões, hangares, garagens, praia e usina
  (~340 pontos). **Ilha Zênite e o arranha-céu têm loot forte** (rifles, snipers, colete, capacete,
  mochila grande, mira 8x).
- **Bots ligados**: completam a partida quando não há jogadores reais suficientes; caem sempre em
  terra perto do loot. No squad, com **Autopareamento** marcado, bots completam a equipe.
- **Amigos e convites** (testado com 2 aparelhos ao mesmo tempo): pedido de amizade chega e pode ser
  aceito (antes o aceitar não funcionava: o ID de quem mandou era apagado); convite para equipe,
  amigo aparece no lobby ao lado (antes ficava fora da tela); quem foi convidado aperta **PRONTO**,
  o líder aperta **Iniciar** e os dois entram juntos na mesma partida, com os bots da equipe
  aparecendo como aliados para os dois.
- Corrigido: partida podia começar com 100 bots em vez do número escolhido; prédios do mapa
  apareciam atrás do lobby.

## 3.15.1 — corda do arranha-céu e estradas sem terra por cima
- **Corda**: o personagem fica **de frente para a corda**, com as duas mãos nela na frente do
  corpo (antes ficava de costas, com as mãos para trás).
- **Poço aberto até o topo**: sem teto no saguão nem laje no caminho — a corda vai inteira do
  térreo até a casinha do topo e **a câmera acompanha a subida** por dentro do poço (paredes de
  concreto com luzes a cada andar). Em cima, uma grade de metal cobre o poço (dá para pisar).
- Chão do poço na cor do saguão (sem o piso amarelo).
- **Estradas**: medição em 29 mil pontos das pistas — antes 10,7% tinham terra acima do asfalto
  (até 1,75 m); agora **0%**. Personagem e buggy pisam na superfície do asfalto.

## 3.15.0 — Ilha Zênite, arranha-céu com cordas e nova capa
- **Nova capa do Deadzone** como ícone do aplicativo (e do site).
- **Nomes novos, inventados**, em todo o mapa: Zonária (cidade principal), Vila Rubra, Cerraluz,
  Altamorra, Forte Cinzento, Colégio Nébula, Cais Névoa, Galpões Vértice, Posto Z-1, Fazenda
  Corvina, Pedreira Cinza, Praia Ermo, Usina Volta e **Zênite** (ilha nova).
- **Sem placas** com o nome dos lugares: o nome aparece só no mapa.
- **Ilha Zênite** (oeste, ao lado da montanha da pedreira), com metade do lado da ilha principal,
  ligada por uma **ponte** de 135 m (tabuleiro com asfalto, muretas, postes e pilares no mar —
  dá para atravessar a pé ou de buggy). Cidade com 8 quarteirões em volta da praça central.
- **Torre Zênite (arranha-céu de 78 m)** no centro da ilha: só o **saguão** é aberto (fachada de
  vidro que quebra, entradas a leste e oeste, colunas, balcão). Dois poços de elevador com uma
  **corda** cada: perto dela o botão vira **Subir**/**Descer** e o personagem é puxado segurando a
  corda (≈7 s). No topo: **heliponto com o único helicóptero do mapa** e **2 casinhas** onde as
  cordas chegam, mureta com faixa vermelha e antena.
- Helicópteros: só o do arranha-céu. Na base militar ficou um **helicóptero explodido**
  (queimado, tombado, com destroços) e o estádio ficou sem helicóptero.
- Mapa maior (ilha principal + Ilha Zênite): zona, rota do avião e mapa grande cobrem as duas
  ilhas; a zona final cai sempre em terra, perto de uma cidade ou local.
- Buggies passam a reconhecer pisos (ponte e calçadas).

## 3.14.0 — pente fino: estradas, interiores, torre, posto e mais lugares
- **Ilha de volta ao formato quadrado** (o formato redondo foi desfeito).
- **Estradas sem terra atravessando o asfalto**: pista com seção plana, terreno totalmente plano a
  10 m do eixo, altura presa no chão das cidades/locais e nos cruzamentos (sem degraus nas
  junções); o terreno das cidades e locais não é mais coberto pela estrada.
- **Interiores revisados**: a divisória entre os cômodos ficava em cima de porta/janela — agora fica
  sempre ao lado da porta do corredor e longe da porta da frente; prédio estreito tem 1 cômodo só.
  **Verificação automática: 567 portas e 1246 janelas sem nada na frente.**
- **Prédios afastados dos muros**: 2 lotes por fileira (ou 1 lote inteiro), quintal dos lados e
  atrás; nenhum prédio a menos de 1,2 m de muro.
- **Torre de vigia: escada de metal em zigue-zague** (2 lances com degraus vazados, patamar no meio,
  corrimão e guarda-corpo), entrando pela lateral da cabine.
- **Posto Rota 1 refeito**: cobertura grossa com faixa vermelha e luzes, ilhas com meio-fio e
  faixas amarelas, bombas com visor e mangueira, totem com preço, pátio ligado à estrada.
- **Placas** legíveis dos dois lados (antes apareciam espelhadas por trás).
- **Lugares novos**: **Alto da Serra** (vila no pé do morro), **Pedreira** (montes de pedra,
  britador com esteira, barracões, escritório), **Praia Dourada** (quiosques de palha, guarda-sóis,
  cadeiras, posto de salva-vidas) e **Usina Leste** (torres de resfriamento, chaminé,
  transformadores, torre de transmissão, sala de controle) — todos ligados por estrada.

## 3.13.1 — ilha com forma natural e rede do gol
- **A ilha não é mais quadrada**: litoral arredondado e irregular, com **península a nordeste**,
  pontas e **baías** (o Cais do Sul fica dentro de uma baía, com os píeres entrando no mar).
  Área do mapa um pouco maior (580 x 580 m) para caber tudo em terra.
- **Rede dos gols** do estádio: era um bloco preto; agora é uma **malha branca vazada** (fundo,
  teto e laterais) com travessões de apoio.

## 3.13.0 — estradas, base maior, posto e fazenda
- **Estradas de asfalto** ligando tudo: Porto Velho ⇄ escola ⇄ base ⇄ galpões ⇄ Vila Serena ⇄
  porto ⇄ Monte Verde ⇄ Porto Velho, e ramal para a fazenda. Curvas suaves, bordas brancas e
  tracejado amarelo; o terreno fica plano embaixo da pista.
- **Torre de vigia nova** (aço): pilares com contraventamento em X, cabine fechada até a cintura
  com janelas, telhado com beiral e holofote, **escada maciça de concreto com corrimão** dos dois lados.
- **Base Sentinela maior**: 2 hangares, 2 barracões, 3 alojamentos + comando (com interior),
  **casamatas (bunkers)** com seteira, **antena de rádio** de 22 m, pátio de viaturas com buggies,
  tanques de combustível, mais contêineres e sacos de areia.
- **Posto Rota 1**: cobertura das bombas com faixa vermelha, 2 ilhas de bombas, loja de
  conveniência com interior e placa alta.
- **Fazenda Boa Vista**: celeiro vermelho, 2 silos, casa da fazenda com varanda, cerca de madeira
  baixa (dá para pular), porteira, terreiro e fardos de feno.
- Mais buggies espalhados (base, posto, fazenda e beira das estradas).

## 3.12.0 — mapa novo com várias cidades e locais especiais
- **3 cidades** bem afastadas: **Porto Velho** (norte, com o estádio), **Vila Serena** (sudoeste)
  e **Monte Verde** (sudeste) — todas com ruas, calçadas, muros e prédios com interior.
- **Base Sentinela** (base militar): alambrado com arame farpado, portão com **2 guaritas** e
  cancela, **4 torres de vigia** (dá para subir a escada), **hangar** em arco, barracão,
  alojamentos e prédio de comando com interior, contêineres empilhados, sacos de areia e o
  **heliponto com helicóptero**.
- **Escola Estadual**: prédio de 2 andares com varandas + anexo, muro com portão e placa, pátio,
  mastro com bandeira e **quadra poliesportiva** com alambrado e traves.
- **Cais do Sul** (porto): cais de concreto com cabeços, **2 píeres de madeira** sobre o mar,
  **guindaste de pórtico** amarelo, armazém, pilhas de contêineres coloridos e capitania.
- **Galpões do Oeste**: 3 **barracões de chapa** (portão grande aberto, porta nos fundos,
  caixotes dentro), tanques de combustível, contêineres e alambrado.
- **Nomes de todos os lugares no mapa grande** (como no mapa antigo).
- Estádio: **sem o "H"** no gramado — só o helicóptero no meio do campo.
- Todas as mecânicas valem nos lugares novos: pular janela/mureta/sacos de areia com animação,
  portas, vidros que quebram, escadas e paraquedas ao cair de lugar alto.

## 3.11.0 — cidade maior e mais cheia + estádio de futebol
- **Cidade mais cheia**: mais uma fileira de quarteirões e **lotes estreitos lado a lado**
  (prédios com uma passagem de ~1,2 m entre eles, muros contínuos na frente) — **45 construções**,
  todas com porta e interior, incluindo **11 casas com garagem** (buggy dentro) e prédios largos.
- **Estádio de futebol** no lugar do heliponto (ocupa dois quarteirões): arquibancadas coloridas
  em 4 lados (dá para subir os degraus), entradas com túnel, mureta na frente da arquibancada,
  gramado listrado com linhas, área, círculo central e **gols com rede**, torres de iluminação e
  letreiro. **O helicóptero fica no meio do campo.**
- Garagem: porta de enrolar refeita (rolo liso e chapa ondulada, sem os "dentes").

## 3.10.3 — casas com garagem e janelas sem "pisca-pisca"
- **Casas com garagem aberta** (estilo battle royale) no lugar das praças de muros soltos: sobrado de
  2 andares + garagem de 3 paredes com laje, porta de enrolar levantada e **um buggy dentro**,
  entrada de carro e caminho até a porta.
- **Móveis removidos** de todas as casas.
- **Janelas e portas piscando** (moldura/batente no mesmo plano da parede, brigando na tela):
  molduras, batentes, barra de tijolo e cornijas agora ficam um pouco para fora da parede.
- A barra de tijolo da base fica só do lado de fora.

## 3.10.2 — todas as construções com porta e interior
- **Todas as construções da cidade dá para entrar** (26 prédios): as construções baixadas da internet
  que eram só "casca" (sem porta, e o personagem ficava preso em volta delas) foram removidas.
- **Estilos novos, feitos pelo jogo**: reboco colorido, **tijolo aparente**, **concreto**
  e **loja** (vitrine grande no térreo, toldo colorido e letreiro), com cornijas entre os andares.
  Por dentro as paredes são de reboco claro.
- **Animação de pular muro/janela refeita**: o personagem **apoia as mãos em cima** do obstáculo,
  inclina o corpo, passa de lado com as pernas encolhidas e desce do outro lado.
- **Portas dos andares de cima**: o botão de porta pegava a porta de outro andar (bem em cima ou
  embaixo); agora só usa as portas do andar onde o personagem está.
- **Terraço**: a proteção do buraco da escada era uma parede invisível de um lado e uma chapa
  escura do outro; agora é **grade de metal** dos dois lados.
- **Buggies** que nasciam dentro das casas ou na frente das portas foram tirados; ficam 3
  estacionados nas ruas.

## 3.10.1 — pular obstáculos com animação e ajustes da cidade
- **Pular janela e mureta com animação**: perto de um obstáculo baixo (janela, mureta, parapeito,
  sofá), o botão de pulo faz o personagem **apoiar as mãos, encolher as pernas e passar por cima**;
  na janela o vidro **quebra com barulho**. O pulo normal ficou mais baixo (~0,6 m) e não passa
  mais por cima de muro nem de janela.
- Muretas um pouco mais altas (1,1 m).
- Asfalto: as faixas (borda branca e tracejado amarelo) **param antes das esquinas**; faixas de
  pedestre nos cruzamentos; tiradas as pontas de rua que saíam da cidade para a grama.
- Carros destruídos removidos.
- Portas: folha ocupa o vão inteiro (sem fresta), **porta de madeira com almofadas** e maçaneta.
- Janelas sem a grade do meio; as **paredes internas não caem mais em cima das janelas**.
- **Grade de metal com corrimão inclinado** em todas as escadas.

## 3.10.0 — cidade "Porto Velho"
- **Cidade nova** no norte da ilha (~210 x 130 m): ruas de **asfalto** com faixa tracejada e
  cruzamentos, **calçadas** com meio-fio, **postes de luz**, 7 quarteirões e um quarteirão com o
  **heliponto**.
- **Lotes variados**: prédios com interior de 1 a 4 andares (terraço, telhado de telha ou
  varandas, cores diferentes), construções de modelo pronto (prédio de tijolo, torre, loja de
  conveniência, sobrado, escritório, casa, delegacia) e praças de concreto.
- **Muretas** de tijolo/concreto (0,9 m) em volta dos lotes e nas praças: **dá para pular por cima**
  e usar de cobertura. **Carros destruídos** nas ruas como cobertura.
- **Móveis** dentro dos prédios (sofá, mesa, cama, escrivaninha, cadeira).
- Prédios: a porta da frente ficava "subida" com parede embaixo (uma janela caía em cima dela) —
  corrigido; batentes em todas as portas (sem fresta em cima); **portas internas** com folha.
- **Pular pela janela**: o personagem passa pelo vão e **o vidro quebra**.
- **Paraquedas ao pular de lugar alto** (terraço/prédio): o botão de pulo vira "Abrir" durante a queda.

## 3.9.1 — mais construções e câmera dentro dos prédios
- Vila com **6 construções com interior**: 2 prédios (3 e 4 andares), sobrados com
  **telhado de telha** e casas/prédio com **varandas** (dá para sair nelas pelo andar).
- **Câmera dentro das construções**: não atravessa mais o teto (não dá para ver o andar de
  cima), não entra nos degraus da escada e não sai pelas paredes; na escada ela se aproxima
  do personagem.

## 3.9.0 — prédios com interior (dá para entrar em todos os andares)
- As casas antigas (só tinham o lado de fora) saíram. No lugar, **3 construções com interior
  completo**, feitas por código: um **prédio de 3 andares + terraço** e **2 sobrados**.
- **Todos os andares acessíveis**: escada em "vai e volta" no fundo do prédio, patamares,
  guarda-corpo e buraco na laje; dá para subir até o **terraço** com mureta.
- Porta de entrada que abre, **portas internas**, cômodos separados, janelas de vidro que
  **quebram com tiro**, rodapé e luz em cada andar.
- Paredes e lajes com colisão **por andar** (a parede de cima não bloqueia quem está embaixo);
  o personagem desce escadas sem "pular".
- APK mais leve: os modelos baixados das casas antigas foram removidos.

## 3.8.1 — construções estilo battle royale
- A casa de madeira saiu. No lugar, uma **vilinha** no campo ao norte da ilha:
  2 **casas de tijolo** ("Countryside brick house", CC-BY 4.0) e um **prédio abandonado de
  concreto com pichação** ("Old Building | Lowpoly", CC-BY 4.0).
- Modelos escalados para o tamanho real e alinhados automaticamente; paredes sólidas em toda a
  altura (bloqueiam passagem e tiros).

## 3.8.0 — primeira construção
- **Casa de madeira** ("Old house", modelo pronto CC-BY 4.0) no campo ao norte da ilha
  (texturas reduzidas: 105 MB → 1,6 MB). Terreno nivelado embaixo dela.
- **Porta de verdade**: a folha da porta é recortada do modelo e gira na dobradiça
  (abre/fecha com o botão de porta).
- **Paredes sólidas**: a colisão é gerada "escaneando" o modelo na altura das pernas; janelas e
  porta aberta deixam passar. Vale para as próximas construções.
- **Piso de madeira** por dentro; grama não nasce dentro; câmera não atravessa as paredes.

## 3.7.7
- **Personagem não sai mais do carro quando ele cai de lado**: o ajuste da altura do quadril era
  feito "para baixo no mundo"; com o carro de lado isso empurrava o personagem pela lateral.
  Agora é feito no espaço do carro, e ele fica no banco em qualquer inclinação.
- **Sem dano ao cair nas rodas**: raspar o para-choque ao pousar não conta mais como batida;
  só bater de lado ou de teto (inclinado mais de 45°) com força causa dano.

## 3.7.6
- **Personagem fixo no banco**: ao entrar no carro, zera agachar/deitar (antes, quem entrava
  agachado ou deitado continuava com o corpo inclinado/deitado atravessando o carro) e corta na
  hora a mistura com as animações de andar/parado (que levantavam quadril e pernas para fora).
- **Qualidade melhor**: mais resolução (Baixa 0,9 · Média 1,3 · Alta 1,6), suavização de bordas
  de volta na Média; a resolução automática só reduz abaixo de ~30 fps e no máximo até 75%.

## 3.7.5
- **Personagem não "sai" mais do carro bugado**: se o jogador morre dentro do veículo (batida
  forte, carro explodindo), o corpo é colocado ao lado do carro antes da animação de morte;
  com o carro explodindo, o motorista é jogado para fora.
- **Menos travamento**:
  - qualidade padrão **Média no celular** (Alta continua no PC e para quem escolheu Alta);
  - suavização de bordas (MSAA) só na qualidade Alta;
  - **resolução automática**: se o jogo cair abaixo de ~40 fps, a resolução baixa aos poucos
    (até 60%) e volta a subir quando sobra desempenho;
  - grama ao redor recalculada com menos frequência e em raio menor na Média.
- Corrigida a imagem de fundo da tela de fim de partida (caminho errado no APK).

## 3.7.4
- **Tela de carregamento** desde o primeiro instante: não aparece mais o lobby antigo nem os
  botões antigos com texto enquanto o jogo carrega.
- **Desempenho (menos travamento)**:
  - interior dos carros montado em 3 peças em vez de ~14, e só desenhado de perto (40 m);
  - peças das rodas de mesmo material juntas;
  - carros só fazem sombra até 80 m (antes, todos os buggies do mapa faziam sombra);
  - peças pequenas dos buggies (faróis, molas, antena) somem a mais de 60 m.

## 3.7.3
- **Rodas da frente retas e girando certo**: no modelo do buggy as rodas dianteiras vinham
  esterçadas e inclinadas. Agora o eixo real de cada pneu é calculado pela forma dele e a roda
  é endireitada; ela gira em volta do próprio eixo, sem balançar.
- Só giram as peças redondas (pneu, aro, cubo); a manga/suspensão acompanha a direção sem girar.

## 3.7.2
- **Pneu gira e vira junto com a roda** (antes só o aro de dentro girava/virava; o pneu ficava
  preso na carroceria).
- **Corrigido o erro "Cannot read properties of undefined (reading 'n')"** ao entrar numa
  partida: o online sorteava uma entre 5 cidades, mas o mapa novo tem só um ponto de referência.

## 3.7.1
- **Rodas do buggy certas**: antes giravam pedaços do chassi. Agora o modelo é dividido em
  peças soltas e as rodas são achadas pela forma (pneus redondos encostando no chão); pneu, aro
  e cubo giram juntos no eixo de verdade, e as rodas da frente viram quando você esterça.
- **Analógico só esterça**: acelerar, frear e ré são só pelos pedais (no PC: W/S ou setas e espaço).
- Física com as medidas reais do buggy (bitola mais larga e entre-eixos certo).

## 3.7.0
- **Rodas girando**: as rodas do buggy (pneu, aro e cubo) foram separadas da carroceria e
  giram conforme a velocidade (distância / raio); no ar continuam girando e vão perdendo giro.
  As rodas da frente viram para o lado quando você esterça.
- **Só o buggy**: sedã, SUV e picape removidos do jogo (modelos apagados). Todos os carros do
  mapa e do lobby agora são buggies. O buggy aparece sempre com o modelo 3D real (sem a versão
  simplificada de longe).

## 3.6.0 — física de verdade nos carros
- **Física nova (corpo rígido)**: 4 rodas com suspensão (mola + amortecedor medindo a
  velocidade em relação ao chão) e 8 quinas da carroceria que batem no chão; gravidade,
  inércia e força da curva. Nada puxa o carro de volta: passou do ponto, ele tomba.
  - Não quica mais nos morrinhos (a 60 km/h não sai do chão).
  - Não "salta" mais ao entrar no carro (nasce apoiado no relevo).
  - Salta de verdade no topo dos morros, voa com o bico acompanhando a queda e aterrissa nas rodas.
  - Capota de lado/de teto; capotado e parado por 3 s, desvira sozinho.
  - Pousar nas rodas não dá dano; só a carroceria batendo forte.
- **Interior nos carros**: bancos com encosto e apoio de cabeça, banco de trás, painel, console,
  assoalho e volante. O lado de dentro da lataria agora aparece pelo vidro.
- **Personagem sentado no lugar certo** (banco medido em cada modelo) e **mãos presas no aro
  do volante**, que gira de verdade nas curvas.

## 3.5.0
- **Botões novos, só com ícone** (sem texto e sem cor): vidro escuro, borda clara e anel com
  quatro marcas (identidade Deadzone). Todos os botões do personagem trocados por ícones
  (atirar/socar/lançar, mirar, recarregar, pular, agachar, deitar, mochila, granada, gel,
  fumaça, porta, entrar/sair do carro, abastecer, saltar do avião, abrir paraquedas, subir/descer).
  Armas vazias na barra viram silhuetas de fuzil e pistola.
- **Pedais do carro**: acelerar, frear e ré. Andando para frente, a ré freia até quase parar e
  então começa a andar para trás. No PC, espaço = freio.
- **Câmera livre 360°** nos veículos: arrastar a tela gira a câmera em volta do carro/helicóptero;
  sem tocar por 2,5 s e andando, ela volta devagar para trás do veículo.
- **Física de capotar**: o carro é uma caixa que tomba de verdade (fica de lado ou de teto) e
  inclina nas curvas rápidas. Capotado e parado por 3 s, ele se desvira sozinho.
  Sem tração de lado/de teto.
- **Pousar em pé depois de um salto não dá mais dano** (só pancada forte de lado ou de teto).
- **Mar em volta da ilha sem o "quadrado"** visto do avião (fundo do mar segue o litoral).
- **Paraquedas inclina bem menos** ao mergulhar, e o personagem **puxa as cordas** do lado
  da curva (braço desce, tronco inclina).

## 3.4.1
- **Dá para ver a ilha de dentro do avião**: a neblina do chão (que voltava ao sair do lobby)
  escondia tudo lá de cima; agora no ar a neblina fica sempre longe. A parede da zona também
  quase some quando a câmera está no alto.
- **Hélices do avião certas**: giram retas, no eixo de cada motor (antes giravam em volta do
  centro da "caixa" da peça e ficavam tortas e fora do lugar).
- Fundo do mar escurece com a profundidade (sem o "quadrado" claro em volta da ilha visto do alto).

## 3.4.0
- **Carros saltam**: agora têm velocidade vertical e gravidade. Em alta velocidade no topo de
  um morro o carro decola, voa (direção quase sem efeito no ar), inclina o bico conforme a queda
  e aterrissa com tranco na suspensão (queda muito forte causa dano).
- **Sem viatura de polícia e sem táxi** (modelos removidos do jogo).
- **Vidros de volta em todos os veículos**, só que claros e transparentes (dá para ver o motorista).
- **Posição sentada refeita**: quadril no banco, costas um pouco para trás, pernas dobradas.
- **Mãos no volante com animação**: as mãos seguram o volante e giram junto com ele para os lados
  nas curvas; a cabeça acompanha a curva. No helicóptero, mãos no manche e no coletivo.
- Paraquedas: se o visual novo não funcionar no aparelho, o jogo volta sozinho para o modelo simples.

## 3.3.0 — personagem dentro dos veículos
- **O personagem aparece dentro do veículo**, sentado no banco do motorista, com as mãos
  no volante (que gira um pouco nas curvas). Banco ajustado em cada modelo: sedã, SUV, picape,
  táxi, viatura, buggy e helicóptero.
- **Carros sem vidro**, para ver quem está dentro (inclusive a picape, cujo vidro era pintado
  na textura).
- **Helicóptero com vidro da cabine claro e transparente**, para ver o piloto.

## 3.2.0 — paraquedas novo
- **Paraquedas retangular** (velame tipo asa, com linhas de verdade) no lugar da cúpula redonda.
  Modelo pronto: parapente da SwissAirfields (CC0), usando só o velame e as linhas.
- **Movimento realista e flexível**: abre amassado e infla com um tranco; o tecido ondula
  com o vento (mais no bordo de fuga); nas curvas o velame inclina e o lado de dentro abaixa
  (freio); a inclinação e a direção seguem o jogador com mola, com leve balanço.
- As cores seguem a skin de paraquedas escolhida na loja.
- A câmera se afasta um pouco com o paraquedas aberto para mostrar o velame inteiro.

## 3.1.2
- **Céu novo e mais realista**: degradê do horizonte ao azul do alto, brilho do sol e nuvens
  macias que andam devagar, com sombra embaixo e borda iluminada.
  Corrige as nuvens "em degraus" (o céu era cortado pelo limite de visão da câmera).
- **Heliponto**: o "H" não aparece mais através da montanha.
- **Bots desativados** (não removidos): `BOTS_ON` em `src/js/game/match.js`. Vale para os bots
  da partida e para os companheiros de equipe. Para religar, troque para `true`.

## 3.1.1
- **Zona nova**: parede azul transparente (dá para ver através), mais forte perto do chão,
  com faixas subindo devagar; some com a distância, sem os "pedaços cortados" de antes.
- **Minimapa mais perto**: mostra ~140 m em volta do jogador (antes ~300 m).
- **Mapa grande em tela cheia**, com a ilha ocupando toda a altura da tela, grade de 100 m
  e imagem do terreno em resolução maior.

## 3.1.0 — terreno
- **Relevo de verdade na ilha** (`src/js/world/terrain.js`): montanha rochosa a noroeste,
  morros, colinas suaves e um vale raso atravessando a ilha.
- **Litoral irregular** com baías e pontas, praia de areia, areia molhada e espuma na beira,
  água rasa na borda e mar fundo depois.
- **Solos misturados**: grama, manchas de terra, rocha nas encostas íngremes e areia na praia.
  A grama alta só nasce onde há grama.
- Heliportos em áreas planas; carros e helicópteros apoiados no relevo.
- Minimapa e mapa grande mostram o terreno de verdade (relevo sombreado, praia e mar).
- O jogador não entra no mar fundo (só na água rasa).

## 3.0.1
- Helicóptero: some o disco escuro em cima das hélices (efeito antigo de "hélice girando"
  que ficava como uma mancha com o modelo 3D novo).

## 3.0.0 — mapa em branco
- Parte da 2.1.2 (a 2.2.0 foi descartada).
- **Mapa original removido**: cidades, casas, estradas, relevo, árvores, lagos e a ilha flutuante.
- **Mapa novo, pequeno e vazio**: ilha plana de 500 x 500 m cercada de mar (`src/js/world/map.js`),
  base para construir tudo do zero.
- Nada de armas ou itens no chão (o código de armas continua no projeto).
- Carros e helicópteros mantidos (dois heliportos na ilha).
- **Avião de lançamento novo**: modelo 3D pronto de um C-130 (CC-BY 4.0), com hélices girando.
- Zona, rota do avião, minimapa e mapa grande ajustados ao tamanho novo.

## 2.1.2
- APK **release** (não é mais de depuração) assinado com os esquemas v1 + v2 + v3:
  corrige o erro "pacote inválido" em celulares Xiaomi.
- Chave de assinatura fixa, criada e guardada no cache do GitHub (fora do código).

## 2.1.1
- O GitHub Actions reaproveita a mesma chave de assinatura entre as compilações:
  as próximas versões do APK instalam por cima (evita o erro "pacote inválido").

## 2.1.0
- **Veículos com modelos 3D realistas** (não mais feitos por código): sedã, SUV, picape,
  táxi, viatura de polícia e buggy off-road, sorteados pelo mapa; helicóptero de ataque
  com rotor principal e de cauda girando. Modelos otimizados (4 MB no total) e trocados
  pelo modelo leve quando estão longe da câmera.
- O avião de lançamento continua o modelo próprio (não há modelo de avião de transporte
  com licença livre disponível).

## 2.0.0
- **Personagem humano realista** (rosto, barba, cabelo, pele) no lugar do soldado de armadura,
  com animações de captura de movimento traduzidas para o novo esqueleto.
- **15 skins** com estampas de tecido (camuflados woodland, deserto, urbano, digital, tigre,
  flecktarn, neve, liso, jeans...) na camisa, calça e sapatos. Aliados usam a sua skin;
  bots têm roupas, tons de pele e barba variados.
- **Equipamentos visíveis no corpo**: capacete, colete e mochila aparecem quando equipados.
- **Armas recriadas do zero**: fuzil estilo M4, rifle de precisão com bipé, espingarda de bomba,
  pistola; lunetas holográfica, 2x e 8x; silenciador.
- **Itens novos**: colete, capacete, mochilas, kit médico, bandagem, caixa de munição, granadas,
  galão, faca, acessórios.
- **Muito mais loot** (cerca de 4x): mais pontos por construção, arma sempre com munição perto.
- **Veículos novos**: carro com carroceria de verdade e rodas de liga, helicóptero com fuselagem
  arredondada, avião metálico com janelas.
- **Câmera estilo PUBG**: mais perto, sobre o ombro, sem atravessar paredes.
- **Rastejar corrigido** (sem "nadar" nem bater as pernas).
- **Estabilidade**: um erro nunca congela a tela; analógico não fica preso ao tocar no painel
  de loot; erros aparecem discretamente na tela.

## 1.1.0
- Antisserrilhado (bordas suaves) nas qualidades Média e Alta.
- Vento: grama, folhas e pinheiros balançam.
- Clarão do tiro iluminando os arredores (jogador e bots).
- Impacto das balas: poeira no chão, lascas e faíscas nas paredes, sangue nos inimigos.
- Bots viram suavemente e reagem quando levam tiro.
- O tronco do jogador acompanha a mira para cima e para baixo.
- Sombras cobrindo uma área maior na qualidade Alta.

## 1.0.0
- Projeto organizado: código dividido por sistemas (`src/js/*`), estilos (`src/css/*`),
  modelos e texturas em `assets/`, build sem dependências e app Android.
- Personagens 3D realistas com captura de movimento e IK nas mãos.
- Mapa com relevo (morros e montanhas), construções detalhadas e janelas quebráveis.
- Vegetação realista (pinheiros, árvores, arbustos, grama densa), água com ondas,
  reflexos do céu e sombras suaves.
- Ilha flutuante de rocha com árvore gigante, cachoeiras e lago.
- GitHub Actions: build web, APK, GitHub Pages e lançamentos com APK.
