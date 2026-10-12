extends GutTest
## Things the player uses move (Allan: "items we interact with should be animated"): meters follow
## the simulation, lamps swing after a jolt, a document is picked up before it is read.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	get_tree().paused = false


func test_radio_meters_drop_when_the_radio_loses_power() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio._refresh(0.1)
	assert_gt(radio._vu[2].value, 0.0, "the transmitter meter shows power")
	Sim.intent({"type": "power.switch", "load": "radio", "on": false})
	radio._refresh(0.1)
	for g in radio._vu:
		assert_eq(g.value, 0.0)
		assert_false(g.lit)


func test_power_panel_lamps_follow_the_loads() -> void:
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	var lit_before := power._lamps.filter(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier > 0.0).size()
	Sim.intent({"type": "power.switch", "load": "lights", "on": false})
	power._refresh(0.1)
	var lit_after := power._lamps.filter(func(m: StandardMaterial3D) -> bool: return m.emission_energy_multiplier > 0.0).size()
	assert_eq(lit_after, lit_before - 1)


func test_a_jolt_swings_the_pendants() -> void:
	station.jolt(1.0)
	for i in 10:
		station._animate_machines(Sim.sim, 0.05)
	var swinging := 0
	for light in station._room_lights:
		var pivot := light.get_parent().get_parent() as Node3D
		if pivot and pivot.has_meta("pendant") and absf(pivot.rotation.x) > 0.001:
			swinging += 1
	assert_gt(swinging, 0)


func test_reading_picks_the_clipboard_up_and_puts_it_back() -> void:
	var doc := station.consoles["works_log"] as DocumentProp
	doc._on_used(null)
	await get_tree().create_timer(0.4).timeout   # runs while the reader pauses the tree
	assert_gt(doc._held.position.y, 0.1, "lifted towards the reader")
	doc._reader.queue_free()
	get_tree().paused = false
	await get_tree().create_timer(0.6).timeout
	assert_almost_eq(doc._held.position.y, 0.0, 0.01, "put back on the desk")


func test_articulated_parts_follow_the_simulation() -> void:
	var power := station.consoles["power"] as PowerConsole
	assert_eq(power._switches.filter(func(n: Node3D) -> bool: return n != null).size(), 10, "ten toggles cut out of the panel")
	assert_not_null(power._main_lever)
	for i in 30:
		power._refresh(0.1)
	var ids := Sim.sim.power.ids()
	var on_switch := power._switches[ids.find("lights")]
	assert_almost_eq(float(on_switch.get_meta("angle")), PowerConsole.SWITCH_ON, 1.0, "a switched-on load's toggle is up")
	Sim.intent({"type": "power.switch", "load": "lights", "on": false})
	for i in 30:
		power._refresh(0.1)
	assert_almost_eq(float(on_switch.get_meta("angle")), 0.0, 1.0, "and drops when it is switched off")
	var radio := station.consoles["radio"] as RadioConsole
	radio.frequency = RadioConsole.BAND_MAX
	for i in 40:
		radio._refresh(0.1)
	assert_lt(float(radio._knob.get_meta("angle")), -1000.0, "the tuning knob turned with the frequency")


func test_operator_hands_work_the_consoles() -> void:
	# Allan: "as I drive the robot, our character should be moving his hands".
	var player := station.player
	var rc := station.consoles["robot"] as RobotConsole
	player.enter_focus(rc)
	await wait_seconds(0.6)
	assert_true(player.arms.visible, "the arms show at a console")
	var grips: Dictionary = rc.hand_targets(player.camera.global_transform)
	for i in 2:
		var side: String = ["left", "right"][i]
		assert_true(grips.has(side), "%s hand on its lever" % side)
		assert_lt(player.arms._targets[i].global_position.distance_to(grips[side]), 0.12, "%s wrist over the grip" % side)
	player.exit_focus()
	assert_false(player.arms.visible, "and go away with the camera")
	# The radio: turning the dial sends the right hand to the knob for a moment.
	var radio := station.consoles["radio"] as RadioConsole
	assert_false(radio.is_reaching("right"))
	radio.tune_by(0.05)
	assert_true(radio.is_reaching("right"))
	assert_true(radio.hand_targets(Transform3D()).has("right"))
	# Camera bank: leaning in on a feed tips the joystick forward.
	var bank := station.consoles["cameras"] as CameraBank
	bank._toggle_zoom(1)
	for i in 30:
		bank._refresh(0.1)
	assert_almost_eq(float(bank._stick.get_meta("angle")), -CameraBank.STICK_LEAN, 1.0)


func test_signal_board_is_a_wall_of_papers() -> void:
	var board := station.consoles["board"] as SignalBoard
	for id in ["S01", "S02", "S03"]:
		Sim.intent({"type": "signal.observe", "id": id})
	board._refresh(0.1)
	await wait_frames(1)
	assert_true(board._card_at.has("S01") and board._card_at.has("S03"), "one pinned card per signal")
	assert_true(board.screens[0].paper, "printed on paper, not a CRT")
	assert_eq(board.power_load, "", "paper needs no power")


func test_map_is_paper_on_a_desk() -> void:
	var map := station.consoles["map"] as MapTable
	assert_true(map.screens[0].paper)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(100, 78 + 30 * 1 + 10) * map._view.scale_to   # second route in the margin
	map._view._gui_input(click)
	assert_eq(map._view.selected, MapTable.MapView.ROUTES[1], "the route is gone over in red pencil")
