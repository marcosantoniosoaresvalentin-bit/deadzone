## TEMPORADAS DO PASSE DE BATALHA (só dados). Para uma temporada nova basta acrescentar um bloco em SEASONS:
##  - name: nome da temporada; col: cor de destaque do fundo;
##  - zone: itens especiais do ZONE PASS (níveis 1 a 100, grátis), em ordem — o último é o do nível 100;
##  - dead: itens especiais do DEAD PASS (níveis 101 a 200, pago), em ordem — o último é o do nível 200.
## Os níveis com recompensa e os prêmios de recheio (dinheiro, caixas, cartões de XP) são montados
## por battle_pass.gd; os itens especiais entram espalhados entre eles. Nem todo nível tem prêmio (3 a 5 níveis
## entre um e outro). Quando a lista acaba, as temporadas recomeçam com o número seguinte (Temporada 4 usa a 1...).
## Item: {"t": tipo, "id": identificador, "name": nome, "rar": comum/raro/epico/lendario}
## "at": nível (opcional) — o item fica naquele nível exato e não entra na distribuição dos outros.
## "desloca": nível (com "at") — o item entra no nível "at" sem mexer em mais nada da trilha: o prêmio que já estava
##   lá desce para o nível "desloca" (que passa a ter prêmio); quem já tinha coletado o "at" antes fica com o que
##   coletou marcado no "desloca" (battle_pass.gd data) e pode coletar o novo.
## "so": número da temporada (opcional) — o item só existe nessa temporada (não volta quando a lista recomeça).
## Tipos: skin, mascara, capacete, mochila, colete, paraquedas, gesto, chaveiro, spray, emblema, titulo, pintura,
## camiseta, calca, conjunto (roupas de verdade: scripts/outfit.gd, campo "bp"; pintura/paraquedas de verdade: veh_skin.gd, 5º campo),
## arma (skin de arma de verdade: scripts/gun_skin.gd, campo "bp"; com "days" na skin é temporária e conta os dias a
## partir da coleta; sem "days" é para sempre, como comprada), gesto (com o id de um emote de verdade em
## scripts/emotes.gd, campo "bp", vira emote da conta e entra na roda; os outros gestos ainda são só prêmio guardado).
## Pintura temporária: veh_skin.gd TEMP (os dias somam com o tempo que ainda falta).
## cartao: cartão do inventário (cartoes.gd): "ct" é o tipo do cartão e "dias" quanto tempo vale depois de coletar
## (0 = não vence). O CARTÃO CRIAR SALA do Passe é temporário: enquanto vale, cria salas à vontade.
extends RefCounted

const SEASONS := [
	{
		"name": "MARCO ZERO", "col": Color(0.2, 0.85, 0.95),
		"zone": [
			{"t": "titulo", "id": "s1_t_recruta", "name": "Recruta da Zona", "rar": "comum"},
			{"t": "spray", "id": "s1_sp_caveira", "name": "Spray Caveira", "rar": "comum"},
			{"t": "chaveiro", "id": "s1_ch_placa", "name": "Chaveiro Placa", "rar": "raro"},
			{"t": "emblema", "id": "s1_em_marco", "name": "Emblema Marco Zero", "rar": "raro"},
			{"t": "capacete", "id": "s1_cap_campo", "name": "Capacete de Campo", "rar": "raro"},
			{"t": "gesto", "id": "s1_ge_continencia", "name": "Continência", "rar": "raro"},
			{"t": "mochila", "id": "s1_mo_patrulha", "name": "Mochila Patrulha", "rar": "epico"},
			{"t": "pintura", "id": "s1_pi_buggy", "name": "Buggy Areia", "rar": "epico"},
			{"t": "colete", "id": "s1_co_operador", "name": "Colete Operador", "rar": "epico"},
			{"t": "skin", "id": "s1_sk_batedor", "name": "Batedor da Zona", "rar": "epico"},
			# fora da ordem: nível fixo (os outros prêmios não mudam de lugar); só existem nesta temporada
			{"t": "camiseta", "id": "s1_cm_caveira", "name": "Camiseta Mira Mortal", "rar": "epico", "at": 40},
			{"t": "calca", "id": "s1_ca_exercito", "name": "Calça Mata Fechada", "rar": "epico", "at": 70},
			{"t": "paraquedas", "id": "s1_pq_marco", "name": "Paraquedas Marco Zero", "rar": "raro", "at": 90},
			# skin lendária do planador temporária (7 dias); no 99 nenhum outro prêmio muda de lugar
			{"t": "pintura", "id": "s1_pi_reilobo_7d", "name": "Planador Rei Lobo (7 dias)", "rar": "lendario", "at": 99},
			# CARTÃO CRIAR SALA temporário (10 dias): na temporada 1 o 25 não tinha prêmio (nada muda de lugar)
			{"t": "cartao", "id": "ct_sala_10d", "ct": "sala", "dias": 10, "name": "Cartão Criar Sala (10 dias)", "rar": "lendario", "at": 25, "desloca": 24},
			# emote "Vem!" de verdade (emotes.gd, campo "bp"; também vendido na loja): o 30 não tinha prêmio (nada muda de
			# lugar); só nesta temporada
			{"t": "gesto", "id": "s1_ge_vem", "name": "Vem!", "rar": "epico", "at": 30, "desloca": 31, "so": 1},
		],
		"dead": [
			{"t": "titulo", "id": "s1_t_morto", "name": "Sobrevivente Morto-Vivo", "rar": "raro"},
			{"t": "spray", "id": "s1_sp_deadzone", "name": "Spray Deadzone", "rar": "raro"},
			{"t": "chaveiro", "id": "s1_ch_granada", "name": "Chaveiro Granada", "rar": "epico"},
			{"t": "emblema", "id": "s1_em_cranio", "name": "Emblema Crânio de Aço", "rar": "epico"},
			{"t": "mascara", "id": "s1_ma_gas", "name": "Máscara de Gás", "rar": "epico"},
			{"t": "gesto", "id": "s1_ge_sinal", "name": "Sinal de Avanço", "rar": "epico"},
			{"t": "mochila", "id": "s1_mo_fantasma", "name": "Mochila Fantasma", "rar": "epico"},
			{"t": "paraquedas", "id": "s1_pq_noturno", "name": "Paraquedas Noturno", "rar": "lendario"},
			{"t": "pintura", "id": "s1_pi_heli", "name": "Helicóptero Sombra", "rar": "lendario"},
			{"t": "colete", "id": "s1_co_blindado", "name": "Colete Blindado Ouro", "rar": "lendario"},
			{"t": "capacete", "id": "s1_cap_ceifador", "name": "Capacete Ceifador", "rar": "lendario"},
			{"t": "skin", "id": "s1_sk_operador", "name": "Operador Fantasma", "rar": "lendario"},
			{"t": "pintura", "id": "s1_pi_inferno", "name": "Buggy Inferno", "rar": "epico", "at": 150},
			{"t": "conjunto", "id": "s1_cj_vortice", "name": "Conjunto Supernova", "rar": "lendario", "at": 195},
			# skin de arma lendária EXCLUSIVA do 1º passe e para sempre (gun_skin.gd "scar_ossuario": sem preço, fora das
			# caixas e presentes). O 197 era do Operador Fantasma: ele desce para o 196 e nada mais muda de lugar
			{"t": "arma", "id": "s1_ar_scar_ossuario", "name": "SCAR Ossuário", "rar": "lendario", "at": 197, "desloca": 196, "so": 1},
			# skin de arma temporária (some 10 dias depois de coletar: gun_skin.gd); no 198 nenhum outro prêmio muda de lugar
			{"t": "arma", "id": "s1_ar_m4_labareda", "name": "M4 Labareda (10 dias)", "rar": "lendario", "at": 198},
			# a mesma skin do planador do Zone Pass, por 17 dias (soma com o tempo que ainda falta)
			{"t": "pintura", "id": "s1_pi_reilobo_17d", "name": "Planador Rei Lobo (17 dias)", "rar": "lendario", "at": 199},
			{"t": "pintura", "id": "s1_pi_aurora", "name": "Avião Aurora", "rar": "lendario", "at": 200},
			# a Águia de Fogo (pets.gd "aguia_fogo"), só no Dead Pass da 1ª temporada e TEMPORÁRIA ("dias"; na loja, por
			# Moedas DZ, ela é para sempre). O 192 não tinha prêmio: ela entra sem mexer em mais nada da trilha
			{"t": "pet", "id": "s1_pet_aguia_fogo", "pet": "aguia_fogo", "dias": 10, "name": "Águia de Fogo", "rar": "lendario", "at": 192, "desloca": 191, "so": 1},
			# CARTÃO CRIAR SALA temporário (15 dias) logo no começo do Dead Pass: na temporada 1 o 103 não tinha prêmio
			{"t": "cartao", "id": "ct_sala_15d", "ct": "sala", "dias": 15, "name": "Cartão Criar Sala (15 dias)", "rar": "lendario", "at": 103, "desloca": 102},
		],
	},
	{
		"name": "NOITE FECHADA", "col": Color(0.62, 0.45, 1.0),
		"zone": [
			{"t": "titulo", "id": "s2_t_vigia", "name": "Vigia Noturno", "rar": "comum"},
			{"t": "spray", "id": "s2_sp_lua", "name": "Spray Lua Fria", "rar": "comum"},
			{"t": "chaveiro", "id": "s2_ch_lanterna", "name": "Chaveiro Lanterna", "rar": "raro"},
			{"t": "emblema", "id": "s2_em_coruja", "name": "Emblema Coruja", "rar": "raro"},
			{"t": "gesto", "id": "s2_ge_silencio", "name": "Silêncio", "rar": "raro"},
			{"t": "capacete", "id": "s2_cap_visao", "name": "Capacete Visão Noturna", "rar": "raro"},
			{"t": "mochila", "id": "s2_mo_escuro", "name": "Mochila Breu", "rar": "epico"},
			{"t": "pintura", "id": "s2_pi_buggy", "name": "Buggy Meia-Noite", "rar": "epico"},
			{"t": "colete", "id": "s2_co_tatico", "name": "Colete Tático Grafite", "rar": "epico"},
			{"t": "skin", "id": "s2_sk_sentinela", "name": "Sentinela", "rar": "epico"},
			# CARTÃO CRIAR SALA temporário (10 dias): na temporada 1 o 25 não tinha prêmio (nada muda de lugar)
			{"t": "cartao", "id": "ct_sala_10d", "ct": "sala", "dias": 10, "name": "Cartão Criar Sala (10 dias)", "rar": "lendario", "at": 25, "desloca": 24},
		],
		"dead": [
			{"t": "titulo", "id": "s2_t_cacador", "name": "Caçador da Noite", "rar": "raro"},
			{"t": "spray", "id": "s2_sp_olhos", "name": "Spray Olhos no Escuro", "rar": "raro"},
			{"t": "chaveiro", "id": "s2_ch_faca", "name": "Chaveiro Faca", "rar": "epico"},
			{"t": "emblema", "id": "s2_em_eclipse", "name": "Emblema Eclipse", "rar": "epico"},
			{"t": "mascara", "id": "s2_ma_capuz", "name": "Capuz Fantasma", "rar": "epico"},
			{"t": "gesto", "id": "s2_ge_sumir", "name": "Sumir na Fumaça", "rar": "epico"},
			{"t": "mochila", "id": "s2_mo_corvo", "name": "Mochila Corvo", "rar": "epico"},
			{"t": "paraquedas", "id": "s2_pq_eclipse", "name": "Paraquedas Eclipse", "rar": "lendario"},
			{"t": "pintura", "id": "s2_pi_heli", "name": "Helicóptero Breu", "rar": "lendario"},
			{"t": "colete", "id": "s2_co_noite", "name": "Colete Noite Fechada", "rar": "lendario"},
			{"t": "capacete", "id": "s2_cap_corvo", "name": "Capacete Corvo", "rar": "lendario"},
			{"t": "skin", "id": "s2_sk_espectro", "name": "Espectro Noturno", "rar": "lendario"},
			# CARTÃO CRIAR SALA temporário (15 dias) logo no começo do Dead Pass: na temporada 1 o 103 não tinha prêmio
			{"t": "cartao", "id": "ct_sala_15d", "ct": "sala", "dias": 15, "name": "Cartão Criar Sala (15 dias)", "rar": "lendario", "at": 103, "desloca": 102},
		],
	},
	{
		"name": "TEMPESTADE DE AÇO", "col": Color(1.0, 0.55, 0.2),
		"zone": [
			{"t": "titulo", "id": "s3_t_ferreiro", "name": "Ferreiro de Guerra", "rar": "comum"},
			{"t": "spray", "id": "s3_sp_raio", "name": "Spray Raio", "rar": "comum"},
			{"t": "chaveiro", "id": "s3_ch_engrenagem", "name": "Chaveiro Engrenagem", "rar": "raro"},
			{"t": "emblema", "id": "s3_em_bigorna", "name": "Emblema Bigorna", "rar": "raro"},
			{"t": "gesto", "id": "s3_ge_punho", "name": "Punho de Aço", "rar": "raro"},
			{"t": "capacete", "id": "s3_cap_rebite", "name": "Capacete Rebitado", "rar": "raro"},
			{"t": "mochila", "id": "s3_mo_sucata", "name": "Mochila Sucata", "rar": "epico"},
			{"t": "pintura", "id": "s3_pi_buggy", "name": "Buggy Ferrugem", "rar": "epico"},
			{"t": "colete", "id": "s3_co_placas", "name": "Colete de Placas", "rar": "epico"},
			{"t": "skin", "id": "s3_sk_soldador", "name": "Soldador", "rar": "epico"},
			# CARTÃO CRIAR SALA temporário (10 dias): na temporada 1 o 25 não tinha prêmio (nada muda de lugar)
			{"t": "cartao", "id": "ct_sala_10d", "ct": "sala", "dias": 10, "name": "Cartão Criar Sala (10 dias)", "rar": "lendario", "at": 25, "desloca": 24},
		],
		"dead": [
			{"t": "titulo", "id": "s3_t_tempestade", "name": "Olho da Tempestade", "rar": "raro"},
			{"t": "spray", "id": "s3_sp_trovao", "name": "Spray Trovão", "rar": "raro"},
			{"t": "chaveiro", "id": "s3_ch_bala", "name": "Chaveiro Bala de Ouro", "rar": "epico"},
			{"t": "emblema", "id": "s3_em_aco", "name": "Emblema Aço Vivo", "rar": "epico"},
			{"t": "mascara", "id": "s3_ma_ferro", "name": "Máscara de Ferro", "rar": "epico"},
			{"t": "gesto", "id": "s3_ge_martelo", "name": "Martelada", "rar": "epico"},
			{"t": "mochila", "id": "s3_mo_blindada", "name": "Mochila Blindada", "rar": "epico"},
			{"t": "paraquedas", "id": "s3_pq_trovao", "name": "Paraquedas Trovão", "rar": "lendario"},
			{"t": "pintura", "id": "s3_pi_heli", "name": "Helicóptero Cromado", "rar": "lendario"},
			{"t": "colete", "id": "s3_co_titanio", "name": "Colete Titânio", "rar": "lendario"},
			{"t": "capacete", "id": "s3_cap_tita", "name": "Capacete Titã", "rar": "lendario"},
			{"t": "skin", "id": "s3_sk_tita", "name": "Titã de Aço", "rar": "lendario"},
			# CARTÃO CRIAR SALA temporário (15 dias) logo no começo do Dead Pass: na temporada 1 o 103 não tinha prêmio
			{"t": "cartao", "id": "ct_sala_15d", "ct": "sala", "dias": 15, "name": "Cartão Criar Sala (15 dias)", "rar": "lendario", "at": 103, "desloca": 102},
		],
	},
]
