#!/usr/bin/env bash
## Ferramenta (roda no computador, não vai no jogo): refaz do zero as malhas prontas das roupas da personagem feminina
## (assets/outfit/malhas_f/: camiseta_<corte>.res e calca_<corte>.res de cada peça dela do catálogo, as variantes por
## dentro do cano e as de iniciante, a lista de tools/export_corpo.gd chaves()) a partir do assets/female.glb que
## estiver no projeto agora.
## Rodar sempre que o corpo dela mudar (malha, pesos, normais, vértices novos): as malhas guardam índices dos vértices
## do corpo; com o corpo trocado e sem refazer, o jogo não esconde a pele de baixo da roupa (outfit.gd _pele confere
## "corpo_nv" e só avisa). Nada aqui guarda índices ou contagens do corpo: tudo sai do corpo atual.
##   1. importação do female.glb em dia (md5 do arquivo = source_md5 da importação; senão roda godot --import, o mesmo
##      que o editor faz ao abrir: sem isso as ferramentas leriam o corpo velho)
##   2. tools/export_corpo.gd --ch=f   -> corpo_f.json (pele: posição, normal, ossos, pesos, medidas de referência e a
##      lista das peças)
##   3. tools/make_roupas.py --ch=f    -> cai_f.json (caimento do pano e pele escondida, por vértice, de cada peça)
##   4. tools/build_roupas.gd --ch=f   -> assets/outfit/malhas_f/*.res (pano, física do pano, pele_dentro, corpo_nv)
##   5. tools/confere_roupas_f.gd      -> confere as malhas novas com o corpo atual; depois apaga da pasta só as malhas
##      de peças que não existem mais (não estão na lista e não foram refeitas agora)
##   6. com --icones: tools/fotos_roupas.gd --f (precisa de tela: xvfb-run) e godot --import dos ícones
## As malhas do masculino (assets/outfit/malhas/) não mudam: o md5 delas é conferido antes e depois.
## Uso: tools/refazer_roupas_f.sh [--icones]
##   GODOT=<godot 4.7.x> (padrão: $G do ~/.dzenv, senão "godot" do PATH); WORK=<pasta dos .json> (padrão: temporária)
##   LOCK=<arquivo> roda cada godot com flock nesse arquivo (vários godot ao mesmo tempo na mesma máquina)
if [ -z "${GODOT:-}" ] && [ -f "$HOME/.dzenv" ]; then
	# shellcheck disable=SC1091
	source "$HOME/.dzenv"
	GODOT="${G:-}"
fi
set -euo pipefail
GODOT="${GODOT:-godot}"
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${WORK:-$(mktemp -d "${TMPDIR:-/tmp}/roupas_f.XXXXXX")}"
LOCK="${LOCK:-}"
ICONES=0
for a in "$@"; do
	case "$a" in
		--icones) ICONES=1 ;;
		*) echo "uso: $0 [--icones]"; exit 2 ;;
	esac
done
mkdir -p "$WORK"
cd "$PROJ"

# godot com tempo máximo (e na fila do flock em $LOCK, se tiver); gx: o mesmo com tela virtual (fotos dos ícones)
g() {
	local pre=()
	[ -n "$LOCK" ] && pre=(flock "$LOCK")
	${pre[@]+"${pre[@]}"} timeout 900 "$GODOT" "$@"
}
gx() {
	local pre=()
	[ -n "$LOCK" ] && pre=(flock "$LOCK")
	${pre[@]+"${pre[@]}"} timeout 900 xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" "$@"
}
# o log de um godot não pode ter erro de script
limpo() {
	if grep -q "SCRIPT ERROR\|Parse Error\|Failed to load script" "$1"; then
		echo "ERRO no godot (veja $1):"
		grep -A3 "SCRIPT ERROR\|Parse Error\|Failed to load script" "$1" | head -20
		exit 1
	fi
}
importacao_em_dia() {
	local imp src
	imp="$(ls .godot/imported/female.glb-*.md5 2>/dev/null | head -1 || true)"
	[ -n "$imp" ] || return 1
	src="$(sed -n 's/^source_md5="\([0-9a-f]*\)".*/\1/p' "$imp")"
	[ "$src" = "$(md5sum assets/female.glb | cut -d' ' -f1)" ]
}

command -v "$GODOT" > /dev/null || { echo "ERRO: godot não encontrado ($GODOT); use GODOT=<caminho>"; exit 1; }
python3 -c "import numpy" || { echo "ERRO: make_roupas.py precisa de python3 com numpy"; exit 1; }
echo "projeto $PROJ | intermediários em $WORK"
md5sum assets/outfit/malhas/*.res > "$WORK/masculino_antes.md5"

echo "== 1/5 importação do female.glb"
if importacao_em_dia; then
	echo "em dia"
else
	echo "female.glb mudou desde a última importação: godot --import"
	g --headless --path . --import > "$WORK/import.log" 2>&1 || true
	importacao_em_dia || { echo "ERRO: a importação do female.glb continua velha (veja $WORK/import.log)"; exit 1; }
fi

echo "== 2/5 pele do corpo (tools/export_corpo.gd)"
rm -f "$WORK/corpo_f.json" "$WORK/cai_f.json"
g --headless --path . -s res://tools/export_corpo.gd -- --ch=f --out="$WORK/corpo_f.json" > "$WORK/export.log" 2>&1 || true
limpo "$WORK/export.log"
[ -s "$WORK/corpo_f.json" ] || { echo "ERRO: export_corpo não gravou $WORK/corpo_f.json (veja $WORK/export.log)"; exit 1; }

echo "== 3/5 caimento (tools/make_roupas.py)"
python3 tools/make_roupas.py "$WORK/corpo_f.json" "$WORK/cai_f.json" --ch=f | tee "$WORK/make.log"
[ -s "$WORK/cai_f.json" ] || { echo "ERRO: make_roupas não gravou $WORK/cai_f.json"; exit 1; }

echo "== 4/5 malhas prontas (tools/build_roupas.gd)"
touch "$WORK/inicio"
sleep 1
g --headless --path . -s res://tools/build_roupas.gd -- --in="$WORK/cai_f.json" --ch=f > "$WORK/build.log" 2>&1 || true
limpo "$WORK/build.log"
grep "malhas_f/.*vértices" "$WORK/build.log" || true
nk="$(python3 -c "import json,sys; print(len(json.load(open(sys.argv[1]))))" "$WORK/cai_f.json")"
nok="$(grep -c "malhas_f/.*erro 0$" "$WORK/build.log" || true)"
[ "$nok" = "$nk" ] || { echo "ERRO: build_roupas gravou $nok de $nk malhas (veja $WORK/build.log)"; exit 1; }

echo "== 5/5 conferência (tools/confere_roupas_f.gd)"
g --headless --path . -s res://tools/confere_roupas_f.gd > "$WORK/confere.log" 2>&1 || true
limpo "$WORK/confere.log"
grep "^corpo feminino\|^OK \|^RUIM \|^FALTA \|^SOBRA \|^CONFERE_ROUPAS_F" "$WORK/confere.log" || true
grep -q "^CONFERE_ROUPAS_F OK" "$WORK/confere.log" || { echo "ERRO: as malhas novas não conferem com o corpo (veja $WORK/confere.log)"; exit 1; }
# malha de uma peça que não existe mais (fora da lista e de antes desta rodada): sai. Só as que a conferência deu como
# sobra (as da lista ficam sempre, refeitas agora)
for f in $(sed -n 's#^SOBRA res://\([^ ]*\.res\) .*#\1#p' "$WORK/confere.log"); do
	if [ -f "$f" ] && [ ! "$f" -nt "$WORK/inicio" ]; then
		rm -f "$f"
		echo "apagada (velha): $f"
	fi
done

if [ "$ICONES" = 1 ]; then
	echo "== ícones (tools/fotos_roupas.gd --f)"
	command -v xvfb-run > /dev/null || { echo "ERRO: os ícones precisam de xvfb-run (ou de uma tela)"; exit 1; }
	gx --path . --rendering-driver opengl3 --resolution 512x512 --fixed-fps 60 -s res://tools/fotos_roupas.gd -- --f --ids=blusa_basica_f,calca_basica_f > "$WORK/icones.log" 2>&1 || true
	limpo "$WORK/icones.log"
	grep "^ICONE" "$WORK/icones.log" || true
	[ "$(grep -c "^ICONE [a-z_]* \[" "$WORK/icones.log" || true)" = 2 ] || { echo "ERRO: ícones não saíram (veja $WORK/icones.log)"; exit 1; }
	g --headless --path . --import > "$WORK/import_icones.log" 2>&1 || true
fi

md5sum assets/outfit/malhas/*.res > "$WORK/masculino_depois.md5"
if cmp -s "$WORK/masculino_antes.md5" "$WORK/masculino_depois.md5"; then
	echo "masculino: $(wc -l < "$WORK/masculino_depois.md5") malhas iguais (md5)"
else
	echo "ERRO: malhas do masculino mudaram:"; diff "$WORK/masculino_antes.md5" "$WORK/masculino_depois.md5" || true; exit 1
fi
echo "PRONTO: assets/outfit/malhas_f refeita do female.glb atual"
