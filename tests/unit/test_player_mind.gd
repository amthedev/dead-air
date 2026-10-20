extends GutTest
## PlayerMind: the dark, the air and the flashlight's battery on the operator (Allan, 16/10).


func test_the_dark_builds_up_and_light_brings_him_back() -> void:
	var m := PlayerMind.new()
	# (Allan, 18/10: harder; it builds in about seventy seconds)
	m.update(15.0, true, false, 0.0)
	assert_eq(m.stage(), 0, "a quarter of a minute in the dark: nothing yet")
	m.update(10.0, true, false, 0.0)
	assert_eq(m.stage(), 1, "under half a minute: he hears things")
	m.update(20.0, true, false, 0.0)
	assert_gte(m.stage(), 2, "three quarters of a minute: he sees things")
	m.update(30.0, true, false, 0.0)
	m.update(30.0, false, false, 0.0)
	assert_eq(m.stage(), 0, "light: gone")


func test_foul_air_follows_the_co2_and_speeds_the_dread() -> void:
	var m := PlayerMind.new()
	m.update(1.0, false, false, 500.0)
	assert_eq(m.air, 0.0, "the first ten minutes without ventilation: nothing")
	m.update(1.0, false, false, 1500.0)
	assert_eq(m.air, 1.0)
	var calm := PlayerMind.new()
	calm.update(60.0, true, false, 0.0)
	var foul := PlayerMind.new()
	foul.update(60.0, true, false, 1500.0)
	assert_gt(foul.dread, calm.dread, "bad air makes the dark worse")


func test_the_battery_drains_with_the_light_and_charges_only_in_its_charger() -> void:
	var m := PlayerMind.new()
	m.update(PlayerMind.LOW, false, false, 0.0)
	assert_eq(m.battery, 100.0, "off: nothing drawn")
	m.update(600.0, false, true, 0.0)
	assert_true(m.flashlight_dead(), "ten minutes on: flat (it lasts six)")
	assert_eq(m.beam_strength(0.0), 0.0)
	m.update(30.0, false, false, 0.0)
	assert_true(m.flashlight_dead(), "it does not come back by itself")
	m.charging = true
	m.update(60.0, false, false, 0.0)
	assert_eq(m.battery, 100.0, "a minute in the charger: full")


func test_a_save_keeps_the_mind() -> void:
	var sim := Simulation.create("m02")
	sim.mind.battery = 42.0
	sim.mind.dread = 0.6
	var copy := Simulation.create("m02")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_eq(copy.mind.battery, 42.0)
	assert_almost_eq(copy.mind.dread, 0.6, 0.001)
