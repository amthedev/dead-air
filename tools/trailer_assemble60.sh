#!/bin/zsh
# The 60-second trailer: fast cuts from the takes in dev/out/trailer2 (tools/trailer_record.sh),
# the cards (dev/title_card.tscn, in dev/out/trailer2/cards), a drone bed, a sub-boom on every card
# and a burst of radio static between the acts. Writes ~/Downloads/DEAD_AIR_trailer_60s.mp4.
set -e
cd /Users/allanmatheus/jogo/dev/out/trailer2
FF=/opt/homebrew/bin/ffmpeg
mkdir -p seg60
rm -f seg60/*.mp4(N) list60.txt
n=0
ENC=(-c:v libx264 -preset medium -crf 16 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2)
# take <file> <start> <seconds>: a hard cut, the first and last 2 frames dipped
take() {
	n=$((n+1)); local o=$(printf "seg60/%02d.mp4" $n)
	local d=$3; local out=$(echo "$d - 0.07" | bc)
	$FF -loglevel error -y -ss $2 -t $d -i $1.avi \
		-vf "scale=1920:1080:flags=lanczos,fps=30,format=yuv420p,fade=t=in:st=0:d=0.07,fade=t=out:st=$out:d=0.07" \
		-af "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:st=0:d=0.05,afade=t=out:st=$out:d=0.07" $ENC $o
	echo "file '$o'" >> list60.txt
}
# glitch <seconds>: a flash of tape noise with a crack of static
glitch() {
	n=$((n+1)); local o=$(printf "seg60/%02d.mp4" $n)
	$FF -loglevel error -y -f lavfi -t $1 -i "nullsrc=s=480x270:r=30,geq=lum='random(1)*190':cb=128:cr=128" \
		-f lavfi -t $1 -i "anoisesrc=color=white:amplitude=0.45:sample_rate=48000" \
		-filter_complex "[0:v]scale=1920:1080:flags=neighbor,format=yuv420p[v];[1:a]highpass=f=700,lowpass=f=6000,aformat=channel_layouts=stereo[a]" \
		-map "[v]" -map "[a]" $ENC $o
	echo "file '$o'" >> list60.txt
}
# card <png> <seconds>: static, then the words fade up out of black
card() {
	n=$((n+1)); local o=$(printf "seg60/%02d.mp4" $n)
	local d=$2; local out=$(echo "$d - 0.3" | bc)
	$FF -loglevel error -y -loop 1 -t $d -i cards/$1.png -f lavfi -t $d -i "anullsrc=r=48000:cl=stereo" \
		-filter_complex "[0:v]scale=1920:1080,fps=30,format=yuv420p,fade=t=in:st=0.05:d=0.3,fade=t=out:st=$out:d=0.3[v]" \
		-map "[v]" -map 1:a $ENC $o
	echo "file '$o'" >> list60.txt
}
take menu 12.4 3.6
glitch 0.1
card c1 1.3
take corridor 3.0 1.4
take radio 3.5 1.8
take cam01 2.0 2.0
take cam02 2.0 2.0
take anomaly 2.0 2.2
glitch 0.1
card c2 1.3
take hellem 4.0 2.6
take valve 4.2 2.6
take junction 3.8 2.2
take port 3.2 2.4
take robot 4.4 2.0
take place 1.8 3.0
glitch 0.1
card c3 1.3
take aurora_door 1.5 1.8
take street 1.2 1.8
take aurora_fire 1.5 2.2
take timeline 1.5 1.6
glitch 0.1
card c4 1.3
take cut 15.0 2.8
take scar 3.4 2.0
take lab 2.5 2.2
take eye 1.5 2.4
take riser 1.0 1.8
take amp 1.5 2.0
take eco 4.0 2.4
glitch 0.12
card c5 1.8
card end 2.8
$FF -loglevel error -y -f concat -safe 0 -i list60.txt -c copy body60.mp4
dur=$($FF -i body60.mp4 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
# The boom track: one hit at every glitch (the cuts between acts) and a long one under the title.
glitch_at=()
t=0
for f in $(sed "s/file '\(.*\)'/\1/" list60.txt); do
	len=$($FF -i $f 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
	if (( len < 0.2 )); then glitch_at+=($t); fi
	t=$(echo "$t + $len" | bc)
done
title_at=$(echo "$dur - 2.8" | bc)
expr=""
for g in $glitch_at $title_at; do
	expr+="+0.9*sin(2*PI*45*(t-$g))*exp(-3*(t-$g))*gte(t\\,$g)"   # the comma escaped for the filter graph
done
$FF -loglevel error -y -i body60.mp4 \
	-f lavfi -t $dur -i "anoisesrc=color=brown:amplitude=0.5:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49.7:sample_rate=48000" \
	-f lavfi -t $dur -i "aevalsrc=0${expr}:s=48000:d=$dur" \
	-filter_complex "[1:a]lowpass=f=160,volume=0.22[n];[2:a]volume=0.1[s1];[3:a]volume=0.1[s2];[4:a]lowpass=f=120,volume=0.9[b];[n][s1][s2][b]amix=inputs=4:normalize=0,aformat=channel_layouts=stereo,afade=t=in:d=1.5,afade=t=out:st=$(echo "$dur - 1.5" | bc):d=1.5[bed];[0:a][bed]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
	-map 0:v -map "[a]" -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 192k "$HOME/Downloads/DEAD_AIR_trailer_60s.mp4"
ls -la "$HOME/Downloads/DEAD_AIR_trailer_60s.mp4"
echo "duration $dur"
