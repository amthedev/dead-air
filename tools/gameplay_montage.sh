#!/bin/zsh
# Usage: tools/gameplay_montage.sh <logo.png> [cuts.txt] [name]
#   cuts.txt: one cut a line, "<cut> <start s> <seconds>" (# starts a comment); default: the built-in list.
#   name: the output's name, DEAD_AIR_<name>_horizontal.mp4 / _vertical.mp4 (default: gameplay).
# A gameplay video to voice over (Allan, 18/10: not a trailer: gameplay he dubs and reacts to). The
# logo once at the start, then the cuts from tools/gameplay_record.sh one after the other, whole,
# straight cuts as in an edited play-through, the game's own sound only (no music, no drone), its
# loudness kept low (-20 LUFS) to leave room for his voice. Writes DEAD_AIR_gameplay_horizontal.mp4
# (1920x1080) and DEAD_AIR_gameplay_vertical.mp4 (1080x1920, the middle of each frame, as the cuts'
# verticals) to ~/Downloads/DEAD_AIR_gameplay.
# The logo: tools/godot_slot.sh $GODOT --path . res://dev/capture.tscn -- \
#     --scene=res://dev/title_card.tscn --sub= --size=1920x1080 --out=<png>
set -e
LOGO=${1:?logo png}
LIST=${2:-}
NAME=${3:-gameplay}
SRC=~/Downloads/DEAD_AIR_gameplay
W=/private/tmp/claude-501/gameplay_montage
FF=/opt/homebrew/bin/ffmpeg
mkdir -p $W
rm -f $W/*.mp4(N) $W/*.txt(N)

# seg <in> <start> <seconds> <video filter> <out>: one piece, the same format for all (a straight cut)
seg() {
	$FF -loglevel error -y -ss $2 -t $3 -i $1 \
		-vf "$4,fps=60,format=yuv420p" \
		-af "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:st=0:d=0.03,afade=t=out:st=$(echo "$3 - 0.03" | bc):d=0.03" \
		-c:v libx264 -preset medium -crf 15 -c:a aac -b:a 192k $5
}

# logo <video filter> <out>: the logo out of black and back, 3 s, silent
logo() {
	$FF -loglevel error -y -loop 1 -t 3 -i $LOGO -f lavfi -t 3 -i "anullsrc=r=48000:cl=stereo" \
		-filter_complex "[0:v]$1,fps=60,format=yuv420p,fade=t=in:st=0:d=0.6,fade=t=out:st=2.4:d=0.6[v]" \
		-map "[v]" -map 1:a -c:v libx264 -preset medium -crf 15 -c:a aac -b:a 192k $2
}

CUTS=(
	"10_robo 0.6 8.4"          # the robot down the service tunnel, its feed going over to night vision
	"07_olho 0.6 7.4"          # CAM-03: someone in the radio room
	"01_cadeira 0.5 12.4"      # someone at the radio, his back to you; the light: the chair is empty
	"04_fogo 0.5 21.6"         # the breaker blows, the panel catches; the extinguisher
	"05_ar 0.5 14.2"           # no air
	"03_corredor 0.5 12.9"     # the corridor: him at the far end, then nearer; the light: no one
	"08_cam04_bonde 0.5 8.2"   # the tram burning on CAM-04
	"06_eco 0.5 13.2"          # 04:12, the Eco
	"02_apagao 0.5 12.4"       # the generator dies; in the doorway, him; the light: gone
)

if [[ -n $LIST ]]; then
	CUTS=()
	while IFS= read -r line; do
		line=${line%%\#*}
		[[ -z ${line// /} ]] || CUTS+=("$line")
	done < $LIST
fi

# build <name> <video filter for the cuts> <video filter for the logo>
build() {
	local list=$W/list_$1.txt i=0
	logo "$3" $W/$1_00.mp4
	echo "file '$W/$1_00.mp4'" > $list
	for c in $CUTS; do
		local p=(${=c}); i=$((i+1)); local o=$(printf "$W/$1_%02d.mp4" $i)
		seg $SRC/${p[1]}.mp4 ${p[2]} ${p[3]} "$2" $o
		echo "file '$o'" >> $list
	done
	$FF -loglevel error -y -f concat -safe 0 -i $list -c copy $W/$1_all.mp4
	$FF -loglevel error -y -i $W/$1_all.mp4 -af "loudnorm=I=-20:TP=-2:LRA=14,aresample=48000" \
		-c:v copy -c:a aac -b:a 192k -movflags +faststart "$SRC/DEAD_AIR_${NAME}_$1.mp4"
	rm -f $W/$1_*.mp4(N)
	echo "== DEAD_AIR_${NAME}_$1.mp4 $(ls -la "$SRC/DEAD_AIR_${NAME}_$1.mp4" | awk '{print $5}')"
}
build horizontal "scale=1920:1080:flags=lanczos" "scale=1920:1080:flags=lanczos"
build vertical "crop=608:1080:656:0,scale=1080:1920:flags=lanczos,unsharp=5:5:0.6" \
	"crop=iw*0.62:ih*0.62,scale=1080:-2:flags=lanczos,pad=1080:1920:(ow-iw)/2:(oh-ih)/2:black"
