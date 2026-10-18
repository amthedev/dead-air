#!/bin/zsh
# The story trailer's cards (tools/trailer_assemble_story.sh), captured from dev/title_card.tscn
# into <dir>/cards (default dev/out/trailer2). One Godot window at a time, through godot_slot.
cd ${PROJECT_DIR:-/Users/allanmatheus/jogo}
OUT=${TRAILER_DIR:-dev/out/trailer2}/cards
mkdir -p $OUT
card() {   # card <name> <line> <sub>
	/Users/allanmatheus/jogo/tools/godot_slot.sh $GODOT --path . --resolution 1920x1080 res://dev/capture.tscn -- \
		--scene=res://dev/title_card.tscn --out=$OUT/$1.png --wait=0.6 "--line=$2" "--sub=$3" 2>&1 | grep -E 'saved' 
}
card s1 "2049. UMA CIDADE INTEIRA FICOU EM SILÊNCIO." "NINGUÉM SABE O QUE ACONTECEU"
card s2 "VOCÊ OPERA A ÚLTIMA ESTAÇÃO QUE AINDA ESCUTA." "RK-7 · RETRANSMISSÃO SUBTERRÂNEA"
card s3 "UMA MULHER PEDE AJUDA PELO RÁDIO." "147,30 MHz"
card s4 "AS CÂMERAS MOSTRAM O QUE AINDA NÃO ACONTECEU." "NÃO CONFIE EM DUAS TELAS SÓ PORQUE ELAS CONCORDAM"
card s5 "E A VOZ NO RÁDIO..." ""
card s6 "...É A SUA." ""
card end "" "EM BREVE NA STEAM"
