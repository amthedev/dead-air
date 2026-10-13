#!/bin/zsh
# Usage: tools/trailer_record.sh [take ...]  (all takes when none given; each opens a Godot window)
# Records the trailer takes with Godot's Movie Maker into dev/out/trailer2 (then tools/trailer_assemble.sh).
cd /Users/allanmatheus/jogo
OUT=dev/out/trailer2
mkdir -p $OUT
take() {
	local name=$1; shift
	echo "== $name"
	$GODOT --path . --write-movie $OUT/$name.avi --fixed-fps 30 --resolution 1920x1080 "$@" 2>&1 | grep -E "SCRIPT ERROR|Parse Error" | head -5
	ls -la $OUT/$name.avi 2>/dev/null | awk '{print $5, $9}'
}
T=res://dev/trailer.tscn
all=(menu corridor radio anomaly grid hellem robot street teo timeline cut riser scar lab eye amp noar eco)
want=(${@:-$all})
for n in $want; do
	case $n in
		menu) take menu --quit-after 690 res://scenes/main_menu.tscn -- --backdrop ;;
		corridor|radio|anomaly|robot|eco) take $n $T -- --shot=$n ;;
		grid) take grid $T -- --shot=grid ;;
		hellem) take hellem $T -- --shot=hellem --mission=m02 --hellem=sit:y/Sit_and_Drink ;;
		street) take street $T -- --shot=street --mission=m03 --flag=teo.located --advance=1574 --focus=cameras --zoom=0 ;;
		timeline) take timeline $T -- --shot=timeline --mission=m03 --flag=teo.located --advance=1600 --focus=timeline '--intents={"type":"signal.observe","id":"R1"};{"type":"signal.observe","id":"R2"};{"type":"signal.observe","id":"R3"};{"type":"signal.observe","id":"R4"};{"type":"signal.observe","id":"R5"};{"type":"timeline.move","thread":"aurora","clip":"R2","step":0,"swap":true};{"type":"timeline.move","thread":"aurora","clip":"R3","step":0,"swap":true}' ;;
		cut) take cut $T -- --shot=cut --mission=m04 '--intents={"type":"mara.task","task":"cut_k49"}' --cam=-7.6,1.75,-4.9,-10.8,1.15,-3.3 ;;
		scar) take scar $T -- --shot=scar --mission=m04 --flag=hellem.scar --hellem=stand:Idle --advance=12 --cam=0.55,1.6,-2.5,1.69,1.45,-4.0,9 ;;
		lab) take lab $T -- --shot=lab --mission=m04 --flag=k.antenna,k49.open --robot=-16,-124.6,0,1,-2.97 --focus=robot '--intents={"type":"robot.at","x":-8.4,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-115};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-16,"z":-125.5};{"type":"robot.interact","target":"lab_projector"}' ;;
		teo) take teo --quit-after 210 res://dev/set_view.tscn -- --set=aurora --frame=R2 --cam=5.0,1.9,-3.0 --at=1.7,1.0,-8.8 ;;
		amp) take amp $T -- --shot=amp --mission=m05 '--intents={"type":"power.switch","load":"lights","on":false};{"type":"power.switch","load":"board","on":false};{"type":"power.switch","load":"recorder","on":false};{"type":"power.switch","load":"cam01","on":false};{"type":"power.switch","load":"cam03","on":false};{"type":"power.switch","load":"tape_deck","on":false};{"type":"power.switch","load":"robot_charger","on":false};{"type":"power.switch","load":"amplifier","on":true}' --flag=broadcast.on --cam=0.9,1.45,-6.4,1.3,0.85,-8.1,28 ;;
		riser) take riser $T -- --shot=riser --mission=m05 --flag=k49.open,k.cut.riser --cam=-8.3,1.55,-2.9,-11.6,1.3,-3.2,22 ;;
		eye) take eye $T -- --shot=eye --mission=m05 --advance=300 --focus=cameras --zoom=2 ;;
		breaker) take breaker $T -- --shot=breaker --mission=m05 --flag=k.antenna,k.cut.lab --robot=-13.0,-125.6,-90,1,-3 --focus=robot --advance=8 '--intents={"type":"robot.at","x":-8.4,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-85};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-38,"z":-115};{"type":"robot.drop_repeater"};{"type":"robot.at","x":-16,"z":-125.5}' ;;
		noar) take noar $T -- --shot=noar --mission=m05 --advance=1260 '--intents={"type":"signal.observe","id":"F2"};{"type":"power.switch","load":"cam02","on":false};{"type":"power.switch","load":"tape_deck","on":true}' --advance=360 '--intents={"type":"tape.play","tape":"k_loop_d7"}' --advance=2520 '--intents={"type":"debate.counter","claim":"E1","evidence":"F5"};{"type":"debate.counter","claim":"E2","evidence":"F6"};{"type":"debate.counter","claim":"E3","evidence":"F2"};{"type":"power.switch","load":"lights","on":false};{"type":"power.switch","load":"board","on":false};{"type":"power.switch","load":"recorder","on":false};{"type":"power.switch","load":"cam01","on":false};{"type":"power.switch","load":"cam03","on":false};{"type":"power.switch","load":"tape_deck","on":false};{"type":"power.switch","load":"robot_charger","on":false};{"type":"power.switch","load":"amplifier","on":true};{"type":"act","id":"broadcast"}' --advance=20 --focus=radio ;;
	esac
done
echo "== done"
