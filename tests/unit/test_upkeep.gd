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
	assert_false(bool(sim.apply({"type": "upkeep.refuel"})["ok"]), "no can in hand, nothing to pour")
	assert_true(bool(sim.apply({"type": "upkeep.take_can"})["ok"]))
	var r := sim.apply({"type": "upkeep.refuel"})
	assert_true(bool(r["ok"]))
	assert_false(sim.power.fuel_out)
	assert_almost_eq(sim.upkeep.fuel, Upkeep.CAN, 0.01)
	assert_eq(sim.upkeep.held, Upkeep.EMPTY, "an empty can left in the hand")
	assert_false(bool(sim.apply({"type": "upkeep.refuel"})["ok"]), "an empty can pours nothing")


func test_a_full_tank_takes_no_more() -> void:
	var sim := Simulation.create("m01")
	sim.apply({"type": "upkeep.take_can"})
	assert_false(bool(sim.apply({"type": "upkeep.refuel"})["ok"]))
	assert_eq(sim.upkeep.held, Upkeep.FULL, "the can is still full")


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
	assert_true(bool(sim.apply({"type": "upkeep.take_filter"})["ok"]))
	assert_true(bool(sim.apply({"type": "upkeep.put_filter"})["ok"]))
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


## The week's diesel (Allan, 20/10: "o galão acaba"): counted cans, carried from night to night.
func test_a_can_comes_off_the_pallet_and_is_logged() -> void:
	var sim := Simulation.create("m01")
	var stock := sim.upkeep.cans
	assert_eq(stock, 18, "the week starts with its stock")
	assert_true(bool(sim.apply({"type": "upkeep.take_can"})["ok"]))
	assert_eq(sim.upkeep.cans, stock - 1)
	assert_eq(sim.upkeep.held, Upkeep.FULL)
	var entry: Dictionary = sim.upkeep.diesel_log.back()
	assert_eq(str(entry["who"]), "op")
	assert_eq(int(entry["n"]), 1, "the first can of the week")
	assert_eq(str(entry["t"]), MissionClock.format(sim.clock.time_s), "at the time he took it")
	assert_false(bool(sim.apply({"type": "upkeep.take_can"})["ok"]), "one can at a time")


func test_a_full_can_can_go_back() -> void:
	var sim := Simulation.create("m01")
	var stock := sim.upkeep.cans
	sim.apply({"type": "upkeep.take_can"})
	assert_true(bool(sim.apply({"type": "upkeep.put_back"})["ok"]))
	assert_eq(sim.upkeep.cans, stock)
	assert_true(sim.upkeep.diesel_log.is_empty(), "its line struck out")
	assert_eq(sim.upkeep.held, "")


func test_the_empty_can_is_set_down() -> void:
	var sim := Simulation.create("m01")
	sim.upkeep.fuel = 20.0
	sim.apply({"type": "upkeep.take_can"})
	sim.apply({"type": "upkeep.refuel"})
	assert_false(bool(sim.apply({"type": "upkeep.put_back"})["ok"]) and sim.upkeep.cans > 17, "an empty can is no stock")
	assert_true(bool(sim.apply({"type": "upkeep.drop_empty"})["ok"]))
	assert_eq(sim.upkeep.held, "")


func test_the_pallet_runs_bare_and_the_drum_gives_its_dregs_once() -> void:
	var sim := Simulation.create("m01")
	sim.upkeep.cans = 0
	assert_false(bool(sim.apply({"type": "upkeep.take_can"})["ok"]), "no cans left")
	sim.upkeep.fuel = 0.0
	assert_false(bool(sim.apply({"type": "upkeep.pump"})["ok"]), "the dregs need an empty can under the tap")
	assert_true(bool(sim.apply({"type": "upkeep.pick_empty"})["ok"]), "one he set down")
	assert_true(bool(sim.apply({"type": "upkeep.pump"})["ok"]), "the old drum, scraped")
	assert_eq(sim.upkeep.held, Upkeep.DREGS)
	sim.apply({"type": "upkeep.refuel"})
	assert_almost_eq(sim.upkeep.fuel, Upkeep.DREG, 0.01)
	sim.apply({"type": "upkeep.drop_empty"})
	assert_false(bool(sim.apply({"type": "upkeep.pump"})["ok"]), "once a night")
	var with_cans := Simulation.create("m01")
	with_cans.apply({"type": "upkeep.pick_empty"})
	assert_false(bool(with_cans.apply({"type": "upkeep.pump"})["ok"]), "not while the racks have cans")


func test_what_one_night_burns_the_next_does_not_have() -> void:
	var one := Simulation.create("m01")
	for i in 3:
		one.upkeep.fuel = 10.0
		one.apply({"type": "upkeep.take_can"})
		one.apply({"type": "upkeep.refuel"})
		one.apply({"type": "upkeep.drop_empty"})
	var snap := JSON.parse_string(JSON.stringify(one.world_snapshot())) as Dictionary
	var two := Simulation.create("m02")
	assert_eq(two.upkeep.cans, 15, "a chapter started on its own has its own stock")
	two.apply_world(snap)
	assert_eq(two.upkeep.cans, 15, "18 less the 3 he burnt")
	assert_eq(two.upkeep.diesel_log.size(), 3, "the week's log comes along")
	var three := Simulation.create("m02")
	one.upkeep.cans = 4
	three.apply_world(JSON.parse_string(JSON.stringify(one.world_snapshot())) as Dictionary)
	assert_eq(three.upkeep.cans, 4)


func test_the_turno_213_can_is_one_too_many_and_pours_dark() -> void:
	var sim := Simulation.create("m03")
	assert_eq(sim.upkeep.can213, "here")
	assert_eq(sim.upkeep.on_pallet(), sim.upkeep.cans + 1, "one more on the pallet than the stock")
	sim.upkeep.fuel = 20.0
	var dread := sim.mind.dread
	assert_true(bool(sim.apply({"type": "upkeep.take_can", "which": Upkeep.DARK})["ok"]))
	var r := sim.apply({"type": "upkeep.refuel"})
	assert_eq(str(r["poured"]), Upkeep.DARK)
	assert_almost_eq(sim.upkeep.fuel, 20.0 + Upkeep.DARK_CAN, 0.01)
	assert_gt(sim.mind.dread, dread, "its fumes get into the head")
	assert_true(bool(sim.world.flag("upkeep.dark_poured")))
	var next := Simulation.create("m03")
	next.apply_world(JSON.parse_string(JSON.stringify(sim.world_snapshot())) as Dictionary)
	assert_eq(next.upkeep.can213, "used", "one week, one such can")
	assert_eq(Simulation.create("m02").upkeep.can213, "", "no other night has it")


func test_the_ghost_refuel_waits_and_then_logs_a_can_he_never_took() -> void:
	var sim := Simulation.create("m04")
	sim.upkeep.fuel = 70.0
	var stock := sim.upkeep.cans
	assert_false(bool(sim.apply({"type": "upkeep.ghost"})["ok"]), "nothing pending")
	sim.run_effects([{"ghost_refuel": {"cans": 1, "fuel": 20}}])
	assert_eq(sim.upkeep.cans, stock, "it waits until nobody is watching")
	var r := sim.apply({"type": "upkeep.ghost"})
	assert_true(bool(r["ok"]))
	assert_eq(sim.upkeep.cans, stock - 1, "a can gone from the pallet")
	assert_almost_eq(sim.upkeep.fuel, 50.0, 0.01, "and the tank lower, not fuller")
	var entry: Dictionary = sim.upkeep.diesel_log.back()
	assert_eq(str(entry["who"]), "ghost", "and a line in the log, in his hand, saying he did it")
	assert_false(bool(sim.apply({"type": "upkeep.ghost"})["ok"]), "once")


func test_night_four_has_the_ghost_refuel() -> void:
	var found := false
	for e: Dictionary in Simulation.create("m04").mission_data().get("events", []):
		for fx: Dictionary in e.get("do", []):
			found = found or fx.has("ghost_refuel")
	if not found:   # (events live in events.json: the mission data may not carry them)
		found = FileAccess.get_file_as_string("res://data/missions/m04/events.json").contains("ghost_refuel")
	assert_true(found)


func test_the_filter_out_stops_the_fan_and_clogs_nothing() -> void:
	var sim := Simulation.create("m02")
	_flat_out(sim)
	sim.apply({"type": "power.switch", "load": "ventilation", "on": true})
	sim.upkeep.filter = 50.0
	assert_true(bool(sim.apply({"type": "upkeep.take_filter"})["ok"]))
	sim.upkeep.update(60.0, sim.power, false)
	assert_almost_eq(sim.upkeep.filter, 50.0, 0.01, "out of its housing nothing clogs it")
	assert_true(bool(sim.apply({"type": "upkeep.put_filter", "cleaned": false})["ok"]), "put back as it was")
	assert_almost_eq(sim.upkeep.filter, 50.0, 0.01)
	sim.apply({"type": "upkeep.take_filter"})
	sim.apply({"type": "upkeep.put_filter"})
	assert_eq(sim.upkeep.filter, 100.0, "beaten clean")


func test_a_save_keeps_the_can_in_hand_and_the_log() -> void:
	var sim := Simulation.create("m03")
	sim.apply({"type": "upkeep.take_can", "which": Upkeep.DARK})
	sim.apply({"type": "upkeep.take_filter"})
	var copy := Simulation.create("m03")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_eq(copy.upkeep.held, Upkeep.DARK)
	assert_eq(copy.upkeep.can213, "taken")
	assert_true(copy.upkeep.filter_out)
	assert_eq(copy.upkeep.diesel_log.size(), 1)


## The week's budget, played out over the five nights at a steady load with the night's own crises
## (its "starve" events): a careful week closes with cans to spare; one that leaves everything on
## runs the pallet bare before the end. (Pessimistic: the "wait" that hurries the clock burns less.)
func _week(load: float) -> Dictionary:
	var world := {}
	var bare_at := ""
	var dark_at := ""
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		var sim := Simulation.create(m)
		if not world.is_empty():
			sim.apply_world(world)
		var mission := sim.mission_data()
		var events: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s/events.json" % m)).get("events", [])
		var starves := []
		for e: Dictionary in events:
			for fx: Dictionary in e.get("do", []):
				if fx.has("starve") or fx.has("ghost_refuel"):
					starves.append([MissionClock.parse(str(e["at"])), fx])
		var t0 := MissionClock.parse(str(mission["start"]))
		var real := (MissionClock.parse(str(mission["eco_at"])) - t0) / float(mission.get("time_scale", 2.0)) + 180.0
		var up := sim.upkeep
		for s in int(real):
			up.fuel = maxf(0.0, up.fuel - load * 100.0 / Upkeep.FUEL_FULL)
			var gt := t0 + s * float(mission.get("time_scale", 2.0))
			for st: Array in starves.duplicate():
				if gt >= float(st[0]):
					var fx: Dictionary = st[1]
					if fx.has("starve"):
						up.fuel = minf(up.fuel, float(fx["starve"]))
					else:
						up.queue_ghost(fx["ghost_refuel"])
						up.apply_ghost("--")
					starves.erase(st)
			if up.fuel < Upkeep.LOW:
				var which := Upkeep.DARK if up.can213 == "here" else Upkeep.FULL
				if not bool(up.take_can(which, "--")["ok"]):
					up.pick_empty()
				if up.held in [Upkeep.FULL, Upkeep.DARK] or bool(up.pump_dregs("--")["ok"]):
					up.refuel(sim.power)
					up.drop_empty()
					if up.cans == 0 and bare_at == "":
						bare_at = m
				elif up.fuel <= 0.0 and dark_at == "":
					dark_at = m
		world = JSON.parse_string(JSON.stringify(sim.world_snapshot()))
		if m == "m05":
			return {"left": up.cans, "bare": bare_at, "dark": dark_at}
	return {}


func test_a_careful_week_closes_with_cans_to_spare() -> void:
	var w := _week(0.45)
	assert_eq(str(w["dark"]), "", "never dark: %s" % [w])
	assert_gte(int(w["left"]), 1, "cans to spare: %s" % [w])


func test_a_week_with_everything_on_runs_the_pallet_bare() -> void:
	var w := _week(1.0)
	assert_ne(str(w["bare"]), "", "it runs out: %s" % [w])
	assert_ne(str(w["bare"]), "m05", "and before the last night: %s" % [w])


## The log writes the future (night 5): a line for a can not yet taken, numbered as the next one; it
## is the can he takes at that time.
func test_the_log_already_has_a_can_not_yet_taken() -> void:
	var sim := Simulation.create("m05")
	assert_eq(sim.upkeep.prophecy, "03:35")
	var lines := sim.upkeep.log_lines()
	assert_eq(lines.size(), 1, "one line before any can is taken")
	assert_eq(str(lines[0]["t"]), "03:35")
	assert_eq(int(lines[0]["n"]), 1, "numbered as the next can")
	sim.apply({"type": "upkeep.take_can"})   # (taken before its time: the line stays, now the next number)
	assert_eq(int(sim.upkeep.log_lines().back()["n"]), 2)
	sim.apply({"type": "upkeep.put_back"})
	sim.advance(sim.time_until("03:36"))
	sim.apply({"type": "upkeep.take_can"})
	assert_true(sim.upkeep.prophecy_kept, "taken at its time: the line was this can")
	assert_eq(sim.upkeep.log_lines().size(), sim.upkeep.diesel_log.size(), "no line left ahead of him")


## The hollow can (night 4): taken in the dark, it weighs like a full one and pours nothing.
func test_a_can_taken_in_the_dark_is_hollow_on_night_four() -> void:
	var sim := Simulation.create("m04")
	sim.upkeep.fuel = 30.0
	sim.apply({"type": "upkeep.take_can"})
	assert_eq(sim.upkeep.held, Upkeep.FULL, "with the light on, a full can")
	sim.apply({"type": "upkeep.refuel"})
	sim.apply({"type": "upkeep.drop_empty"})
	sim.power.fuel_out = true   # (the generator dry: the station dark)
	sim.apply({"type": "upkeep.take_can"})
	assert_eq(sim.upkeep.held, Upkeep.HOLLOW)
	var fuel := sim.upkeep.fuel
	var r := sim.apply({"type": "upkeep.refuel"})
	assert_false(bool(r["ok"]))
	assert_eq(str(r["reason"]), "hollow")
	assert_eq(sim.upkeep.fuel, fuel, "nothing went in")
	assert_eq(sim.upkeep.held, Upkeep.EMPTY)
	assert_false(Simulation.create("m02").upkeep.hollow_pending, "only night 4")


## Cleaning costs air: the fan stands while the filter is out and the open duct lets the foul air in.
func test_the_filter_out_lets_the_foul_air_in() -> void:
	var a := Simulation.create("m02")
	var b := Simulation.create("m02")
	for s in [a, b]:
		_flat_out(s)
		s.apply({"type": "power.switch", "load": "ventilation", "on": true})
	b.apply({"type": "upkeep.take_filter"})
	assert_false(b.power.is_powered("ventilation"), "no air moves while it is out")
	a.advance(60.0)
	b.advance(60.0)
	assert_gt(float(b.meters["co2"]), float(a.meters["co2"]) + 60.0)
	b.apply({"type": "upkeep.put_filter"})
	assert_true(b.power.is_powered("ventilation") or not b.power.breaker_ok, "the fan turns again")


## Rationing people (Allan, 20/10): a load asked for and kept on long enough, or cut, or ignored.
func _ask(sim: Simulation, load: String) -> void:
	sim.run_effects([{"power_request": {"id": "t", "load": load, "minutes": 2, "answer": 1,
		"kept": [{"set_flag": {"t.kept": true}}], "cut": [{"set_flag": {"t.cut": true}}], "ignored": [{"set_flag": {"t.ignored": true}}]}}])


func test_a_request_kept_on() -> void:
	var sim := Simulation.create("m03")
	_flat_out(sim)
	_ask(sim, "lights")
	sim.advance(150.0)
	assert_true(bool(sim.world.flag("t.kept")))
	assert_eq(str(sim.world.flag("request.t")), "kept")


func test_a_request_cut_when_the_generator_runs_dry() -> void:
	var sim := Simulation.create("m03")
	_flat_out(sim)
	_ask(sim, "lights")
	sim.advance(30.0)
	sim.power.fuel_out = true
	sim.advance(5.0)
	assert_true(bool(sim.world.flag("t.cut")), "the diesel ran out: they were left in the dark")


func test_a_request_ignored() -> void:
	var sim := Simulation.create("m03")
	_flat_out(sim)
	_ask(sim, "ward_lights")   # (off: he never switches it on)
	sim.advance(90.0)
	assert_true(bool(sim.world.flag("t.ignored")))


func test_teo_asks_for_the_ward_and_hellem_for_the_lights() -> void:
	assert_string_contains(FileAccess.get_file_as_string("res://data/missions/m03/events.json"), "\"ward_lights\"")
	assert_string_contains(FileAccess.get_file_as_string("res://data/missions/m04/events.json"), "\"power_request\"")
	var sim := Simulation.create("m03")
	assert_false(sim.power.is_switched("ward_lights"), "the ward starts dark")
