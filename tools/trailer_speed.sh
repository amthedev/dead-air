#!/bin/zsh
# Usage: tools/trailer_speed.sh <take.avi> [speed] [out.mp4]
# Slows a take recorded sped up (dev/trailer.gd or dev/trailer_play.gd with --speed=S) back to real
# time: the frames in between are rebuilt by motion interpolation (back to 30 fps) and the sound,
# played S times faster (and higher), is stretched back to its pitch (recorded at 96 kHz by
# override.cfg so nothing above the voice range is lost on the way).
set -e
in=$1; s=${2:-2}; out=${3:-${in:r}.mp4}
rate=$(/opt/homebrew/bin/ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate -of csv=p=0 $in)
/opt/homebrew/bin/ffmpeg -loglevel error -y -i $in -filter_complex \
	"[0:v]setpts=$s*PTS,minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1,format=yuv420p[v];[0:a]asetrate=$((rate / s)),aresample=48000[a]" \
	-map "[v]" -map "[a]" -c:v libx264 -preset fast -crf 14 -c:a pcm_s16le ${out:r}.mov
echo "== ${out:r}.mov"
