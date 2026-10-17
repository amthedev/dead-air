extends GutTest
## Dead time, measured (dev/dead_time.gd): nights played with their winning intents at 60 frames a
## second, the clock hurrying by itself (ClockPacer). Before it, night 2 after the choice was ~6 real
## minutes holding [T] (~75 without); the bounds here keep each night near a minute, every timed event
## comes at the clock's own pace and the night still ends as it did.

const Nights := preload("res://dev/dead_time_nights.gd")


func _check(night: String, outcome: String, most_dead: float) -> void:
	var r: Dictionary = Nights.run(night, Nights.AFTER)
	assert_eq(r["outcome"], outcome, "%s ends as the scenario says" % night)
	assert_lt(float(r["dead"]), most_dead, "%s: real seconds with nothing to do" % night)
	assert_lt(float(r["longest"]), 40.0, "%s: no stretch of nothing longer than this" % night)
	assert_eq(int(r["hurried_beats"]), 0, "%s: no timed event comes hurried (%s)" % [night, r["hurried_ids"]])
	assert_eq(int(r["jumped"]), 0, "%s: none is run past" % night)


func test_night_2_after_the_choice() -> void:
	_check("m02", "isolado", 120.0)


func test_night_4_after_the_tape_is_home() -> void:
	_check("m04", "fita", 60.0)


func test_night_5_between_the_claims() -> void:
	_check("m05", "silencio_real", 150.0)


## Night five end to end with a weak week behind it (R3c/R4 reviews): Hellem gone, nothing kept,
## Teo lost. Tonight's own evidence (Teo live, the drawer, the new K tape) still takes it down far
## enough for the Silence; the night never stands still for long on the way.
const WEAK := {
	"m01": {"outcome": "silencio", "trust": 40, "recorder": false},
	"m02": {"outcome": "ignorado", "trust": 45, "teo_heard": 0, "tape_k": false},
	"m03": {"outcome": "perdidos", "trust": 45, "drawer_214": false, "montage": false},
	"m04": {"outcome": "cego", "trust": 40, "robot_lost": false, "hellem_left": true, "confessed": false, "video": false, "tape_home": false, "scar": true},
}   # (she cut door K-49 on night four before she left: without that, and her gone, the shaft stays welded)


func _weak_silence_plan() -> Array:
	return [
		{"at": "03:03", "do": Nights._intents([{"type": "signal.observe", "id": "F2"}, {"type": "power.k_tie", "on": false}, {"type": "act", "id": "cut_riser"},
			{"type": "robot.interact", "target": "lab_breaker"}])},
		{"ready": func(sim: Simulation) -> bool: return not sim.power.breaker_ok and sim.power.lockout_left <= 0.0,
			"do": Nights._intents([{"type": "power.reset_breaker"}])},
		{"ready": func(sim: Simulation) -> bool: return str(sim.world.flag("claim.E3")) == "open",
			"do": Nights._intents([{"type": "debate.counter", "claim": "E3", "evidence": "F2"}])},
		{"at": "03:46", "do": Nights._intents([{"type": "power.switch", "load": "cam02", "on": false}, {"type": "power.switch", "load": "tape_deck", "on": true},
			{"type": "tape.play", "tape": "k_loop_d7"}])},
		{"ready": func(sim: Simulation) -> bool: return str(sim.world.flag("claim.E5")) == "open" and sim.signals.is_discovered("F3"),
			"do": Nights._intents([{"type": "debate.counter", "claim": "E5", "evidence": "F3"}])},
	]


func test_night_5_weak_week_still_reaches_the_silence() -> void:
	var r: Dictionary = Nights.run("m05", Nights.AFTER, WEAK, _weak_silence_plan())
	print("dead_time m05 weak silence: ", r)
	assert_eq(r["outcome"], "silencio_real")
	assert_lt(float(r["longest"]), 60.0, "no long stretch of nothing")


func test_night_5_cuts_without_the_debate_end_held() -> void:
	var plan := [{"at": "03:00", "do": Nights._intents([{"type": "power.k_tie", "on": false}, {"type": "act", "id": "cut_riser"},
		{"type": "robot.interact", "target": "lab_breaker"}])},
		{"ready": func(sim: Simulation) -> bool: return not sim.power.breaker_ok and sim.power.lockout_left <= 0.0,
			"do": Nights._intents([{"type": "power.reset_breaker"}])}]
	var r: Dictionary = Nights.run("m05", Nights.AFTER, WEAK, plan)
	print("dead_time m05 weak cuts only: ", r)
	assert_eq(r["outcome"], "operador")
	assert_lt(float(r["longest"]), 60.0)


func test_night_5_doing_nothing_ends_the_operator() -> void:
	var r: Dictionary = Nights.run("m05", Nights.AFTER, WEAK, [{"at": "02:41", "do": Nights._intents([])}])
	print("dead_time m05 weak idle: ", r)
	assert_eq(r["outcome"], "operador")
