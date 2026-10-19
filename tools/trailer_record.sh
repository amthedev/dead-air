#!/bin/zsh
# Usage: tools/trailer_record.sh [-j jobs] [take ...]   (all takes when none given)
# Records the trailer takes with Godot's Movie Maker into dev/out/trailer2, several at once (each
# take is its own Godot window; the Movie Maker renders at a fixed 30 fps whatever the wall clock
# does, so takes running side by side come out the same). Then tools/trailer_assemble.sh.
cd /Users/allanmatheus/jogo
JOBS=2   # two Godot windows at a time: more runs the Mac out of memory (Allan)
if [[ $1 == -j ]]; then JOBS=$2; shift 2; fi
OUT=dev/out/trailer2
Q=$OUT/queue
mkdir -p $OUT $Q
rm -f $Q/*.sh(N)
T=res://dev/trailer.tscn
REP='{"type":"robot.at","x":-8.4,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-115};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-16,"z":-125.5}'
NOAR_A='{"type":"signal.observe","id":"F2"};{"type":"power.switch","load":"cam02","on":false};{"type":"power.switch","load":"tape_deck","on":true}'
NOAR_C='{"type":"debate.counter","claim":"E1","evidence":"F5"};{"type":"debate.counter","claim":"E2","evidence":"F6"};{"type":"debate.counter","claim":"E3","evidence":"F2"};{"type":"power.switch","load":"lights","on":false};{"type":"power.switch","load":"board","on":false};{"type":"power.switch","load":"recorder","on":false};{"type":"power.switch","load":"cam01","on":false};{"type":"power.switch","load":"cam03","on":false};{"type":"power.switch","load":"tape_deck","on":false};{"type":"power.switch","load":"robot_charger","on":false};{"type":"power.switch","load":"amplifier","on":true};{"type":"act","id":"broadcast"}'
AMP='{"type":"power.switch","load":"lights","on":false};{"type":"power.switch","load":"board","on":false};{"type":"power.switch","load":"recorder","on":false};{"type":"power.switch","load":"cam01","on":false};{"type":"power.switch","load":"cam03","on":false};{"type":"power.switch","load":"tape_deck","on":false};{"type":"power.switch","load":"robot_charger","on":false};{"type":"power.switch","load":"amplifier","on":true}'
TIMELINE='{"type":"signal.observe","id":"R1"};{"type":"signal.observe","id":"R2"};{"type":"signal.observe","id":"R3"};{"type":"signal.observe","id":"R4"};{"type":"signal.observe","id":"R5"};{"type":"timeline.move","thread":"aurora","clip":"R2","step":0,"swap":true};{"type":"timeline.move","thread":"aurora","clip":"R3","step":0,"swap":true}'

# take <name> <godot args...>: one queued job
take() {
	local name=$1; shift
	local args=""
	for a in "$@"; do args+=" ${(q)a}"; done
	print -r -- "\$GODOT --path . --write-movie $OUT/$name.avi --fixed-fps 30 --resolution 1920x1080$args 2>&1 | grep -E 'SCRIPT ERROR|Parse Error' | head -3; echo '== $name' \$(ls -la $OUT/$name.avi 2>/dev/null | awk '{print \$5}')" > $Q/$name.sh
}

all=(menu corridor radio cam01 cam02 anomaly board grid hellem valve port robot place street aurora_fire aurora_door timeline cut scar lab eye riser amp noar eco)
want=(${@:-$all})
for n in $want; do
	case $n in
		menu) take menu --quit-after 540 res://scenes/main_menu.tscn -- --backdrop ;;
		corridor|radio|anomaly|board|robot|eco|grid) take $n $T -- --shot=$n ;;
		hellem) take hellem $T -- --shot=hellem --mission=m02 --hellem=sit:y/Sit_and_Drink ;;
		cam01) take cam01 $T -- --shot=cam01 --mission=m01 --advance=1500 --focus=cameras --zoom=0 ;;
		cam02) take cam02 $T -- --shot=cam02 --mission=m01 --advance=1500 --focus=cameras --zoom=1 ;;
		valve) take valve $T -- --shot=valve --mission=m01 --robot=0.2,-33.6,90,1 --focus=robot --robotdo=interact --lean=robot ;;
		junction) take junction $T -- --shot=junction --mission=m01 --robot=12.0,-40.2,0,1 --focus=robot --robotdo=interact --lean=robot ;;
		port) take port $T -- --shot=port --mission=m01 --robot=22.0,-40.2,0,1 --focus=robot --robotdo=interact --lean=robot ;;
		place) take place $T -- --shot=place --mission=m04 --flag=k.antenna,k49.open --robot=-8.4,-40.0,0,1,-2.97 --robotdo=repeater --cam=0.95,-6.35,-33.6,0.15,-6.8,-32.2,48 --fill=0.7,-5.9,-33.2,1.6 --dolly=-0.2,0.05,0.15 ;;
		street) take street $T -- --shot=street --mission=m03 --flag=teo.located --advance=1574 --focus=cameras --zoom=0 ;;
		aurora_fire) take aurora_fire --quit-after 180 res://dev/set_view.tscn -- --set=aurora --frame=R4 --color=1 --cam=4.5,3.2,-3.5 --at=0,3.0,-12.5 ;;
		aurora_door) take aurora_door --quit-after 180 res://dev/set_view.tscn -- --set=aurora --frame=R2 --color=1 --cam=5.0,1.9,-3.0 --at=1.7,1.0,-8.8 ;;
		timeline) take timeline $T -- --shot=timeline --mission=m03 --flag=teo.located --advance=1600 --focus=timeline "--intents=$TIMELINE" ;;
		cut) take cut $T -- --shot=cut --mission=m04 --flag=k49.found --hellemat=k49 '--intents={"type":"mara.task","task":"cut_k49"}' --cam=-7.6,1.75,-4.9,-10.8,1.15,-3.3 ;;
		scar) take scar $T -- --shot=scar --mission=m04 --flag=hellem.scar --hellem=stand:Idle --advance=12 --cam=0.55,1.6,-2.5,1.69,1.45,-4.0,9 ;;
		lab) take lab $T -- --shot=lab --mission=m04 --flag=k.antenna,k49.open --robot=-16,-124.6,0,1,-2.97 --focus=robot "--intents=$REP;{\"type\":\"robot.interact\",\"target\":\"lab_projector\"}" --lean=robot ;;
		eye) take eye $T -- --shot=eye --mission=m05 --advance=300 --focus=cameras --zoom=2 ;;
		riser) take riser $T -- --shot=riser --mission=m05 --flag=k49.open,k.cut.riser --cam=-8.3,1.55,-2.9,-11.6,1.3,-3.2,22 --dolly=0,0,0.25 ;;
		amp) take amp $T -- --shot=amp --mission=m05 "--intents=$AMP" --flag=broadcast.on --cam=0.9,1.45,-6.4,1.3,0.85,-8.1,28 --dolly=0.1,0,0.3 ;;
		noar) take noar $T -- --shot=noar --mission=m05 --advance=1260 "--intents=$NOAR_A" --advance=360 '--intents={"type":"tape.play","tape":"k_loop_d7"}' --advance=2520 "--intents=$NOAR_C" --advance=20 --focus=radio ;;
	esac
done
[[ -n $DRY ]] && exit 0
ls $Q/*.sh(N) | xargs -P $JOBS -n 1 zsh
echo "== done"
