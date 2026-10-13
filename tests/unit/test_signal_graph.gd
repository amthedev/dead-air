extends GutTest

var sim: Simulation


func before_each() -> void:
	sim = Simulation.create("m01")


func test_bulletin_and_camera_agree_until_dependency_is_revealed() -> void:
	sim.apply({"type": "signal.observe", "id": "S01"})
	sim.apply({"type": "signal.observe", "id": "S02"})
	assert_eq(sim.signals.independent_support("ponte.pista", "intacta"), 2)
	sim.apply({"type": "signal.inspect", "id": "S01"})
	assert_eq(sim.signals.revealed_dependencies("S01"), ["S02", "S05"] as Array[String])
	assert_eq(sim.signals.independent_support("ponte.pista", "intacta"), 1,
		"the bulletin only repeats CAM-01")


func test_conflict_is_reported_without_a_verdict() -> void:
	watch_signals(sim.signals)
	sim.apply({"type": "signal.observe", "id": "S02"})
	assert_eq(sim.signals.conflicts().size(), 0)
	sim.apply({"type": "signal.observe", "id": "S03"})
	assert_signal_emitted_with_parameters(sim.signals, "conflict_found", ["ponte.pista"])
	var c: Dictionary = sim.signals.conflicts()[0]
	assert_eq(c["fact"], "ponte.pista")
	assert_eq(c["values"], {"intacta": ["S02"], "comprometida": ["S03"]})


func test_availability_depends_on_power() -> void:
	sim.apply({"type": "power.switch", "load": "cam01", "on": false})
	assert_eq(sim.apply({"type": "signal.observe", "id": "S02"})["reason"], "unavailable")
	sim.apply({"type": "power.switch", "load": "cam01", "on": true})
	assert_true(sim.apply({"type": "signal.observe", "id": "S02"})["new"])
	assert_false(sim.apply({"type": "signal.observe", "id": "S02"})["new"], "only discovered once")


func test_vibration_sensor_is_noise_while_pump_runs() -> void:
	sim.apply({"type": "power.switch", "load": "cam01", "on": false})
	sim.apply({"type": "power.switch", "load": "pump", "on": true})
	assert_false(sim.is_available("S03"))
	sim.apply({"type": "power.switch", "load": "pump", "on": false})
	assert_true(sim.is_available("S03"))


func test_strain_gauge_needs_warmup() -> void:
	sim.apply({"type": "power.switch", "load": "sg_n2", "on": true})
	assert_false(sim.is_available("S04"))
	sim.advance(240.0)
	assert_true(sim.is_available("S04"))


func test_another_chapters_signals_are_never_available() -> void:
	# Playtest 13/10: on night 2 chapter 1's sensor ids read as available (no condition = true), so
	# the chart recorder asked for S03/S04 every frame it was watched.
	var night2 := Simulation.create("m02")
	for id in ["S03", "S04", "S05", "S13", "S14"]:
		assert_false(night2.is_available(id), "%s is chapter 1's" % id)
	assert_true(night2.is_available("K0"), "night 2's own plan is")
	assert_eq(night2.apply({"type": "signal.observe", "id": "S03"})["reason"], "unknown_signal")


func test_works_log_is_always_available() -> void:
	assert_true(sim.apply({"type": "signal.observe", "id": "S11"})["ok"])


func test_tape_recovery_takes_time_and_power() -> void:
	assert_eq(sim.apply({"type": "tape.play", "tape": "cam01_d1"})["reason"], "unavailable")
	sim.apply({"type": "power.switch", "load": "tape_deck", "on": true})
	var before := sim.clock.time_s
	assert_true(sim.apply({"type": "tape.play", "tape": "cam01_d1"})["ok"])
	assert_almost_eq(sim.clock.time_s - before, 360.0, 0.01)
	assert_true(sim.signals.is_discovered("S08"))
	assert_eq(sim.apply({"type": "tape.play", "tape": "cam01_d1"})["reason"], "already_played")


func test_cam03_anomaly_window() -> void:
	sim.advance(sim.time_until("03:24:05"))
	assert_true(sim.apply({"type": "signal.observe", "id": "S13"})["ok"])
	var late := Simulation.create("m01")
	late.apply({"type": "power.switch", "load": "cam03", "on": false})
	late.advance(late.time_until("03:25"))
	late.apply({"type": "power.switch", "load": "cam03", "on": true})
	assert_false(late.apply({"type": "signal.observe", "id": "S13"})["ok"], "CAM-03 was off: nothing logged")
