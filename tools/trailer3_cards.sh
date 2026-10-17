#!/bin/zsh
# The gameplay trailer's cards (tools/trailer3_assemble.sh), from dev/title_card.tscn into
# dev/out/trailer3/cards, one window at a time through godot_slot.
cd /Users/allanmatheus/jogo
OUT=dev/out/trailer3/cards
mkdir -p $OUT
card() {   # card <name> <line> <sub>
	tools/godot_slot.sh $GODOT --path . --resolution 1920x1080 res://dev/capture.tscn -- \
		--scene=res://dev/title_card.tscn --out=$OUT/$1.png --wait=0.6 "--line=$2" "--sub=$3" 2>&1 | grep -E 'saved'
}
card c1 "VOCÊ OPERA A ÚLTIMA ESTAÇÃO QUE AINDA ESCUTA." "RK-7 · 03:00"
card c2 "A ENERGIA NÃO DÁ PARA TUDO." "ESCOLHA O QUE FICA LIGADO"
card c3 "AS CÂMERAS MOSTRAM O QUE AINDA NÃO ACONTECEU." ""
card c4 "ALGUÉM CORTOU A LINHA K." ""
card c5 "ALGUÉM AINDA ESTÁ OUVINDO." ""
card end "" "EM BREVE NA STEAM"
