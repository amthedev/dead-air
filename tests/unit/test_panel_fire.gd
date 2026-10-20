extends GutTest
## PanelFire: only overloading the board sets the panel on fire; the extinguisher puts it out.


func test_one_trip_does_not_burn_two_quick_ones_do() -> void:
	var sim := Simulation.create("m01")
	sim.power._trip()
	assert_false(sim.fire.burning(), "one trip: the contacts heat, nothing more")
	sim.advance(5.0)
	sim.power.breaker_ok = true
	sim.power._trip()
	assert_true(sim.fire.burning(), "tripped again before they cooled: the panel catches fire")


func test_contacts_cool_between_trips() -> void:
	var sim := Simulation.create("m01")
	sim.power._trip()
	sim.fire.update(400.0, sim.power)   # (over 6 min apart)
	sim.power.breaker_ok = true
	sim.power._trip()
	assert_false(sim.fire.burning(), "minutes apart: they had cooled")


func test_burning_blocks_the_reset_and_spreads_left_alone() -> void:
	var sim := Simulation.create("m01")
	sim.fire.heat = 0.9
	sim.power._trip()
	assert_false(bool(sim.apply({"type": "power.reset_breaker"})["ok"]), "no reset while it burns")
	sim.fire.update(PanelFire.SPREAD_AFTER + 1.0, sim.power)
	assert_true(sim.power.generator_on, "the generator runs on (it used to go down: no way back on night 1)")
	assert_true(sim.fire.spread_done)


func test_the_extinguisher_puts_it_out() -> void:
	var sim := Simulation.create("m01")
	sim.fire.heat = 0.9
	sim.power._trip()
	var out := false
	for i in 60:
		out = bool(sim.apply({"type": "fire.spray", "dt": 0.1})["out"]) or out
	assert_true(out)
	assert_false(sim.fire.burning())
	assert_eq(sim.fire.heat, 0.0, "its contacts cold again")


func test_a_save_keeps_the_fire() -> void:
	var sim := Simulation.create("m01")
	sim.fire.heat = 0.9
	sim.power._trip()
	var copy := Simulation.create("m01")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_true(copy.fire.burning())


## A trip the night makes itself (the phantom load, the ENSAIO) never heats the panel (R2 review).
func test_the_nights_own_trips_do_not_set_it_on_fire() -> void:
	var sim := Simulation.create("m02")
	for i in 4:
		sim.power.breaker_ok = true
		sim.power.trip()
	assert_eq(sim.fire.heat, 0.0)
	assert_false(sim.fire.burning())


## Left burning, its smoke fouls the air where there is air to foul.
func test_spreading_fills_the_station_with_smoke() -> void:
	var sim := Simulation.create("m02")
	sim.fire.heat = 0.9
	sim.power._trip()
	sim.fire.update(PanelFire.SPREAD_AFTER + 1.0, sim.power)
	assert_gte(float(sim.meters["co2"]), 1200.0)


## Hellem's reset does not bring the power back over a burning panel.
func test_hellem_does_not_reset_a_burning_panel() -> void:
	var sim := Simulation.create("m02")
	sim.fire.heat = 0.9
	sim.power._trip()
	sim.run_effects([{"reset_breaker": true}])
	assert_false(sim.power.breaker_ok)


## Allan, 18/10: easier to set off. Contacts a trip has heated keep heating at full capacity; a cold
## panel at full capacity does not (nights 4 and 5 open at 12 of 12 U).
func test_full_load_heats_only_contacts_a_trip_has_heated() -> void:
	var cold := Simulation.create("m04")
	cold.power.generator_on = true
	cold.power.generator_warm = 999.0
	assert_gte(cold.power.demand(), cold.power.capacity)
	cold.fire.update(600.0, cold.power)
	assert_eq(cold.fire.heat, 0.0, "cold at 12 of 12: nothing")
	var hot := Simulation.create("m04")
	hot.power.generator_on = true
	hot.power.generator_warm = 999.0
	hot.fire.heat = PanelFire.TRIP_HEAT
	for i in 120:
		hot.fire.update(1.0, hot.power)
	assert_true(hot.fire.burning(), "after a trip, two minutes flat out: on fire")
