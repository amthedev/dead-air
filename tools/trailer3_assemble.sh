#!/bin/zsh
# The 60-second gameplay trailer (16/10): first-person play between the story's cinema takes, the
# game's own sound under everything (no voices), cards between the acts, a low drone and a sub-boom
# on every card. Takes come from tools/trailer3_record.sh, slowed back to real time by
# tools/trailer_speed.sh (<take>.mov). Writes ~/Downloads/DEAD_AIR_trailer_gameplay_60s.mp4 and the
# uncut gameplay reel ~/Downloads/DEAD_AIR_gameplay.mp4.
set -e
cd /Users/allanmatheus/jogo/dev/out/trailer3
FF=/opt/homebrew/bin/ffmpeg
for f in *.avi(N); do [[ -f ${f:r}.mov && ${f:r}.mov -nt $f ]] || ../../../tools/trailer_speed.sh $f 2 & done
wait
mkdir -p seg
rm -f seg/*.mp4(N) list.txt
n=0
ENC=(-c:v libx264 -preset medium -crf 16 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2)
# take <file> <start> <seconds> [fade]: a cut, dipped at both ends
take() {
	n=$((n+1)); local o=$(printf "seg/%02d.mp4" $n)
	local d=$3; local f=${4:-0.07}; local out=$(echo "$d - $f" | bc)
	$FF -loglevel error -y -ss $2 -t $d -i $1.mov \
		-vf "scale=1920:1080:flags=lanczos,fps=30,format=yuv420p,fade=t=in:st=0:d=$f,fade=t=out:st=$out:d=$f" \
		-af "aresample=48000,aformat=channel_layouts=stereo,afade=t=in:st=0:d=$f,afade=t=out:st=$out:d=$f" $ENC $o
	echo "file '$o'" >> list.txt
}
# glitch <seconds>: a flash of tape noise with a crack of static
glitch() {
	n=$((n+1)); local o=$(printf "seg/%02d.mp4" $n)
	$FF -loglevel error -y -f lavfi -t $1 -i "nullsrc=s=480x270:r=30,geq=lum='random(1)*190':cb=128:cr=128" \
		-f lavfi -t $1 -i "anoisesrc=color=white:amplitude=0.45:sample_rate=48000" \
		-filter_complex "[0:v]scale=1920:1080:flags=neighbor,format=yuv420p[v];[1:a]highpass=f=700,lowpass=f=6000,aformat=channel_layouts=stereo[a]" \
		-map "[v]" -map "[a]" $ENC $o
	echo "file '$o'" >> list.txt
}
# card <png> <seconds>: the words fade up out of black
card() {
	n=$((n+1)); local o=$(printf "seg/%02d.mp4" $n)
	local d=$2; local out=$(echo "$d - 0.3" | bc)
	$FF -loglevel error -y -loop 1 -t $d -i cards/$1.png -f lavfi -t $d -i "anullsrc=r=48000:cl=stereo" \
		-filter_complex "[0:v]scale=1920:1080,fps=30,format=yuv420p,fade=t=in:st=0.05:d=0.3,fade=t=out:st=$out:d=0.3[v]" \
		-map "[v]" -map 1:a $ENC $o
	echo "file '$o'" >> list.txt
}

source ../../../tools/trailer3_cut.sh   # the edit: take/glitch/card lines

$FF -loglevel error -y -f concat -safe 0 -i list.txt -c copy body.mp4
dur=$($FF -i body.mp4 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
# A sub-boom at every glitch (the cuts between acts) and a long one under the title.
boom_at=()
t=0
for f in $(sed "s/file '\(.*\)'/\1/" list.txt); do
	len=$($FF -i $f 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
	if (( len < 0.2 )); then boom_at+=($t); fi
	t=$(echo "$t + $len" | bc)
done
boom_at+=($(echo "$dur - 3.0" | bc))
expr=""
for g in $boom_at; do
	expr+="+0.9*sin(2*PI*45*(t-$g))*exp(-3*(t-$g))*gte(t\\,$g)"
done
# The game is the soundtrack: the drone bed stays low under it.
$FF -loglevel error -y -i body.mp4 \
	-f lavfi -t $dur -i "anoisesrc=color=brown:amplitude=0.5:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49:sample_rate=48000" \
	-f lavfi -t $dur -i "sine=frequency=49.7:sample_rate=48000" \
	-f lavfi -t $dur -i "aevalsrc=0${expr}:s=48000:d=$dur" \
	-filter_complex "[1:a]lowpass=f=160,volume=0.14[n];[2:a]volume=0.07[s1];[3:a]volume=0.07[s2];[4:a]lowpass=f=120,volume=0.9[b];[n][s1][s2][b]amix=inputs=4:normalize=0,aformat=channel_layouts=stereo,afade=t=in:d=1.0,afade=t=out:st=$(echo "$dur - 1.5" | bc):d=1.5[bed];[0:a]volume=1.6[g];[g][bed]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
	-map 0:v -map "[a]" -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 192k "$HOME/Downloads/DEAD_AIR_trailer_gameplay_60s.mp4"
echo "trailer $dur s"

# The gameplay reel: the first-person takes nearly whole, back to back.
rm -f reel.txt
for g in g_radio g_power g_walk g_robot g_valve; do
	o=seg/reel_$g.mp4
	len=$($FF -i $g.mov 2>&1 | sed -n 's/.*Duration: \([0-9:.]*\).*/\1/p' | awk -F: '{print $1*3600+$2*60+$3}')
	d=$(echo "$len - 1.0" | bc)
	$FF -loglevel error -y -ss 0.8 -t $d -i $g.mov \
		-vf "fps=30,format=yuv420p,fade=t=in:st=0:d=0.25,fade=t=out:st=$(echo "$d - 0.25" | bc):d=0.25" \
		-af "aresample=48000,aformat=channel_layouts=stereo,volume=1.6,afade=t=in:st=0:d=0.2,afade=t=out:st=$(echo "$d - 0.25" | bc):d=0.25" $ENC $o
	echo "file '$o'" >> reel.txt
done
$FF -loglevel error -y -f concat -safe 0 -i reel.txt -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -movflags +faststart -c:a aac -b:a 192k -af alimiter=limit=0.95 "$HOME/Downloads/DEAD_AIR_gameplay.mp4"
ls -la "$HOME/Downloads/DEAD_AIR_trailer_gameplay_60s.mp4" "$HOME/Downloads/DEAD_AIR_gameplay.mp4"
