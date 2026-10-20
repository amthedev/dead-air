#!/bin/zsh
# The story trailer (~90 s): the premise told in short cards between the takes of dev/out/trailer2
# (tools/trailer_record.sh), cuts that speed up towards the end, a drone bed, a sub-boom on every
# card, a pulse that quickens through the last act, a beat of silence before "...é a sua" and the
# title. Cards come from dev/title_card.tscn (tools/trailer_cards_story.sh). Writes
# ~/Downloads/DEAD_AIR_trailer.mp4. TRAILER_DIR overrides the folder (e.g. a clean worktree's).
set -e
cd ${TRAILER_DIR:-/Users/allanmatheus/jogo/dev/out/trailer2}
FF=/opt/homebrew/bin/ffmpeg
mkdir -p segS
rm -f segS/*.mp4(N) listS.txt
n=0
ENC=(-c:v libx264 -preset medium -crf 16 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2)
# take <file> <start> <seconds> [fade]: a cut, dipped at both ends (longer dips in the slow open)
take() {
	n=$((n+1)); local o=$(printf "segS/%02d.mp4" $n)
	local d=$3; local f=${4:-0.08}; local out=$(echo "$d - $f" | bc)
	$FF -loglevel error -y -ss $2 -t $d -i $1.avi \
		-vf "scale=1920:1080:flags=lanczos,fps=30,format=yuv420p,fade=t=in:st=0:d=$f,fade=t=out:st=$out:d=$f" \
		-af "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:st=0:d=$f,afade=t=out:st=$out:d=$f" $ENC $o
	echo "file '$o'" >> listS.txt
}
# glitch <seconds>: tape noise with a crack of static, between the acts
glitch() {
	n=$((n+1)); local o=$(printf "segS/%02d.mp4" $n)
	$FF -loglevel error -y -f lavfi -t $1 -i "nullsrc=s=480x270:r=30,geq=lum='random(1)*190':cb=128:cr=128" \
		-f lavfi -t $1 -i "anoisesrc=color=white:amplitude=0.45:sample_rate=48000" \
		-filter_complex "[0:v]scale=1920:1080:flags=neighbor,format=yuv420p[v];[1:a]highpass=f=700,lowpass=f=6000,aformat=channel_layouts=stereo[a]" \
		-map "[v]" -map "[a]" $ENC $o
	echo "file '$o'" >> listS.txt
}
# card <png> <seconds>: the words fade up out of black, long enough to read
card() {
	n=$((n+1)); local o=$(printf "segS/%02d.mp4" $n)
	local d=$2; local out=$(echo "$d - 0.35" | bc)
	$FF -loglevel error -y -loop 1 -t $d -i cards/$1.png -f lavfi -t $d -i "anullsrc=r=48000:cl=stereo" \
		-filter_complex "[0:v]scale=1920:1080,fps=30,format=yuv420p,fade=t=in:st=0.1:d=0.45,fade=t=out:st=$out:d=0.35[v]" \
		-map "[v]" -map 1:a $ENC $o
	echo "file '$o'" >> listS.txt
}
# black <seconds>: silence before the last words
black() {
	n=$((n+1)); local o=$(printf "segS/%02d.mp4" $n)
	$FF -loglevel error -y -f lavfi -t $1 -i "color=c=black:s=1920x1080:r=30" -f lavfi -t $1 -i "anullsrc=r=48000:cl=stereo" \
		-map 0:v -map 1:a $ENC $o
	echo "file '$o'" >> listS.txt
}

# Act 1: the silence, the station (slow)
take menu 9.8 5.5 0.6
card s1 3.2
take corridor 1.2 4.2 0.4
take radio 1.5 4.2 0.4
card s2 3.0
take cam01 2.0 3.0 0.3
take grid 1.0 3.6 0.3
take board 1.5 3.6 0.3
glitch 0.1
# Act 2: Hellem, the city
card s3 2.8
take hellem 2.2 4.0
take cam02 2.0 3.0
take valve 4.2 3.0
take robot 3.0 3.0
glitch 0.1
# Act 3: the cameras that see ahead (faster)
card s4 3.0
take anomaly 1.8 3.2
take street 1.2 2.6
take aurora_fire 1.5 2.2
take timeline 1.5 2.0
glitch 0.1
# Act 4: the descent (fast)
take cut 15.0 2.4
take place 1.8 1.8
take lab 2.5 2.2
take scar 3.4 1.6
take riser 1.0 1.4
take eye 1.5 1.8
take amp 1.5 1.6
glitch 0.12
card s5 2.4
take noar 1.2 3.4
black 1.0
card s6 2.2
take eco 4.0 3.6
glitch 0.12
card end 5.0
$FF -loglevel error -y -f concat -safe 0 -i listS.txt -c copy bodyS.mp4
dur=$($FF -i bodyS.mp4 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')

# Where things fall: a boom on every glitch and card; the pulse from act 3 to the silence.
boom_at=(); act3=""; silent=""
t=0
for f in $(sed "s/file '\(.*\)'/\1/" listS.txt); do
	len=$($FF -i $f 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
	if (( len < 0.2 )); then boom_at+=($t); fi
	[[ -z $act3 && $f == $(printf "segS/%02d.mp4" 16) ]] && act3=$t   # card s4: act 3 opens
	if (( len > 0.95 && len < 1.05 )); then silent=$t; fi   # the black
	t=$(echo "$t + $len" | bc)
done
title_at=$(echo "$dur - 5.0" | bc)
expr=""
for g in $boom_at $title_at; do
	expr+="+0.9*sin(2*PI*45*(t-$g))*exp(-3*(t-$g))*gte(t\\,$g)"
done
# The pulse: a low double beat whose rate climbs from 0.9 to 2.2 per second, cut at the silence.
pulse=""
p=$act3
while (( p < silent - 0.3 )); do
	frac=$(echo "($p - $act3) / ($silent - $act3)" | bc -l)
	gap=$(echo "1.1 - 0.65 * $frac" | bc -l)
	for q in $p $(echo "$p + 0.18" | bc -l); do
		pulse+="+0.55*sin(2*PI*55*(t-$q))*exp(-9*(t-$q))*gte(t\\,$q)"
	done
	p=$(echo "$p + $gap" | bc -l)
done
# The bed goes quiet for the black and comes back under the last words.
bedvol="if(between(t\\,$silent\\,$(echo "$silent + 1.0" | bc))\\,0.05\\,1)"
$FF -loglevel error -y -i bodyS.mp4 \
	-f lavfi -t $dur -i "anoisesrc=color=brown:amplitude=0.5:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49.7:sample_rate=48000" \
	-f lavfi -t $dur -i "aevalsrc=0${expr}:s=48000:d=$dur" \
	-f lavfi -t $dur -i "aevalsrc=0${pulse}:s=48000:d=$dur" \
	-filter_complex "[1:a]lowpass=f=160,volume=0.22[n];[2:a]volume=0.1[s1];[3:a]volume=0.1[s2];[n][s1][s2]amix=inputs=3:normalize=0,volume='$bedvol':eval=frame[drone];[4:a]lowpass=f=120,volume=0.9[b];[5:a]lowpass=f=140,volume=0.8[p];[drone][b][p]amix=inputs=3:normalize=0,aformat=channel_layouts=stereo,afade=t=in:d=2,afade=t=out:st=$(echo "$dur - 2" | bc):d=2[bed];[0:a][bed]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
	-map 0:v -map "[a]" -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 192k "$HOME/Downloads/DEAD_AIR_trailer.mp4"
ls -la "$HOME/Downloads/DEAD_AIR_trailer.mp4"
echo "duration $dur"
