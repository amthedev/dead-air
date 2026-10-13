extends GutTest


func test_battery_drains_while_driving_and_charges_on_dock() -> void:
	var robot := RobotModel.new()
	robot.docked = false
	robot.moving = true
	robot.update(720.0, false)
	assert_almost_eq(robot.battery, 100.0 - 720.0 * (RobotModel.DRAIN_MOVING + RobotModel.DRAIN_IDLE), 0.01)
	robot.update(100000.0, false)
	assert_true(robot.is_dead())
	robot.docked = true
	robot.update(60.0, false)
	assert_eq(robot.battery, 0.0, "no charge without power")
	robot.update(60.0, true)
	assert_gt(robot.battery, 0.0)


func test_signal_falls_with_distance_bends_and_eco() -> void:
	assert_almost_eq(RobotModel.signal_strength(0.0, 0, false), 1.0, 0.001)
	assert_lt(RobotModel.signal_strength(100.0, 0, false), RobotModel.signal_strength(50.0, 0, false))
	assert_lt(RobotModel.signal_strength(50.0, 2, false), RobotModel.signal_strength(50.0, 0, false))
	assert_eq(RobotModel.signal_strength(10.0, 0, true), 0.0)
	assert_eq(RobotModel.signal_strength(500.0, 0, false), 0.0)


func test_latency_grows_as_signal_drops() -> void:
	assert_eq(RobotModel.latency(1.0), 0.0)
	assert_almost_eq(RobotModel.latency(0.0), RobotModel.MAX_LATENCY, 0.001)


func test_infrared_costs_less_than_the_headlight_and_is_saved() -> void:
	var drained := {}
	for mode in ["off", "lamp", "ir"]:
		var robot := RobotModel.new()
		robot.docked = false
		robot.light = mode == "lamp"
		robot.infrared = mode == "ir"
		robot.update(600.0, false)
		drained[mode] = 100.0 - robot.battery
	assert_lt(drained["off"], drained["ir"], "the infrared LEDs draw something")
	assert_lt(drained["ir"], drained["lamp"], "but less than the white headlight")
	var saved := RobotModel.new()
	saved.infrared = true
	var back := RobotModel.new()
	back.from_dict(saved.to_dict())
	assert_true(back.infrared)
	var old := saved.to_dict()
	old.erase("infrared")   # saves from before the infrared mode
	back.from_dict(old)
	assert_false(back.infrared)
