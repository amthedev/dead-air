#!/bin/zsh
# Runs a command that opens a Godot window only while fewer than 2 Godot windows are open on the
# whole Mac, counting every session's (Allan, 13/10: more windows run his 16 GB Mac out of memory).
# Headless Godot runs don't count and don't need this.
#   tools/godot_slot.sh $GODOT --path . res://dev/capture.tscn -- ...
#   tools/godot_slot.sh timeout 900 $GODOT --path . --write-movie ... (any wrapper works)
#   tools/godot_slot.sh --count     prints how many windows are open now
# GODOT_WINDOWS=1 tools/godot_slot.sh ... waits for a lower limit.
MAX=${GODOT_WINDOWS:-2}
LOCK=/Users/allanmatheus/jogo/dev/out/.godot_slot.lock

windows() {
	ps -axww -o args= | awk '$1 ~ /Godot\.app\/Contents\/MacOS\/Godot$/ && $0 !~ /--headless/' | wc -l | tr -d ' '
}

if [[ $1 == --count ]]; then windows; exit 0; fi
mkdir -p ${LOCK:h}
# One launcher at a time looks at the count, so two waiting sessions can't both take the last slot.
until mkdir $LOCK 2>/dev/null; do
	# a lock left by a launcher that died: older than 60 s
	if [[ -n $(find $LOCK -maxdepth 0 -mmin +1 2>/dev/null) ]]; then rmdir $LOCK 2>/dev/null; fi
	sleep 1
done
trap 'rmdir $LOCK 2>/dev/null' EXIT
while (( $(windows) >= MAX )); do sleep 3; done
before=$(windows)
"$@" &
pid=$!
# hold the lock until the new window shows in the process list (a wrapper starts Godot a moment
# later), or the command ends, or 5 s pass
for i in {1..20}; do
	(( $(windows) > before )) && break
	ps -p $pid >/dev/null || break
	sleep 0.25
done
rmdir $LOCK 2>/dev/null
trap - EXIT
wait $pid
