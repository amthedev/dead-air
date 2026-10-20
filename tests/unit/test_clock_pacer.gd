extends GutTest
## The clock hurrying by itself through dead time (scripts/sim/clock_pacer.gd, mission.json
## "idle_when"): it starts only when the night has nothing left for the player, stops on any beat,
## lands on every timed event at the clock's own pace and never runs past one.

const DT := 1.0 / 60.0

var sim: Simulation
var pacer: ClockPacer
var lines: Array[String] = []
## The pace of the frame in which each line was asked for.
var line_pace: Array[float] = []
var _frame_pace: float = 1.0


func _night(id: String) -> void:
	sim = Simulation.create(id)
	pacer = ClockPacer.new()
	pacer.watch(sim)
	lines.clear()
	line_pace.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void:
		lines.append(key)
		line_pace.append(_frame_pace))


## `seconds` of real frames, as the Sim autoload runs them (nobody holding [T], no line on screen
## unless `held`).
func _frames(seconds: float, held: bool = false) -> void:
	var t := 0.0
	while t < seconds and not sim.ended:
		pacer.update(DT, sim, held)
		_frame_pace = pacer.pace
		pacer.advance(sim, DT * sim.clock.scale * pacer.pace)
		t += DT


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func after_each() -> void:
	Sim.presenting = false
	Sim.stop()


func test_every_night_says_when_it_is_idle_and_none_starts_idle() -> void:
	for id in ["m01", "m02", "m03", "m04", "m05"]:
		var s := Simulation.create(id)
		assert_true(s.mission_data().get("idle_when") is Dictionary, "%s: mission.json idle_when" % id)
		assert_false(ClockPacer.idle(s), "%s: there is always something to do at the start" % id)


func test_no_hurry_while_there_is_something_to_do() -> void:
	_night("m02")
	_until("01:35")
	_frames(10.0)
	assert_eq(pacer.pace, 1.0, "line K still to find and decide")
	assert_false(pacer.hurrying())


func test_hurry_starts_after_a_quiet_moment_once_nothing_is_left() -> void:
	_night("m02")
	_until("01:35")
	sim.apply({"type": "power.k_tie", "on": false})   # S-49 open: line K isolated, the choice is made
	sim.advance(1.0)   # Hellem's line about it
	assert_true(ClockPacer.idle(sim))
	_frames(ClockPacer.GRACE - 0.5)
	assert_eq(pacer.pace, 1.0, "a moment to take in what just happened")
	_frames(3.0)
	assert_true(pacer.hurrying(), "then the clock hurries by itself")
	assert_lte(pacer.pace, ClockPacer.MAX_PACE)


func test_a_line_on_screen_holds_it() -> void:
	_night("m02")
	sim.world.set_flag("k.cut", true)
	_frames(10.0, true)
	assert_eq(pacer.pace, 1.0, "never while a line is said or read")
	_frames(ClockPacer.GRACE + 3.0)
	assert_true(pacer.hurrying())


func test_any_beat_stops_it_at_once() -> void:
	_night("m02")
	sim.world.set_flag("k.cut", true)
	_frames(ClockPacer.GRACE + 3.0)
	assert_true(pacer.hurrying())
	sim.emitted.emit("anything")
	assert_eq(pacer.pace, 1.0, "an event")
	_frames(ClockPacer.GRACE + 3.0)
	sim.signals.signal_discovered.emit("K1")
	assert_eq(pacer.pace, 1.0, "a new signal")
	_frames(ClockPacer.GRACE + 3.0)
	sim.line_requested.emit("m02.mara.cut", true)
	assert_eq(pacer.pace, 1.0, "a line")


func test_the_player_acting_stops_it() -> void:
	Sim.new_game("m02")
	Sim.sim.world.set_flag("k.cut", true)
	for i in int((ClockPacer.GRACE + 3.0) / DT):
		Sim.pacer.update(DT, Sim.sim, false)
	assert_true(Sim.hurrying())
	Sim.intent({"type": "signal.observe", "id": "K1"})   # only what the screens show: not acting
	assert_true(Sim.hurrying())
	Sim.intent({"type": "power.switch", "load": "cam01", "on": false})
	assert_false(Sim.hurrying(), "the player did something")


func test_it_lands_on_each_timed_event_at_the_clocks_pace_and_never_past_it() -> void:
	_night("m02")
	_until("01:35")
	sim.world.set_flag("k.cut", true)   # the fuse is out: nothing left but Teo's broadcasts and the Eco
	var fired_at := {}
	var hurried := false
	var t := 0.0
	while sim.clock.time_s < MissionClock.parse("04:11:30") and t < 600.0:
		pacer.update(DT, sim, false)
		hurried = hurried or pacer.hurrying()
		_frame_pace = pacer.pace
		var from_t := sim.clock.time_s
		pacer.advance(sim, DT * sim.clock.scale * pacer.pace)
		for id in ["teo_1", "teo_2", "teo_3"]:
			if not fired_at.has(id) and sim.world.is_flag("event.%s" % id):
				fired_at[id] = [from_t, sim.clock.time_s]
		t += DT
	assert_true(hurried, "it did hurry in between")
	assert_lt(t, 300.0, "two and a half game hours in a few real minutes")
	for id in ["teo_1", "teo_2", "teo_3"]:
		assert_true(fired_at.has(id), "%s happened" % id)
		var at: Array = fired_at.get(id, [0.0, 0.0])
		assert_lt(float(at[1]) - float(at[0]), 0.2, "%s: its frame ran at the clock's own pace" % id)
	for key in ["m02.teo.t1", "m02.teo.t2", "m02.teo.t3"]:
		var i := lines.find(key)
		assert_gt(i, -1, "%s said" % key)
		if i >= 0:
			assert_lt(line_pace[i], ClockPacer.SHOWN, "%s comes at the clock's pace, not hurried" % key)


func test_a_beat_no_clock_foresees_is_not_run_past() -> void:
	_night("m02")
	sim.world.set_flag("k.cut", true)
	_frames(ClockPacer.GRACE + 3.0)
	assert_true(pacer.hurrying())
	# Something comes true in the middle of a long hurried frame: the frame stops on it.
	var t0 := sim.clock.time_s
	sim.scheduler._events.append({"id": "test_beat", "when": {"clock_after": MissionClock.format(t0 + 5.0, true)}, "do": [{"emit": "test_beat"}]})
	pacer.pace = ClockPacer.MAX_PACE
	pacer.advance(sim, 600.0)
	assert_true(sim.world.is_flag("event.test_beat"))
	assert_lt(sim.clock.time_s - t0, 5.0 + Simulation.MAX_SUBSTEP + 0.01, "the rest of the frame was dropped at the beat")
	assert_eq(pacer.pace, 1.0)


func test_nothing_hurries_while_the_air_goes_bad() -> void:
	_night("m02")
	sim.world.set_flag("k.cut", true)
	sim.apply({"type": "power.switch", "load": "ventilation", "on": false})
	sim.advance(1.0)
	assert_true(sim.building_up(), "CO2 rising: Hellem will get drowsy")
	assert_false(ClockPacer.idle(sim))
	_frames(ClockPacer.GRACE + 3.0)
	assert_eq(pacer.pace, 1.0)


func test_not_during_a_live_moment() -> void:
	_night("m01")
	sim.mara.state = MaraAgent.ARRIVED
	assert_true(ClockPacer.idle(sim))
	sim.world.set_flag("cam03.anomaly", true)   # CAM-03's anomaly, played as it happens
	assert_false(ClockPacer.idle(sim))


func test_an_unanswered_call_is_never_hurried_past() -> void:
	_night("m03")
	sim.world.set_flag("group.plan", "ficar")
	assert_true(ClockPacer.idle(sim), "the group stays in the basement: nothing to decide")
	sim.world.set_flag("teo.calling", true)
	assert_false(ClockPacer.idle(sim), "Teo calling and nobody answered")
	sim.world.set_flag("teo.contacted", true)
	assert_true(ClockPacer.idle(sim))


func test_night_3_waits_for_the_gate_before_hurrying_to_the_leaving() -> void:
	_night("m03")
	sim.world.set_flag("teo.contacted", true)
	sim.world.set_flag("group.plan", "viaduto")
	assert_false(ClockPacer.idle(sim), "the ambulance gate is still shut: open it before 03:30")
	sim.world.set_fact("hospital.portao_patio", "aberto")
	assert_true(ClockPacer.idle(sim))
	sim.world.set_flag("group.hold", true)
	assert_false(ClockPacer.idle(sim), "they wait for the player's word")


func test_night_5_waits_for_each_claim_to_be_answered() -> void:
	_night("m05")
	for f in ["k.cut.station", "k.cut.riser", "k.cut.lab"]:
		sim.world.set_flag(f, true)
	sim.advance(0.1)
	assert_true(ClockPacer.idle(sim), "cut, its hold still 5: the clock hurries on to the next claim (R3c)")
	assert_false(sim.night_settled(), "but the night is not over")
	sim.world.set_flag("ensaio.hold", 3)
	sim.advance(0.1)
	assert_true(ClockPacer.idle(sim))
	sim.world.set_flag("mara.in_station", false)   # (Hellem gone: her F6 cannot come tonight)
	sim.world.set_flag("claim.E2", "open")
	sim.advance(0.1)
	assert_true(ClockPacer.idle(sim), "a claim he has and can find no evidence for does not hold the night (R3c)")
	sim.signals.discover("C5", sim.clock.time_s)
	sim.advance(0.1)
	assert_false(ClockPacer.idle(sim), "a claim the player can still answer")
	sim.world.set_flag("claim.E2", "won")
	sim.advance(0.1)
	assert_true(ClockPacer.idle(sim))


func test_never_after_the_eco() -> void:
	_night("m02")
	sim.world.set_flag("k.cut", true)
	assert_true(ClockPacer.idle(sim))
	_until("04:12:10")
	assert_true(sim.eco_active)
	assert_false(ClockPacer.idle(sim), "the closing minutes have their own hurry (Sim.hurry_after_eco)")


func test_the_next_beat_is_the_nearest_thing_on_the_clock() -> void:
	_night("m02")
	_until("01:35")
	sim.world.set_flag("k.cut", true)
	assert_eq(sim.next_beat_at(), MissionClock.parse("02:00"), "Teo's first broadcast (the phantom steps are off with K cut)")
	_until("03:22")
	assert_eq(sim.next_beat_at(), MissionClock.parse("03:35"), "then the night's last crisis (a spell of dread)")
	_until("03:36")
	assert_eq(sim.next_beat_at(), MissionClock.parse("04:12"), "then the Eco")


func test_a_walk_counts_its_stretches_as_beats() -> void:
	_night("m03")
	_until("03:00")
	sim.world.set_flag("teo.contacted", true)
	sim.run_effects([{"group_route": "viaduto"}])
	sim.advance(1.0)
	assert_lt(sim.next_beat_at() - sim.clock.time_s, 9.0 * 60.0 + 1.0, "the end of the yard gate stretch (forcing it: 1 + 8 minutes)")


func test_the_station_is_told_once_and_a_line_stops_it() -> void:
	Sim.new_game("m02")
	Sim.sim.world.set_flag("k.cut", true)
	var cues: Array[String] = []
	Sim.event_emitted.connect(func(e: String) -> void:
		if e.begins_with("hurry_"):
			cues.append(e))
	for i in int((ClockPacer.GRACE + 3.0) / DT):
		Sim._process(DT)
	assert_eq(cues, ["hurry_started"] as Array[String], "the station is told once when it begins")
	assert_true(Sim.hurrying())
	assert_eq(Sim.pace(), Sim.pacer.pace)
	Sim.presenting = true
	Sim._process(DT)
	assert_false(Sim.hurrying(), "a line on screen: back to the clock's pace")
	assert_eq(cues, ["hurry_started", "hurry_ended"] as Array[String], "and told it ended, so its note goes")
	Sim.presenting = false
	for i in int((ClockPacer.GRACE + 3.0) / DT):
		Sim._process(DT)
	Sim.intent({"type": "power.switch", "load": "cam01", "on": false})   # acting, between two frames
	Sim._process(DT)
	assert_eq(cues.slice(-2), ["hurry_started", "hurry_ended"] as Array[String], "a hurry the player ended is told too")
