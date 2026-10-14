extends GutTest
## The persistent world's locks (data/locks.json): nothing is usable before its night, nothing
## appears or vanishes between nights, and what a night opened stays open in the next ones.

const ASIDE := ".test_aside"


func _paths() -> Array[String]:
	var out: Array[String] = []
	for suffix in ["", ".bak", ".tmp"]:
		out.append(SaveSystem.CAMPAIGN + suffix)
	return out


func before_each() -> void:
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, path + ASIDE)


func after_each() -> void:
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		if FileAccess.file_exists(path + ASIDE):
			DirAccess.rename_absolute(path + ASIDE, path)


func _robot(sim: Simulation, target: String) -> Dictionary:
	return sim.apply({"type": "robot.interact", "target": target})


func test_mission_gte_orders_the_nights() -> void:
	var sim := Simulation.create("m02")
	assert_true(Condition.evaluate({"mission_gte": "m01"}, sim))
	assert_true(Condition.evaluate({"mission_gte": "m02"}, sim))
	assert_false(Condition.evaluate({"mission_gte": "m03"}, sim))


func test_night_one_works_the_tunnel_and_the_grate_is_bolted() -> void:
	var sim := Simulation.create("m01")
	assert_eq(sim.locks.state("valve_v3"), Locks.OPEN)
	assert_eq(sim.locks.state("k_duct_grate"), Locks.LOCKED)
	var r := _robot(sim, "k_duct_grate")
	assert_false(r["ok"])
	assert_eq(r["reason"], "locked")
	assert_eq(r["line"], "locks.k_duct_grate.locked")
	assert_ne(r["sfx"], "")
	assert_true(_robot(sim, "valve_v3")["ok"])
	assert_eq(sim.locks.state("valve_v3"), Locks.DONE)
	var again := _robot(sim, "valve_v3")
	assert_false(again["ok"], "a valve already open is not worked twice")
	assert_eq(again["line"], "locks.valve_v3.done")


func test_a_seized_valve_on_a_later_night_answers_with_a_line() -> void:
	var sim := Simulation.create("m02")
	var r := _robot(sim, "valve_v3")
	assert_false(r["ok"])
	assert_eq(r["line"], "locks.valve_v3.locked", "never opened on night 1: rusted solid, not silence")


func test_the_lab_breaker_is_tagged_out_on_night_four_and_works_on_night_five() -> void:
	var m04 := Simulation.create("m04")
	assert_eq(_robot(m04, "lab_breaker")["line"], "locks.lab_breaker.locked")
	var m05 := Simulation.create("m05")
	assert_true(_robot(m05, "lab_breaker")["ok"])
	assert_eq(_robot(m05, "lab_breaker")["line"], "locks.lab_breaker.done")
	assert_eq(_robot(m05, "lab_console")["line"], "locks.lab_console.done", "night 5's lab is read-only, with a line")


func test_an_unlock_effect_opens_a_lock_for_good() -> void:
	var sim := Simulation.create("m01")
	sim.run_effects([{"unlock": "k_duct_grate"}])
	assert_eq(sim.locks.state("k_duct_grate"), Locks.OPEN)
	assert_true(Locks.snapshot(sim.world)["flags"].has("lock.k_duct_grate"), "an unlocked lock is carried")


func test_every_lock_line_has_a_translation() -> void:
	var keys := {}
	for line in FileAccess.get_file_as_string("res://data/i18n/locks.csv").split("\n"):
		keys[line.get_slice(",", 0)] = true
	var data := Locks.load_defs()
	for id in data["locks"]:
		for part in ["use_when_locked", "after_done"]:
			var say: Dictionary = data["locks"][id].get(part, {})
			if say.has("line"):
				assert_true(keys.has(say["line"]), "%s has no text in locks.csv" % say["line"])
		for c in ["unlock", "done"]:
			if data["locks"][id].has(c):
				assert_true(Condition.evaluate(data["locks"][id][c], Simulation.create("m03")) != null)


func test_the_world_carries_from_night_to_night() -> void:
	SaveSystem.start_over()
	var m01: Simulation = Sim.fresh("m01")
	assert_true(_robot(m01, "valve_v3")["ok"])
	assert_true(_robot(m01, "junction_vs_n1")["ok"])
	SaveSystem.record_world("m01", m01.world_snapshot())
	var m02: Simulation = Sim.fresh("m02")
	assert_eq(str(m02.world.fact("tunel.valvula_v3")), "aberta", "the valve stays open")
	assert_true(m02.world.is_flag("robot.junction"))
	assert_eq(_robot(m02, "valve_v3")["line"], "locks.valve_v3.done")
	assert_eq(m02.locks.state("k_duct_grate"), Locks.OPEN, "night 2 finds the grate kicked in")
	m02.run_effects([{"set_flag": {"robot.k_rack": true, "k.cut": true}}])
	SaveSystem.record_world("m02", m02.world_snapshot())
	var m03: Simulation = Sim.fresh("m03")
	assert_eq(str(m03.world.fact("tunel.valvula_v3")), "aberta", "still open two nights on")
	assert_eq(_robot(m03, "sala_k_fuse")["line"], "locks.sala_k_fuse.done")
	assert_eq(_robot(m03, "sala_k_rack")["line"], "locks.sala_k_rack.done")
	assert_eq(_robot(m03, "k_ramp_gate")["line"], "locks.k_ramp_gate.locked")
	# Replaying night 1 starts from night 1's own start: the valve closed again.
	assert_ne(str(Sim.fresh("m01").world.fact("tunel.valvula_v3")), "aberta")


func test_save_and_load_keep_the_world() -> void:
	var sim := Simulation.create("m01")
	_robot(sim, "valve_v3")
	var copy := Simulation.create("m01")
	copy.from_dict(sim.to_dict())
	assert_eq(copy.locks.state("valve_v3"), Locks.DONE)
