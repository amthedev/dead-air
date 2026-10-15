extends SceneTree
## Dead time per night: real seconds in which the night has nothing left for the player before its
## next beat (mission.json "idle_when", ClockPacer.idle) and no line is on screen, played headless at
## 60 frames a second with the winning intent sequences of tests/scenarios/, a line holding the
## screen LINE_S real seconds. Three ways to play it:
##   before_no_t    the clock as it was before ClockPacer (walks 4x, chapter 1's skip to the Eco, the
##                  12x after the Eco) and a player who never holds [T];
##   before_hold_t  the same, holding [T] (12x) through every dead stretch, pressed again after
##                  each line (as playtests 02/03 did);
##   after          ClockPacer, nobody holding [T].
##
##   $GODOT --headless --path . --script res://dev/dead_time.gd [-- --night=m02]
## Prints one table; the plans are in dev/dead_time_nights.gd, also run by
## tests/scenarios/test_dead_time.gd.

const Nights := preload("res://dev/dead_time_nights.gd")


func _initialize() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--night="):
			only = arg.trim_prefix("--night=")
	print("night  mode           dead(s)  longest(s)  after-Eco(s)  night(s)  hurried  jumped  outcome")
	for night in Nights.NIGHTS:
		if only != "" and night != only:
			continue
		for mode in [Nights.BEFORE_NO_T, Nights.BEFORE_HOLD_T, Nights.AFTER]:
			var r: Dictionary = Nights.run(night, mode)
			print("%s    %-13s  %7.1f  %10.1f  %12.1f  %8.1f  %7d  %6d  %s" % [night, Nights.MODE_NAMES[mode], r["dead"],
				r["longest"], r["after_eco"], r["real"], r["hurried_beats"], r["jumped"], r["outcome"]])
			if mode == Nights.AFTER and not (r["hurried_ids"] as Array).is_empty():
				print("       timed events at 2x or more: %s" % [r["hurried_ids"]])
	quit(0)
