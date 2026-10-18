#!/bin/zsh
# Usage: tools/gameplay_record.sh [-v] [-o dir] [clip ...]   (all clips when none given)
# Records the gameplay cuts for social media (dev/gameplay.tscn and a few trailer framings) with
# Godot's Movie Maker at 60 fps, 1920x1080, converts each to MP4 (H.264, AAC) in the output dir and
# deletes its AVI at once (the disk is short). Two Godot windows at a time at most (tools/godot_slot.sh).
# -v: the vertical 1080x1920 version of each cut, its middle cropped from the 16:9 MP4 (recorded first
# if missing). Godot cannot render it upright: the Mac's screen is not 1920 px tall, the window is
# clamped and the Movie Maker wrote a stretched 1920x1080.
cd /Users/allanmatheus/jogo
RES=1920x1080; TAG=""; VERT=0
OUT=~/Downloads/DEAD_AIR_gameplay
while [[ $1 == -* ]]; do
	case $1 in
		-v) VERT=1 ;;
		-o) OUT=$2; shift ;;
	esac
	shift
done
TMP=/private/tmp/claude-501/gameplay_avi
mkdir -p $OUT $TMP
printf '[editor]\n\nmovie_writer/mjpeg_quality=0.95\n' > override.cfg   # (removed at the end)
T=res://dev/trailer.tscn
G=res://dev/gameplay.tscn

# rec <name> <godot args...>
rec() {
	local name=$1; shift
	local avi=$TMP/$name$TAG.avi
	tools/godot_slot.sh $GODOT --path . --write-movie $avi --fixed-fps 60 --resolution $RES "$@" 2>&1 | grep -E 'SCRIPT ERROR|Parse Error' | head -3
	if [[ -s $avi ]]; then
		ffmpeg -loglevel error -y -i $avi -c:v libx264 -preset slow -crf 16 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$OUT/$name$TAG.mp4" && rm -f -- "$avi"
		echo "== $name$TAG $(ls -la "$OUT/$name$TAG.mp4" | awk '{print $5}')"
	else
		echo "== $name$TAG FAILED"
	fi
}

one() {
	if (( VERT )); then
		[[ -s $OUT/$1.mp4 ]] || VERT=0 one $1
		ffmpeg -loglevel error -y -i "$OUT/$1.mp4" -vf "crop=608:1080:656:0,scale=1080:1920:flags=lanczos,unsharp=5:5:0.6" -c:v libx264 -preset slow -crf 16 -pix_fmt yuv420p -c:a copy -movflags +faststart "$OUT/${1}_vertical.mp4"
		echo "== ${1}_vertical $(ls -la "$OUT/${1}_vertical.mp4" | awk '{print $5}')"
		return
	fi
	case $1 in
		01_cadeira|02_apagao|03_corredor|04_fogo|05_ar|06_eco) rec $1 $G -- --clip=${1#*_} ;;
		07_olho) rec $1 $T -- --shot=eye --mission=m05 --advance=300 --focus=cameras --zoom=2 --mute-voices ;;
		08_cam04_bonde) rec $1 $T -- --shot=street --mission=m03 --flag=teo.located --advance=1574 --focus=cameras --zoom=0 --mute-voices ;;
		09_bonde_fogo) rec $1 --quit-after 600 res://dev/set_view.tscn -- --set=aurora --frame=R4 --color=1 --cam=4.5,3.2,-3.5 --at=0,3.0,-12.5 ;;
		10_robo) rec $1 $T -- --shot=robot --mute-voices ;;
	esac
}

all=(01_cadeira 02_apagao 03_corredor 04_fogo 05_ar 06_eco 07_olho 08_cam04_bonde 10_robo)   # (09_bonde_fogo: the street framing makes its flames read as paper; left out)
want=(${@:-$all})
half=$(( (${#want} + 1) / 2 ))
( for n in ${want[1,$half]}; do one $n; done ) &
( for n in ${want[$((half + 1)),-1]}; do one $n; done ) &
wait
rm -f override.cfg
echo "== done: $OUT"
