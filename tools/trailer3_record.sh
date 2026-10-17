#!/bin/zsh
# Usage: tools/trailer3_record.sh [take ...]   (all takes when none given)
# The gameplay trailer (16/10): first-person takes played by dev/trailer_play.gd (plans in
# dev/trailer_plans/) and cinema takes from dev/trailer.gd, all recorded at twice the speed
# (half the frames; tools/trailer_speed.sh slows them back down), two Godot windows at a time
# through tools/godot_slot.sh. Then tools/trailer3_assemble.sh.
cd /Users/allanmatheus/jogo
OUT=dev/out/trailer3
Q=$OUT/queue
mkdir -p $OUT $Q
rm -f $Q/*.sh(N)
T=res://dev/trailer.tscn
MOVIE="--write-movie $OUT/NAME.avi --fixed-fps 30 --resolution 1920x1080"
AMP='{"type":"power.switch","load":"lights","on":false};{"type":"power.switch","load":"board","on":false};{"type":"power.switch","load":"recorder","on":false};{"type":"power.switch","load":"cam01","on":false};{"type":"power.switch","load":"cam03","on":false};{"type":"power.switch","load":"tape_deck","on":false};{"type":"power.switch","load":"robot_charger","on":false};{"type":"power.switch","load":"amplifier","on":true}'
NOAR_A='{"type":"signal.observe","id":"F2"};{"type":"power.switch","load":"cam02","on":false};{"type":"power.switch","load":"tape_deck","on":true}'
NOAR_C='{"type":"debate.counter","claim":"E1","evidence":"F5"};{"type":"debate.counter","claim":"E2","evidence":"F6"};{"type":"debate.counter","claim":"E3","evidence":"F2"};'$AMP';{"type":"act","id":"broadcast"}'
REP='{"type":"robot.at","x":-8.4,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-115};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-16,"z":-125.5}'

# take <name> <godot args...>
take() {
	local name=$1; shift
	local args=""
	for a in "$@"; do args+=" ${(q)a}"; done
	print -r -- "tools/godot_slot.sh \$GODOT --path . ${MOVIE//NAME/$name}$args 2>&1 | grep -E 'SCRIPT ERROR|Parse Error|trailer_play' | head -3; echo '== $name' \$(ls -la $OUT/$name.avi 2>/dev/null | awk '{print \$5}')" > $Q/$name.sh
}
play() {   # play <name> <args...>: a gameplay take, plan dev/trailer_plans/<name>.txt
	local name=$1; shift
	take $name --script res://dev/trailer_play.gd -- --plan=dev/trailer_plans/$name.txt --speed=2 "$@"
}
shot() {   # shot <name> <shot> <args...>: a cinema take
	local name=$1 s=$2; shift 2
	take $name $T -- --shot=$s --speed=2 --mute-voices "$@"
}

all=(menu g_radio g_power g_walk g_robot g_valve anomaly board hellem port street timeline cut scar lab eye amp noar eco)
want=(${@:-$all})
for n in $want; do
	case $n in
		menu) play menu --scene=res://scenes/main_menu.tscn --backdrop ;;
		g_radio) play g_radio --mission=m01 --advance=1500 --view=0,0,-5.6,0,-4 ;;
		g_power) play g_power --place=-9.3,3.6,90 ;;
		g_walk) play g_walk '--intents={"type":"power.switch","load":"lights","on":false}' --view=-11.2,0,0.2,-90,-3 ;;
		g_robot) play g_robot --mission=m01 --robot=0,-24,0,1 --view=9.4,0,3.8,-90,-8 ;;
		g_valve) play g_valve --mission=m01 --robot=0.2,-33.6,90,1 --view=9.4,0,3.8,-90,-8 ;;
		anomaly|board) shot $n $n ;;
		hellem) shot hellem hellem --mission=m02 --hellem=sit:y/Sit_and_Drink ;;
		port) shot port port --mission=m01 --robot=22.0,-40.2,0,1 --focus=robot --robotdo=interact --lean=robot ;;
		street) shot street street --mission=m03 --flag=teo.located --advance=1574 --focus=cameras --zoom=0 ;;
		timeline) shot timeline timeline --mission=m03 --flag=teo.located --advance=1600 --focus=timeline '--intents={"type":"signal.observe","id":"R1"};{"type":"signal.observe","id":"R2"};{"type":"signal.observe","id":"R3"};{"type":"signal.observe","id":"R4"};{"type":"signal.observe","id":"R5"};{"type":"timeline.move","thread":"aurora","clip":"R2","step":0,"swap":true};{"type":"timeline.move","thread":"aurora","clip":"R3","step":0,"swap":true}' ;;
		cut) shot cut cut --mission=m04 '--intents={"type":"mara.task","task":"cut_k49"}' --cam=-7.6,1.75,-4.9,-10.8,1.15,-3.3 ;;
		scar) shot scar scar --mission=m04 --flag=hellem.scar --hellem=stand:Idle --advance=12 --cam=0.55,1.6,-2.5,1.69,1.45,-4.0,9 ;;
		lab) shot lab lab --mission=m04 --flag=k.antenna,k49.open --robot=-16,-124.6,0,1,-2.97 --focus=robot "--intents=$REP;{\"type\":\"robot.interact\",\"target\":\"lab_projector\"}" --lean=robot ;;
		eye) shot eye eye --mission=m05 --advance=300 --focus=cameras --zoom=2 ;;
		amp) shot amp amp --mission=m05 "--intents=$AMP" --flag=broadcast.on --cam=0.9,1.45,-6.4,1.3,0.85,-8.1,28 --dolly=0.1,0,0.3 ;;
		noar) shot noar noar --mission=m05 --advance=1260 "--intents=$NOAR_A" --advance=360 '--intents={"type":"tape.play","tape":"k_loop_d7"}' --advance=2520 "--intents=$NOAR_C" --advance=20 --focus=radio ;;
		eco) shot eco eco ;;
	esac
done
[[ -n $DRY ]] && exit 0
ls $Q/*.sh(N) | xargs -P 2 -n 1 zsh
echo "== done"
