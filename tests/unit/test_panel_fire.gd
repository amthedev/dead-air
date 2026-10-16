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
	sim.fire.update(200.0, sim.power)
	sim.power.breaker_ok = true
	sim.power._trip()
	assert_false(sim.fire.burning(), "minutes apart: they had cooled")


func test_burning_blocks_the_reset_and_spreads_left_alone() -> void:
	var sim := Simulation.create("m01")
	sim.fire.heat = 0.9
	sim.power._trip()
	assert_false(bool(sim.apply({"type": "power.reset_breaker"})["ok"]), "no reset while it burns")
	sim.fire.update(PanelFire.SPREAD_AFTER + 1.0, sim.power)
	assert_false(sim.power.generator_on, "left alone it takes the generator down")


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
