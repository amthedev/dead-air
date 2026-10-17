extends GutTest
## Chapter 2 "Ghost Power" (docs/CHAPTER_02.md): the phantom load, the two-person experiment,
## Mara's tasks and air, Teo, and every ending.

var sim: Simulation
var lines: Array[String] = []


func before_each() -> void:
	sim = Simulation.create("m02")
	lines.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func _do(intent: Dictionary) -> Dictionary:
	var r := sim.apply(intent)
	assert_true(r.get("ok", false), "intent %s failed: %s" % [intent, r])
	return r


## The recorder showed the third feeder: her errands about it open up (Allan, 15/10: offered from the
## start, they solved the night for the player).
func _k2() -> void:
	sim.signals.discover("K2", sim.clock.time_s)


## What tells the player which of Sala K's fuses is K's (Allan, 17/10: the plates are swapped).
func _clues() -> void:
	for id in ["K2", "K6", "K4"]:
		sim.signals.discover(id, sim.clock.time_s)


func test_no_fuse_is_pulled_blind() -> void:
	_until("02:00")
	for t in ["sala_k_fuse", "sala_k_fuse_a", "sala_k_fuse_k"]:
		var r := sim.apply({"type": "robot.interact", "target": t})
		assert_false(r.get("ok", false), t)
		assert_eq(str(r.get("line", "")), "locks.sala_k_fuse.unsure", t)
	sim.signals.discover("K2", sim.clock.time_s)
	sim.signals.discover("K6", sim.clock.time_s)
	assert_false(sim.apply({"type": "robot.interact", "target": "sala_k_fuse"}).get("ok", false), "K4 or K5 still missing")
	sim.signals.discover("K5", sim.clock.time_s)
	assert_true(sim.apply({"type": "robot.interact", "target": "sala_k_fuse"}).get("ok", false))


func test_the_wrong_fuse_blacks_out_the_station_for_two_minutes() -> void:
	_until("01:40")
	_clues()
	_do({"type": "robot.interact", "target": "sala_k_fuse_k"})
	assert_false(sim.power.breaker_ok, "the plate said K: it was the station's")
	assert_false(sim.power.is_powered("radio"))
	assert_false(sim.world.is_flag("k.cut"))
	sim.advance(600.0)
	assert_false(sim.power.breaker_ok, "dark as long as it is out")
	assert_false(sim.power.reset_breaker(), "nothing on the panel brings it back")
	_do({"type": "robot.interact", "target": "sala_k_fuse_k"})   # the robot puts it back
	sim.advance(110.0)
	assert_false(sim.power.breaker_ok, "the relays hold off two minutes")
	sim.advance(15.0)
	assert_true(sim.power.breaker_ok, "then it comes back by itself")
	assert_true(sim.power.is_powered("radio"))


func test_the_fuse_marked_a_is_the_stations_too() -> void:
	_until("01:40")
	_clues()
	_do({"type": "robot.interact", "target": "sala_k_fuse_a"})
	assert_false(sim.power.breaker_ok)
	var saved := sim.power.to_dict()
	sim.power.from_dict(saved)
	assert_true(sim.power.fuse_pulled, "a save keeps it out")


func test_errands_wait_for_what_the_player_found() -> void:
	assert_false(sim.task_available("follow_cable"), "nothing about the cable before the recorder shows it")
	assert_false(sim.task_available("feeder_b_off"))
	assert_false(sim.task_available("read_meter"), "the player reads the ammeter himself")
	_k2()
	assert_true(sim.task_available("follow_cable"))
	assert_true(sim.task_available("feeder_b_off"))


func test_mara_starts_inside_the_station() -> void:
	assert_eq(sim.mara.state, MaraAgent.ARRIVED)
	assert_true(sim.world.is_flag("mara.in_station"))
	assert_eq(sim.power.demand(), 11, "8 on A + 3 cameras on B")


func test_phantom_load_grows_and_trips_the_station() -> void:
	_until("01:31")
	assert_eq(sim.power.phantom_units, 1)
	assert_eq(sim.power.demand(), 12)
	assert_true(sim.power.breaker_ok)
	_until("02:21")
	assert_false(sim.power.breaker_ok, "13 U on a 12 U generator")


func test_ammeter_disagrees_with_the_panel() -> void:
	_until("01:31")
	assert_eq(sim.power.panel_load() + sim.power.feeder_load("K"), sim.power.demand())
	assert_eq(sim.power.panel_load(), 11)
	assert_true(sim.is_available("K1"))


func test_recorder_and_plan_deduce_a_third_feeder() -> void:
	_until("01:31")
	_do({"type": "signal.observe", "id": "K0"})
	_do({"type": "signal.observe", "id": "K2"})
	assert_eq(_do({"type": "signal.analyze", "fact": "estacao.alimentadores"})["inference"], "K3")


func test_two_person_experiment_with_mara() -> void:
	_until("01:31")
	_k2()
	assert_false(sim.is_available("K8"))
	assert_true(_do({"type": "mara.task", "task": "feeder_b_off"})["accepted"])
	sim.advance(41.0)
	assert_true(sim.power.feeder_on["B"], "at the lever she waits for the word")
	assert_true(lines.has("m02.mara.at_lever"))
	# The word given just after a K pulse: her twenty seconds miss the next one, it proves nothing.
	sim.advance(RecorderWatch.to_next_jump(sim.power.clock_time) + RecorderWatch.PULSE_WIDTH + 1.0)
	_do({"type": "mara.task", "task": "b_now"})
	sim.advance(2.0)
	assert_false(sim.power.feeder_on["B"])
	assert_false(sim.power.is_powered("cam03"), "the cameras are dark")
	sim.advance(19.0)
	assert_true(sim.power.feeder_on["B"], "she could not hold it longer")
	assert_true(lines.has("m02.mara.let_go"))
	assert_false(sim.is_available("K8"), "no K pulse while B was open")
	# Again, timed on the recorder: a pulse falls inside her hold.
	sim.advance(RecorderWatch.to_next_jump(sim.power.clock_time) - 10.0)
	_do({"type": "mara.task", "task": "b_now"})
	sim.advance(12.0)
	assert_true(sim.is_available("K8"), "CAM-03 jumped a frame with B open: it is not on B")


func test_alone_the_city_link_recloses_itself() -> void:
	_until("01:31")
	_do({"type": "power.feeder", "feeder": "B", "on": false})
	assert_false(sim.power.feeder_on["B"])
	sim.advance(7.0)
	assert_true(sim.power.feeder_on["B"], "the recloser shut B again: one person cannot hold it open")


func test_mara_does_one_task_at_a_time() -> void:
	_k2()
	_do({"type": "mara.task", "task": "feeder_b_off"})
	assert_false(sim.apply({"type": "mara.task", "task": "follow_cable"})["ok"])
	assert_true(lines.has("m02.mara.busy"))


func test_bad_air_slows_and_then_stops_mara() -> void:
	_do({"type": "power.switch", "load": "ventilation", "on": false})
	sim.advance(905.0)
	assert_eq(sim.mara_condition(), "drowsy")
	assert_true(lines.has("m02.mara.air"))
	_k2()
	_do({"type": "mara.task", "task": "feeder_b_off"})
	assert_almost_eq(float(sim.task["left"]), 80.0, 0.01, "twice as slow")
	sim.advance(700.0)
	assert_eq(sim.mara_condition(), "asleep")
	sim.task = {}
	assert_false(sim.apply({"type": "mara.task", "task": "follow_cable"})["ok"], "she does not answer")
	_do({"type": "power.switch", "load": "ventilation", "on": true})
	sim.advance(400.0)
	assert_eq(sim.mara_condition(), "drowsy")


func test_mara_refuses_errands_when_trust_is_low() -> void:
	sim.world.trust = 20
	_k2()
	assert_false(_do({"type": "mara.task", "task": "follow_cable"})["accepted"])
	assert_true(lines.has("m02.mara.do_it_yourself"))


func test_mara_finds_the_welded_door() -> void:
	_k2()
	_do({"type": "mara.task", "task": "follow_cable"})
	sim.advance(91.0)
	assert_true(sim.world.is_flag("k.cable_traced"), "she traced it to the archive")
	assert_true(lines.has("m02.mara.found_door"))
	assert_false(sim.signals.is_discovered("K4"), "the tag and the door are for the player to see")
	assert_false(sim.signals.is_discovered("K5"))


func test_teo_is_heard_only_when_listening() -> void:
	# Shed two cameras so the growing phantom load never trips the transmitter.
	_do({"type": "power.switch", "load": "cam01", "on": false})
	_do({"type": "power.switch", "load": "cam02", "on": false})
	_until("02:00:30")
	assert_true(lines.has("m02.teo.t1"))
	assert_true(_do({"type": "radio.listen", "station": "teo"})["new"])
	assert_false(_do({"type": "radio.listen", "station": "teo"})["new"], "counted once per transmission")
	_until("02:40:30")
	_until("03:20:30")
	_do({"type": "radio.listen", "station": "teo"})
	assert_eq(int(sim.world.flag("teo.heard")), 2)


func test_generator_trap_costs_trust() -> void:
	var trust := sim.world.trust
	_do({"type": "power.generator", "on": false})
	sim.advance(1.0)
	assert_eq(sim.world.trust, trust - 15)
	assert_false(sim.power.is_powered("radio"))


func test_ending_cut() -> void:
	_until("02:00")
	_do({"type": "robot.interact", "target": "sala_k_rack"})
	_clues()
	_do({"type": "robot.interact", "target": "sala_k_fuse"})
	assert_eq(sim.power.phantom_units, 0)
	_until("03:51")
	assert_eq(sim.power.phantom_units, 0, "later steps do not come back")
	sim.advance(2000.0)
	assert_eq(sim.outcome, "corte")


func test_ending_isolated() -> void:
	_until("01:40")
	_do({"type": "power.k_tie", "on": false})
	_until("03:51")
	assert_true(sim.power.breaker_ok, "K no longer on our generator")
	assert_eq(sim.power.feeder_load("K"), 4, "the recorder still sees it")
	sim.advance(2000.0)
	assert_eq(sim.outcome, "isolado")


func test_ending_ignored() -> void:
	sim.advance(3 * 3600.0)
	assert_eq(sim.outcome, "ignorado")
	assert_true(sim.ended)


func test_carry_from_chapter_one() -> void:
	var s := Simulation.create("m02")
	s.apply_carry({"outcome": "ferida", "trust": 62, "recorder": false})
	assert_eq(s.world.trust, 52)
	assert_false(s.world.is_flag("carry.recorder"))


func test_k_loop_tape_after_the_robot_found_it() -> void:
	_do({"type": "power.switch", "load": "tape_deck", "on": true})
	assert_eq(sim.apply({"type": "tape.play", "tape": "k_loop"})["reason"], "unavailable")
	_do({"type": "robot.interact", "target": "sala_k_rack"})
	_do({"type": "tape.play", "tape": "k_loop"})
	assert_true(sim.signals.is_discovered("K7"))


func test_save_load_round_trip() -> void:
	_until("02:30")
	_do({"type": "power.switch", "load": "ventilation", "on": false})
	_k2()
	_do({"type": "mara.task", "task": "follow_cable"})
	sim.advance(10.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict()))
	var loaded := Simulation.create("m02")
	loaded.from_dict(saved)
	assert_eq(JSON.stringify(loaded.to_dict()), JSON.stringify(sim.to_dict()))


func test_the_generator_trap_leaves_the_station_dark() -> void:
	# CHAPTER_02 §4: "a estação fica 5 min no escuro" (13/10 audit: it was only a trust penalty).
	_do({"type": "power.generator", "on": false})
	sim.advance(1.0)
	assert_false(sim.power.breaker_ok)
	assert_gt(sim.power.lockout_left, 290.0, "five minutes before the breaker can be reset")
	# Playtest 13/10: Allan pressed RESET here four times in four seconds; a refusal says why.
	watch_signals(sim.power)
	var reset := sim.apply({"type": "power.reset_breaker"})
	assert_false(reset["ok"])
	assert_eq(str(reset.get("reason", "")), "locked_out")
	assert_signal_emitted(sim.power, "reset_locked")
