extends GutTest


func test_parse_and_format() -> void:
	assert_eq(MissionClock.parse("03:24"), 3 * 3600.0 + 24 * 60.0)
	assert_eq(MissionClock.parse("03:24:20"), 3 * 3600.0 + 24 * 60.0 + 20.0)
	assert_eq(MissionClock.format(MissionClock.parse("04:12")), "04:12")
	assert_eq(MissionClock.format(MissionClock.parse("04:12:05"), true), "04:12:05")


func test_is_after() -> void:
	var clock := MissionClock.new()
	clock.time_s = MissionClock.parse("03:40")
	assert_true(clock.is_after("03:40"))
	assert_false(clock.is_after("03:41"))


func test_simulation_step_scales_real_time() -> void:
	var sim := Simulation.create("m01")
	var start := sim.clock.time_s
	sim.step(10.0)
	assert_almost_eq(sim.clock.time_s - start, 20.0, 0.001)
