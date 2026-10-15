extends GutTest
## Drives the real station scene headless: presses the in-world buttons and checks the
## Simulation reacts. Covers the UI → intent wiring the unit tests cannot see.

var station: Station


func before_each() -> void:
	Sim.new_game()
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	get_tree().paused = false
	Sim.fast_forward = false


func _buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	for n in root.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion():
			out.append(n)
	return out


func _button_with(root: Node, text: String) -> Button:
	for b in _buttons(root):
		if b.text.contains(text):
			return b
	return null


func _press(root: Node, text: String) -> void:
	var b := _button_with(root, text)
	assert_not_null(b, "button containing '%s'" % text)
	if b:
		assert_false(b.disabled, "'%s' is enabled" % text)
		b.pressed.emit()


func test_radio_answer_requires_tuning() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	radio._refresh(0.1)
	var answer := _button_with(radio._menu, StoryText.line("radio.answer"))
	assert_not_null(answer)
	assert_true(answer.disabled, "not tuned yet")
	radio.frequency = RadioConsole.MARA_FREQ
	radio._refresh(0.1)
	await wait_frames(1)
	_press(radio._menu, StoryText.line("radio.answer"))
	assert_true(Sim.sim.world.is_flag("mara.contacted"))


func test_radio_propose_route_with_evidence() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio.frequency = RadioConsole.MARA_FREQ   # she hears replies only on her frequency
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	Sim.intent({"type": "signal.observe", "id": "S03"})
	Sim.intent({"type": "signal.observe", "id": "S01"})
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	Sim.intent({"type": "radio.contest", "evidence": "S03"})
	Sim.intent({"type": "power.switch", "load": "sg_n2", "on": true})
	Sim.sim.advance(241.0)
	Sim.intent({"type": "signal.observe", "id": "S04"})
	radio._refresh(0.1)
	await wait_frames(1)
	_press(radio._menu, tr("radio.propose"))
	radio._refresh(0.1)
	await wait_frames(1)
	_press(radio._menu, tr("route.walkway"))
	radio._refresh(0.1)
	await wait_frames(1)
	_press(radio._menu, "S04")
	assert_eq(Sim.sim.mara.route_id, "walkway")


func test_bulletin_is_recorded_when_tuned() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio.frequency = RadioConsole.DC_FREQ
	radio._tuned_time = 0.0
	for i in 30:
		radio._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("S01"))


func test_power_rows_switch_loads_and_trip() -> void:
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	await wait_frames(1)
	var row := _button_with(power._rows, tr("power.sg_n2"))
	assert_not_null(row)
	row.toggled.emit(true)
	assert_true(Sim.sim.power.is_switched("sg_n2"))
	power._refresh(0.1)
	await wait_frames(1)
	var pump := _button_with(power._rows, tr("power.pump"))
	pump.toggled.emit(true)
	assert_true(Sim.sim.power.breaker_ok, "first press over capacity only warns")
	assert_false(Sim.sim.power.is_switched("pump"))
	pump.toggled.emit(true)
	assert_false(Sim.sim.power.breaker_ok, "pressed again: 12 U exceeded")
	_button_with(power._rows, tr("power.pump")).toggled.emit(false)
	Sim.sim.advance(30.0)
	power._reset_breaker()
	assert_true(Sim.sim.power.breaker_ok)


func test_watching_feeds_records_signals() -> void:
	var cams := station.consoles["cameras"] as CameraBank
	cams.on_focus_entered()
	for i in 25:
		cams._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("S02"))
	assert_true(Sim.sim.signals.is_discovered("S07"))
	assert_false(Sim.sim.signals.is_discovered("S13"), "no anomaly at 03:00")


func test_sensor_panel_reads_vibration() -> void:
	var sensors := station.consoles["sensors"] as SensorPanel
	sensors.on_focus_entered()
	for i in 25:
		sensors._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("S03"))


func test_tape_tracking_recovers_the_recording() -> void:
	var tapes := station.consoles["tapes"] as TapeDeckConsole
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	tapes._set_mode("tracking")
	tapes._tracking = tapes._target
	var before := Sim.sim.clock.time_s
	for i in 30:
		tapes._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("S08"))
	assert_gte(Sim.sim.clock.time_s - before, 360.0, "recovery costs 6 game minutes")


func test_robot_turns_the_valve() -> void:
	var robot_console := station.consoles["robot"] as RobotConsole
	var tunnel := robot_console.tunnel
	var robot := tunnel.robot
	# The tunnel lies under the station now (TunnelSet coordinates are its own).
	# On the tunnel floor beside the valve (it sits 0.45 m up on its line; the robot used to be put
	# 0.9 m under it, and since the rounded track rails it no longer pops up out of the floor).
	robot.global_position = tunnel.to_global(Vector3(TunnelSet.VALVE.x + 1.2, 0.0, TunnelSet.VALVE.z))
	robot.look_at(tunnel.to_global(Vector3(TunnelSet.VALVE.x, 0.0, TunnelSet.VALVE.z)), Vector3.UP)
	await wait_physics_frames(2)
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	robot_console.focus_input(e)
	# The valve opens when the arm's last pull lands (TunnelSet.work), not on the key press.
	assert_ne(Sim.sim.world.fact("tunel.valvula_v3"), "aberta", "nothing happens before the arm has turned it")
	await wait_until(func() -> bool: return Sim.sim.world.fact("tunel.valvula_v3") == "aberta", 90.0)
	assert_eq(Sim.sim.world.fact("tunel.valvula_v3"), "aberta")


func test_reading_the_works_log() -> void:
	var doc := station.consoles["works_log"] as DocumentProp
	doc._on_used(null)
	assert_true(Sim.sim.signals.is_discovered("S11"))
	await get_tree().create_timer(0.4).timeout   # the clipboard is picked up first
	assert_true(get_tree().paused, "reading pauses the clock")
	doc._reader.queue_free()
	get_tree().paused = false


func test_quick_save_and_load_round_trip() -> void:
	Sim.sim.advance(Sim.sim.time_until("03:10"))
	Sim.intent({"type": "signal.observe", "id": "S11"})
	assert_true(SaveSystem.save("test_slot"))
	var t := Sim.sim.clock.time_s
	Sim.new_game()
	assert_false(Sim.sim.signals.is_discovered("S11"))
	assert_true(SaveSystem.load_slot("test_slot"))
	assert_true(Sim.sim.signals.is_discovered("S11"))
	assert_almost_eq(Sim.sim.clock.time_s, t, 0.01)
	DirAccess.remove_absolute(SaveSystem.DIR + "test_slot.json")


func test_wait_button_stays_in_sync_after_menu_rebuilds() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio._refresh(0.1)
	await wait_frames(1)
	_button_with(radio._menu, tr("radio.wait")).toggled.emit(true)
	assert_true(Sim.fast_forward)
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))   # Mara calls: the menu is rebuilt
	radio._refresh(0.1)
	await wait_frames(1)
	assert_false(Sim.fast_forward, "someone speaks: the waiting stops, nothing is missed")
	assert_eq(_button_with(radio._menu, tr("radio.wait")).button_pressed, Sim.fast_forward, "button shows the real state")
	_button_with(radio._menu, tr("radio.wait")).toggled.emit(true)
	radio._menu_signature = ""
	radio._refresh(0.1)
	await wait_frames(1)
	assert_true(_button_with(radio._menu, tr("radio.wait")).button_pressed, "still in sync after a rebuild")


func test_reroute_from_the_radio_menu_while_she_waits_at_a_gate() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	Sim.intent({"type": "radio.propose", "route": "deck"})
	Sim.sim.advance(5.0)
	radio._refresh(0.1)
	await wait_frames(1)
	assert_not_null(_button_with(radio._menu, tr("radio.propose")), "can still propose another route")


func test_station_state_survives_save_and_load() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	var robot_console := station.consoles["robot"] as RobotConsole
	radio.frequency = 147.30
	robot_console.tunnel.robot.global_position = Vector3(0, 0, -20)
	assert_true(SaveSystem.save("test_station"))
	radio.frequency = 160.0
	robot_console.tunnel.robot.global_position = TunnelSet.DOCK
	assert_true(SaveSystem.load_slot("test_station"))
	assert_almost_eq(radio.frequency, 147.30, 0.001)
	assert_almost_eq(robot_console.tunnel.robot.global_position.z, -20.0, 0.01)
	DirAccess.remove_absolute(SaveSystem.DIR + "test_station.json")


func test_relay_log_reveals_a_missed_anomaly() -> void:
	var board := station.consoles["board"] as SignalBoard
	Sim.sim.advance(Sim.sim.time_until("03:26"))
	assert_false(Sim.sim.signals.is_discovered("S13"))
	board._refresh(0.1)
	assert_true(board._relay_log.visible)
	board._relay_log.pressed.emit()
	assert_true(Sim.sim.signals.is_discovered("S13"))


func test_an_inconclusive_analysis_says_what_is_missing() -> void:
	for id in ["S02", "S03"]:   # CAM-01 says the deck is intact, VS-N1 that it is not
		Sim.sim.signals.discover(id, Sim.sim.clock.time_s)
	var board := station.consoles["board"] as SignalBoard
	board._refresh(0.1)
	_button_with(board._conflicts, tr("board.analyze")).pressed.emit()
	board._refresh(0.1)
	assert_not_null(_button_with(board._conflicts, tr("board.verdict.open")), "the note says there is no conclusion")
	assert_string_contains(board._detail.text, tr("board.inconclusive"), "and the sheet says what it needs")
	assert_false(board._inspect.visible, "the sheet shows the analysis, not a card")


## Playtest 02 (item 3): the count beside each claim is spelled out, and the sheet says what it means
## ("two against one" rests on it).
func test_a_card_explains_its_independent_sources() -> void:
	for id in ["S01", "S02"]:
		Sim.sim.signals.discover(id, Sim.sim.clock.time_s)
	var board := station.consoles["board"] as SignalBoard
	board._selected = "S01"
	board._signature = ""
	board._refresh(0.1)
	assert_string_contains(board._detail.text, tr("board.sources_many") % 2, "S01 and S02 agree: two, until S01's metadata")
	assert_string_contains(board._detail.text, tr("board.support_note"))
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	board._signature = ""
	board._refresh(0.1)
	assert_false(board._detail.text.contains(tr("board.sources_many") % 2), "S01 copies S02: one source, not two")


## Playtest 02 (item 7): a card read at the board in focus is recorded as read (the radio's overpass
## warning waits for S07's).
func test_reading_a_card_at_the_board_records_it() -> void:
	Sim.sim.signals.discover("S07", Sim.sim.clock.time_s)
	var board := station.consoles["board"] as SignalBoard
	board._selected = "S07"
	board._refresh(0.5)
	assert_false(Sim.sim.world.is_flag("read.S07"), "not in focus: nobody is reading it")
	board.focused = true
	for i in 5:
		board._refresh(0.5)
	board.focused = false
	assert_true(Sim.sim.world.is_flag("read.S07"))


func test_cam02_tape_plays_and_records_s15() -> void:
	var tapes := station.consoles["tapes"] as TapeDeckConsole
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	tapes._show_set(tapes._yard_set)
	tapes._set_mode("yard")
	for i in 160:
		tapes._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("S15"))


func test_settings_remaps_a_key_and_keeps_the_controller() -> void:
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	await wait_frames(1)
	var b: Button = null
	for n in panel.find_children("*", "Button", true, false):
		if n.has_meta("action") and n.get_meta("action") == "flashlight":
			b = n
	assert_not_null(b)
	b.pressed.emit()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	panel._input(key)
	var has_g := false
	var has_pad := false
	for e in InputMap.action_get_events("flashlight"):
		has_g = has_g or (e is InputEventKey and e.physical_keycode == KEY_G)
		has_pad = has_pad or e is InputEventJoypadButton
	assert_true(has_g, "G now toggles the flashlight")
	assert_true(has_pad, "controller binding kept")
	var repeater_f := false
	var repeater_g := false
	for e in InputMap.action_get_events("robot_repeater"):
		repeater_f = repeater_f or (e is InputEventKey and e.physical_keycode == KEY_F)
		repeater_g = repeater_g or (e is InputEventKey and e.physical_keycode == KEY_G)
	assert_true(repeater_f and not repeater_g, "G was the repeater's: the two keys swapped")
	# A second key stays: forward moves from W to I, the up arrow still works.
	for n in panel.find_children("*", "Button", true, false):
		if n.has_meta("action") and n.get_meta("action") == "move_forward":
			b = n
	b.pressed.emit()
	key = InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	panel._input(key)
	var keys: Array[int] = []
	for e in InputMap.action_get_events("move_forward"):
		if e is InputEventKey:
			keys.append(e.physical_keycode)
	assert_eq(keys, [KEY_I, KEY_UP], "I first, the arrow kept, W gone")
	Settings.reset_controls()


func test_player_has_a_body_that_walks_and_runs() -> void:
	var body := station.player.body
	assert_not_null(body)
	body.drive(Vector3.ZERO, 0.1)
	assert_eq(body._clip, PlayerBody._pose("LOW_IDLE"), "standing, the flashlight off at his side")
	body.drive(Vector3(0, 0, -1.5), 0.1)
	assert_eq(body._clip, PlayerBody._pose("LOW_WALK"))
	body.drive(Vector3(0, 0, -3.4), 0.1)
	assert_eq(body._clip, PlayerBody.RUN)
	body.drive(Vector3(0, 0, 1.5), 0.1)
	assert_lt(body._players[0].speed_scale, 0.0, "walking backwards plays the walk in reverse")
	# Switched on, with room ahead: his Meshy poses holding it up (no arm bent by code).
	body.hold_light(Transform3D.IDENTITY, 70.0, 5.0, 5.0, true, 0.1)
	body.drive(Vector3.ZERO, 0.1)
	assert_eq(body._clip, PlayerBody._pose("TORCH_IDLE"))
	body.drive(Vector3(0, 0, -1.5), 0.1)
	assert_eq(body._clip, PlayerBody._pose("TORCH_WALK"))
	body.hold_light(Transform3D.IDENTITY, 70.0, 0.1, 5.0, true, 0.1)   # (a wall right in front)
	body.drive(Vector3.ZERO, 0.1)
	assert_eq(body._clip, PlayerBody._pose("LOW_IDLE"), "no room to hold it up: down at his side")


func test_mara_walks_in_through_the_blast_door() -> void:
	var arrival := station._arrival
	arrival.arrive("walkway", false)
	await wait_seconds(4.5)
	assert_lt(arrival.door_pivot.rotation_degrees.y, -80.0, "door swung open (out into the corridor, on its hinges)")
	await wait_seconds(2.0)
	assert_lt(arrival._mara.position.x, MaraArrival.VESTIBULE_FROM.x - 0.5, "she is walking in")
