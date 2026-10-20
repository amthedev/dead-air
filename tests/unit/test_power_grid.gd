extends GutTest

var grid: PowerGrid


func before_each() -> void:
	grid = PowerGrid.new()
	grid.setup(MissionData.load_mission("m01").power)


func test_default_loads_leave_two_units_free() -> void:
	assert_eq(grid.capacity, 12)
	assert_eq(grid.demand(), 10)
	assert_eq(grid.free_units(), 2)


func test_overload_trips_breaker_and_reset_needs_room() -> void:
	watch_signals(grid)
	assert_eq(grid.set_switch("pump", true), "tripped")
	assert_signal_emitted(grid, "breaker_tripped")
	assert_false(grid.is_powered("radio"), "everything is dark while tripped")
	assert_true(grid.is_switched("radio"), "levers keep their position")
	grid.update(30.0)
	assert_false(grid.reset_breaker(), "still over capacity")
	grid.set_switch("cam01", false)
	assert_true(grid.reset_breaker())
	assert_true(grid.is_powered("pump"))
	assert_true(grid.is_powered("radio"))


func test_pulse_load_switches_itself_off() -> void:
	watch_signals(grid)
	grid.set_switch("gate_walkway", true)
	grid.update(30.0)
	assert_true(grid.is_powered("gate_walkway"))
	grid.update(31.0)
	assert_false(grid.is_switched("gate_walkway"))
	assert_signal_emitted_with_parameters(grid, "pulse_finished", ["gate_walkway"])


func test_warmup() -> void:
	grid.set_switch("sg_n2", true)
	assert_true(grid.is_powered("sg_n2"))
	assert_false(grid.is_ready("sg_n2"))
	grid.update(239.0)
	assert_false(grid.is_ready("sg_n2"))
	grid.update(1.0)
	assert_true(grid.is_ready("sg_n2"))
	grid.set_switch("sg_n2", false)
	grid.set_switch("sg_n2", true)
	assert_false(grid.is_ready("sg_n2"), "warmup restarts after a power cut")


func test_ventilation_restarts_and_sheds_the_newest_low_priority_load() -> void:
	watch_signals(grid)
	grid.set_switch("ventilation", false)
	# The robot charger now draws two units, so drop one camera to leave enough room for
	# both loads before ventilation's higher-priority automatic restart.
	grid.set_switch("cam03", false)
	assert_eq(grid.set_switch("pump", true), "ok")
	assert_eq(grid.set_switch("robot_charger", true), "ok")
	assert_eq(grid.demand(), 12)
	grid.update(599.0)
	assert_false(grid.is_switched("ventilation"))
	grid.update(1.0)
	assert_true(grid.is_switched("ventilation"))
	assert_true(grid.breaker_ok, "a priority restart sheds instead of tripping")
	assert_signal_emit_count(grid, "load_shed", 1)
	assert_eq(get_signal_parameters(grid, "load_shed", 0), ["robot_charger"], "newest first")
	assert_true(grid.is_switched("pump"), "the older load keeps running")
	assert_true(grid.is_switched("lights"), "older loads keep running")
	assert_false(grid.is_switched("cam03"), "the camera left off to make room stays off")
	assert_eq(grid.demand(), 12)


func test_round_trip() -> void:
	grid.set_switch("sg_n2", true)
	grid.update(100.0)
	var copy := PowerGrid.new()
	copy.setup(MissionData.load_mission("m01").power)
	copy.from_dict(JSON.parse_string(JSON.stringify(grid.to_dict())))
	assert_eq(copy.to_dict(), grid.to_dict())
	assert_almost_eq(copy.warmup_left("sg_n2"), 140.0, 0.001)
