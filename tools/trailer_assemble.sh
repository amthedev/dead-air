#!/bin/zsh
# Cuts the takes, adds cards, a drone bed and radio static, and writes the trailer.
set -e
cd /Users/allanmatheus/jogo/dev/out/trailer2
FF=/opt/homebrew/bin/ffmpeg
mkdir -p seg
rm -f seg/*.mp4(N) list.txt
n=0
FADE=0.45
# take <file> <start> <seconds>
take() {
	n=$((n+1)); local o=$(printf "seg/%02d.mp4" $n)
	local d=$3; local out=$(echo "$d - $FADE" | bc)
	$FF -loglevel error -y -ss $2 -t $d -i $1.avi \
		-vf "scale=1920:1080:flags=lanczos,fps=30,format=yuv420p,fade=t=in:st=0:d=$FADE,fade=t=out:st=$out:d=$FADE" \
		-af "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:st=0:d=$FADE,afade=t=out:st=$out:d=$FADE" \
		-c:v libx264 -preset medium -crf 16 -c:a aac -b:a 192k $o
	echo "file '$o'" >> list.txt
}
# card <png> <seconds>: a burst of static, then silence
card() {
	n=$((n+1)); local o=$(printf "seg/%02d.mp4" $n)
	local d=$2; local out=$(echo "$d - 0.6" | bc)
	$FF -loglevel error -y -loop 1 -t $d -i cards/$1.png \
		-f lavfi -t $d -i "anoisesrc=color=white:amplitude=0.35:sample_rate=48000" \
		-filter_complex "[0:v]scale=1920:1080,fps=30,format=yuv420p,fade=t=in:st=0.15:d=0.5,fade=t=out:st=$out:d=0.6[v];[1:a]highpass=f=900,lowpass=f=5200,volume='if(lt(t,0.28),1,0)':eval=frame,afade=t=out:st=0.2:d=0.12,aformat=channel_layouts=stereo[a]" \
		-map "[v]" -map "[a]" -c:v libx264 -preset medium -crf 16 -c:a aac -b:a 192k $o
	echo "file '$o'" >> list.txt
}
take menu 9.8 10.5
card c1 2.6
take corridor 1.2 4.6
take radio 1.5 4.6
take anomaly 1.8 5.0
take grid 1.0 6.0
card c2 2.6
take hellem 2.2 6.4
take robot 3.0 6.0
card c3 2.6
take street 1.2 5.6
take timeline 1.5 3.6
card c4 2.6
take cut 15.0 6.0
take riser 1.5 4.0
take scar 3.4 2.1
take lab 2.0 5.2
take eye 1.2 5.0
take amp 1.5 4.5
take noar 1.2 5.2
take eco 1.5 6.5
card c5 3.2
card end 4.5
$FF -loglevel error -y -f concat -safe 0 -i list.txt -c copy body.mp4
dur=$($FF -i body.mp4 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
# A low drone under everything: brown noise below 160 Hz and two slow beating tones.
$FF -loglevel error -y -i body.mp4 \
	-f lavfi -t $dur -i "anoisesrc=color=brown:amplitude=0.5:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49.6:sample_rate=48000" \
	-filter_complex "[1:a]lowpass=f=160,volume=0.22[n];[2:a]volume=0.10[s1];[3:a]volume=0.10[s2];[n][s1][s2]amix=inputs=3:normalize=0,aformat=channel_layouts=stereo,afade=t=in:d=2,afade=t=out:st=$(echo "$dur - 3" | bc):d=3[bed];[0:a][bed]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
	-map 0:v -map "[a]" -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 192k "$HOME/Downloads/DEAD_AIR_trailer.mp4"
ls -la "$HOME/Downloads/DEAD_AIR_trailer.mp4"
echo "duration $dur"
