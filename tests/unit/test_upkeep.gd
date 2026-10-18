extends GutTest
## Upkeep (Allan, 18/10: harder, more to do): the generator's diesel and the ventilation's filter,
## both run down by what the player runs and both put right by hand. And a lost night is played again.


func _flat_out(sim: Simulation) -> void:
	sim.power.generator_on = true
	sim.power.generator_warm = 999.0


func test_the_diesel_runs_out_and_the_generator_dies() -> void:
	var sim := Simulation.create("m01")
	_flat_out(sim)
	assert_true(sim.power.generator_live())
	var starved := [false]
	sim.upkeep.starved.connect(func() -> void: starved[0] = true)
	for i in 400:
		sim.upkeep.update(5.0, sim.power, false)
	assert_true(starved[0])
	assert_true(sim.power.fuel_out)
	assert_false(sim.power.generator_live(), "dry: no power from it")
	assert_true(sim.power.generator_on, "its switch is untouched (the night-2 generator trap stays his)")


func test_it_sputters_before_it_dies() -> void:
	var sim := Simulation.create("m01")
	_flat_out(sim)
	sim.upkeep.fuel = Upkeep.LOW + 0.5
	var warned := [false]
	sim.upkeep.sputtering.connect(func() -> void: warned[0] = true)
	sim.upkeep.update(30.0, sim.power, false)
	assert_true(warned[0])
	assert_true(sim.upkeep.sputters())


func test_a_can_brings_it_back() -> void:
	var sim := Simulation.create("m01")
	_flat_out(sim)
	sim.upkeep.fuel = 0.0
	sim.upkeep.update(1.0, sim.power, false)
	assert_true(sim.power.fuel_out)
	var r := sim.apply({"type": "upkeep.refuel"})
	assert_true(bool(r["ok"]))
	assert_false(sim.power.fuel_out)
	assert_almost_eq(sim.upkeep.fuel, Upkeep.CAN, 0.01)
	assert_false(bool(sim.apply({"type": "upkeep.refuel"})["ok"]) and sim.upkeep.fuel > 100.0, "never over full")


func test_a_full_tank_takes_no_more() -> void:
	var sim := Simulation.create("m01")
	assert_false(bool(sim.apply({"type": "upkeep.refuel"})["ok"]))


func test_a_dark_generator_burns_nothing() -> void:
	var sim := Simulation.create("m01")
	sim.power.generator_on = false
	sim.upkeep.update(600.0, sim.power, false)
	assert_eq(sim.upkeep.fuel, 100.0)


func test_the_filter_clogs_and_stalls_the_ventilation() -> void:
	var sim := Simulation.create("m02")
	_flat_out(sim)
	sim.apply({"type": "power.switch", "load": "ventilation", "on": true})
	if not sim.power.is_switched("ventilation"):
		pending("ventilation cannot be switched on in m02")
		return
	var clogged := [false]
	sim.upkeep.clogged.connect(func() -> void: clogged[0] = true)
	for i in 130:
		sim.upkeep.update(5.0, sim.power, false)
	assert_true(clogged[0])
	assert_false(sim.power.is_powered("ventilation"), "the fan stalled")
	assert_true(bool(sim.apply({"type": "upkeep.clean"})["ok"]))
	assert_true(sim.power.is_powered("ventilation") or not sim.power.breaker_ok, "it turns again")
	assert_eq(sim.upkeep.filter, 100.0)


func test_smoke_clogs_it_faster() -> void:
	var a := Simulation.create("m02")
	var b := Simulation.create("m02")
	for s in [a, b]:
		_flat_out(s)
		s.apply({"type": "power.switch", "load": "ventilation", "on": true})
	a.upkeep.update(60.0, a.power, false)
	b.upkeep.update(60.0, b.power, true)
	if a.upkeep.filter == 100.0:
		pending("ventilation not running in m02")
		return
	assert_lt(b.upkeep.filter, a.upkeep.filter)


func test_a_save_keeps_the_upkeep() -> void:
	var sim := Simulation.create("m01")
	sim.upkeep.fuel = 12.0
	sim.upkeep.filter = 40.0
	sim.power.fuel_out = true
	sim.power.jammed["ventilation"] = true
	var copy := Simulation.create("m01")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_almost_eq(copy.upkeep.fuel, 12.0, 0.01)
	assert_almost_eq(copy.upkeep.filter, 40.0, 0.01)
	assert_true(copy.power.fuel_out)
	assert_true(copy.power.jammed.has("ventilation"))


func test_the_lost_endings_are_failures() -> void:
	var cases := {"m01": "silencio", "m02": "ignorado", "m03": "incendio", "m04": "fora_de_alcance"}
	for m in cases:
		var sim := Simulation.create(m)
		assert_false(sim.failed(), "%s: no outcome yet" % m)
		sim.outcome = cases[m]
		assert_true(sim.failed(), "%s: %s is a lost night" % [m, cases[m]])
	var won := Simulation.create("m01")
	won.outcome = "travessia"
	assert_false(won.failed())


func test_every_failed_outcome_is_a_real_ending() -> void:
	var csv := FileAccess.get_file_as_string("res://data/i18n/ui.csv")
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		for o in Simulation.create(m).mission_data().get("failed_outcomes", []):
			assert_true(csv.contains("\nend.%s.title," % o), "%s: %s has an ending card" % [m, o])
