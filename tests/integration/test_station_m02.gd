extends GutTest
## Chapter 2 in the real station scene (CHAPTER_02): the recorder, the intercom errands and Mara
## walking to them, the feeder switches, Teo on 151.10, the cable tag, the shelf and Sala K.

var station: Station


var _hints_was: Variant


func before_each() -> void:
	_hints_was = Settings._cfg.get_value("game", "hints", null)
	Settings._cfg.set_value("game", "hints", 2)   # (these tests are about the full hints)
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	if _hints_was == null:
		if Settings._cfg.has_section_key("game", "hints"):
			Settings._cfg.erase_section_key("game", "hints")
	else:
		Settings._cfg.set_value("game", "hints", _hints_was)
	get_tree().paused = false
	Sim.fast_forward = false


func _button_with(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and (b as Button).text.contains(text):
			return b
	return null


func test_chapter_two_station_layout() -> void:
	assert_true(station.consoles.has("recorder"))
	assert_true(station.consoles.has("plan"))
	assert_true(station.consoles.has("works_log"), "the works log read on night 1 is still on the desk (the persistent world)")
	assert_not_null(station.get_node_or_null("Hellem"), "Hellem is inside the station")
	assert_not_null(station.get_node_or_null("KDoor"))


func test_watching_the_recorder_records_k2() -> void:
	Sim.sim.advance(Sim.sim.time_until("01:31"))
	var recorder := station.consoles["recorder"] as RecorderConsole
	recorder.focused = true
	for i in 40:
		recorder._refresh(1.0)   # 2 game seconds each
	assert_true(Sim.sim.signals.is_discovered("K2"))


func test_no_console_asks_for_another_chapters_signals() -> void:
	# Playtest 13/10: 2991 refused "signal.observe" on night 2, each one kept in the save: chapter 1's
	# S03/S04 from the chart recorder (every frame it was watched), S14 from the grid board, S05 from
	# the map table.
	var sensors := station.consoles["sensors"] as SensorPanel
	sensors.on_focus_entered()
	for i in 120:   # 12 s of attention, 24 s of mission time
		Sim.sim.advance(0.2)
		sensors._refresh(0.1)
	sensors.on_focus_exited()
	var cams := station.consoles["cameras"] as CameraBank
	cams.on_focus_entered()
	for i in 40:
		cams._refresh(0.1)
	cams.on_focus_exited()
	var map := station.consoles["map"] as MapTable
	map.on_focus_entered()
	map.on_focus_exited()
	for area in station.find_children("*", "Interactable", true, false):
		if (area as Interactable).prompt_key == "sector.read":
			(area as Interactable).use(null)
	var undefined: Array[String] = []
	for entry in Sim.sim.intent_log:
		var intent: Dictionary = entry["intent"]
		if str(intent.get("type", "")) == "signal.observe" and not Sim.sim.signals.is_defined(str(intent["id"])):
			undefined.append(str(intent["id"]))
	assert_eq(undefined, [] as Array[String], "no intent asks for a signal night 2 does not define")


func test_every_analyze_press_answers_on_the_board() -> void:
	# Playtest 13/10: ANALYZE pressed four times in a second on "CAM-03 power" and on "Room K"; the
	# board seemed to do nothing.
	for id in ["K0", "K5"]:
		Sim.intent({"type": "signal.observe", "id": id})
	var board := station.consoles["board"] as SignalBoard
	board._refresh(0.1)
	var stamp := _button_with(board._conflicts, tr("board.analyze"))
	assert_not_null(stamp, "the Room K conflict has its ANALYZE stamp")
	var logged := Sim.sim.intent_log.size()
	stamp.pressed.emit()
	stamp.pressed.emit()   # a double click
	board._refresh(0.1)
	assert_eq(Sim.sim.intent_log.size(), logged + 1, "two presses, one analysis")
	var verdict := _button_with(board._conflicts, tr("board.verdict.noted"))
	assert_not_null(verdict, "the stamp turned into the verdict")
	assert_string_contains(board._detail.text, tr("m02.hint.sala_k"), "the sheet shows what the analysis found")
	verdict.pressed.emit()
	board._refresh(0.1)
	assert_eq(Sim.sim.intent_log.size(), logged + 1, "nothing new on it: the same answer, no new intent")
	assert_string_contains(board._detail.text, tr("m02.hint.sala_k"))


func test_a_deduction_shows_on_the_note_and_the_sheet() -> void:
	Sim.sim.advance(Sim.sim.time_until("01:31"))
	for id in ["K0", "K2"]:
		Sim.sim.signals.discover(id, Sim.sim.clock.time_s)
	var board := station.consoles["board"] as SignalBoard
	board._refresh(0.1)
	_button_with(board._conflicts, tr("board.analyze")).pressed.emit()
	board._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("K3"))
	assert_not_null(_button_with(board._conflicts, tr("board.verdict.deduced") % "K3"))
	assert_string_contains(board._detail.text, tr("board.result.deduced") % "K3")
	assert_string_contains(board._detail.text, tr("sig.K3.short"))
	assert_false(board._detail.text.contains(tr("board.sources_many") % 2), "the deduction is not a second source")


func test_intercom_errand_sends_mara_to_the_power_room() -> void:
	Sim.sim.signals.discover("K1", Sim.sim.clock.time_s)   # (her errands about it open once the extra load is seen)
	var radio := station.consoles["radio"] as RadioConsole
	radio._menu_state = "tasks"
	radio._refresh(0.1)
	await wait_frames(1)
	var hold := _button_with(radio._menu, tr("task.feeder_b_off"))
	assert_not_null(hold)
	hold.pressed.emit()
	assert_eq(str(Sim.sim.task.get("id", "")), "feeder_b_off")
	var mara := station.get_node("Hellem") as MaraActor
	var start := mara.global_position
	for i in 30:
		mara._process(0.1)
	assert_gt(mara.global_position.distance_to(start), 1.0, "she is on her way")


func test_power_console_feeders_and_recloser() -> void:
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	(power._feeder_buttons["B"] as Button).toggled.emit(false)
	assert_false(Sim.sim.power.feeder_on["B"])
	Sim.sim.advance(7.0)
	assert_true(Sim.sim.power.feeder_on["B"], "alone, the recloser shuts B again")
	assert_false((power._feeder_buttons["k"] as Button).visible, "S-49 is unknown until its tag is read")


func test_power_console_reads_the_ammeter() -> void:
	Sim.sim.advance(Sim.sim.time_until("01:31"))
	var power := station.consoles["power"] as PowerConsole
	power.focused = true
	for i in 30:
		power._refresh(0.1)
	assert_true(Sim.sim.signals.is_discovered("K1"))


func test_teo_is_heard_on_151_10() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	Sim.sim.advance(Sim.sim.time_until("02:00:10"))
	radio.frequency = RadioConsole.TEO_FREQ
	radio._tuned_time = 0.0
	radio._refresh(2.0)
	assert_eq(int(Sim.sim.world.flag("teo.heard")), 1)


func test_tag_and_shelf_reveal_the_welded_door() -> void:
	for area in station.find_children("*", "Interactable", true, false):
		var it := area as Interactable
		if it.prompt_key in ["station.k_tag.read", "station.shelf_gap"]:
			it.use(null)
	assert_true(Sim.sim.signals.is_discovered("K4"))
	assert_true(Sim.sim.signals.is_discovered("K5"), "seen through the gap behind the shelf")
	var shelf := station.get_node("Shelf2") as Node3D
	var grip := shelf.get_node("Grip") as ShelfGrip
	var before := shelf.position
	assert_true(grip.interactable.enabled, "after the look, its upright can be taken hold of")
	for i in 120:   # nobody touches it, looked at or not: it never moves by itself (Allan 17/10)
		station._process(0.1)
	assert_almost_eq(shelf.position.distance_to(before), 0.0, 0.001, "it stays against the wall")
	assert_false(Sim.sim.world.is_flag("k49.found"))
	# The operator steps up to it; nothing moves until both gloves are closed on the upright.
	station.player.enter_focus(grip)
	for i in 10:
		station._step_shelf(0.05)
	assert_almost_eq(shelf.position.distance_to(before), 0.0, 0.001, "no hand on it yet: it does not move")
	grip.set_hand_contact("left", true)
	grip.set_hand_contact("right", true)
	grip._refresh(0.1)
	assert_eq(station._shelf_move, "", "not before the gloves have had time to get there (ShelfGrip.SETTLE)")
	grip._refresh(ShelfGrip.SETTLE)   # (the reach's time gone by: it takes hold)
	for i in 400:
		station._step_shelf(0.05)
		if station._shelf_move == "out":
			break
	assert_eq(station._shelf_move, "out", "dragged all the way to its corner")
	assert_gt(shelf.position.distance_to(before), 0.5, "the shelf stands away from the door")
	assert_true(Sim.sim.world.is_flag("k49.found"), "the door is found (locks: k49_shelf)")
	assert_false(grip.interactable.enabled, "nothing more to take hold of once it is out (playtest 03)")
	assert_null(station.player.console, "he lets go of it in its corner")


func test_the_shelf_stops_when_the_operator_lets_go() -> void:
	(station.get_node("ShelfGap") as Interactable).use(null)   # the look
	var shelf := station.get_node("Shelf2") as Node3D
	var grip := shelf.get_node("Grip") as ShelfGrip
	station.player.enter_focus(grip)
	grip.set_hand_contact("left", true)
	grip.set_hand_contact("right", true)
	grip._refresh(ShelfGrip.SETTLE + 0.1)
	for i in 40:
		station._step_shelf(0.05)
	station.player.exit_focus()   # lets go part way
	assert_gt(station._shelf_e, 0.01, "it had started to move with him")
	grip.set_hand_contact("left", false)
	grip.set_hand_contact("right", false)
	for i in 120:
		station._step_shelf(0.05)
	var at := shelf.position
	for i in 120:
		station._step_shelf(0.05)
	assert_ne(station._shelf_move, "out", "it drags to a stop without him")
	assert_almost_eq(shelf.position.distance_to(at), 0.0, 0.001, "and does not go on by itself")
	assert_false(Sim.sim.world.is_flag("k49.found"))
	assert_true(grip.interactable.enabled, "it can be taken up again")


func test_robot_finds_sala_k_and_the_loop_tape() -> void:
	var robot_console := station.consoles["robot"] as RobotConsole
	var tunnel := robot_console.tunnel
	var robot := tunnel.robot
	robot.global_position = tunnel.to_global(Vector3(-9.6, 0, TunnelSet.K_DUCT_Z))
	robot.look_at(tunnel.to_global(Vector3(TunnelSet.K_RACK.x, 0, TunnelSet.K_RACK.z)), Vector3.UP)
	await wait_physics_frames(2)
	robot_console._refresh(0.1)
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	robot_console.focus_input(e)
	# K6 comes when the jaws close on the rack's tape (TunnelSet.work), not on the key press.
	await wait_until(func() -> bool: return Sim.sim.signals.is_discovered("K6"), 60.0)
	assert_true(Sim.sim.signals.is_discovered("K6"))
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	var tapes := station.consoles["tapes"] as TapeDeckConsole
	tapes._refresh(0.1)
	assert_not_null(_button_with(tapes._list, tr("tapes.k_loop")))


func test_hellem_sits_when_idle_and_gets_up_for_an_errand() -> void:
	var hellem := station.get_node("Hellem") as MaraActor
	for i in 100:
		hellem._process(0.1)
	assert_eq(hellem._sitting, "sat", "nothing to do: she sits in her chair")
	var start := hellem.global_position
	Sim.sim.signals.discover("K1", Sim.sim.clock.time_s)
	Sim.intent({"type": "mara.task", "task": "feeder_b_off"})
	for i in 25:
		hellem._process(0.1)
	assert_true(hellem._sitting in ["up", ""], "she gets up first")
	assert_lt(hellem.global_position.distance_to(start), 0.05, "still at her chair while standing up")
	for i in 40:
		hellem._process(0.1)
	assert_eq(hellem._sitting, "")
	assert_gt(hellem.global_position.distance_to(start), 1.0, "then on her way")


func test_hellem_gestures_on_the_intercom() -> void:
	var hellem := station.get_node("Hellem") as MaraActor
	hellem.on_line("m02.mara.panel_ready", true)
	assert_eq(hellem._once, "x/Talk_with_Hands_Open", "by the player she talks with her hands")
	hellem._once = ""
	hellem._at = "panel"
	hellem.on_line("m02.mara.panel_ready", true)
	assert_eq(hellem._once, "x/Phone_Call_Gesture", "at the panel she uses her radio")


func test_bad_air_knocks_hellem_down_away_from_her_chair() -> void:
	var hellem := station.get_node("Hellem") as MaraActor
	hellem._at = "panel"
	hellem.global_position = MaraActor.SPOTS["panel"]["pos"]
	Sim.sim.meters["co2"] = 2000.0
	for i in 40:
		hellem._process(0.1)
	assert_eq(hellem._down, "lying", "she collapses where she stands")
	Sim.sim.meters["co2"] = 400.0
	for i in 60:
		hellem._process(0.1)
	assert_eq(hellem._down, "", "and gets up once the air clears")


## Playtest 03: nothing told the player where the Sala K duct was. Once the welded door is found
## (K5), Hellem says it on the intercom (west wall, ~12 m from the base, on the left), once; the
## objective's tunnel step says it too, and the robot's distance reads "BASE n m", not a bare "n m".
## R3 review, 17/10: she no longer names the duct by herself (the cable on the tunnel wall is the
## clue); only a hint, when the player is stuck, points there.
func test_the_k_duct_is_not_given_away_when_the_door_is_found() -> void:
	var lines: Array[String] = []
	Sim.sim.line_requested.connect(func(key: String, _h: bool) -> void: lines.append(key))
	Sim.sim.signals.discover("K5", Sim.sim.clock.time_s)
	Sim.sim.advance(2.0)
	Sim.sim.advance(2.0)
	assert_eq(lines.count("m02.mara.k_duct"), 0, "found the door: she does not hand over the duct")
	for locale in ["en", "pt_BR"]:
		TranslationServer.set_locale(locale)
		assert_ne(tr("m02.mara.k_duct"), "m02.mara.k_duct", locale)
		assert_ne(tr("robot.from_base"), "robot.from_base", locale)
	Settings.apply_all()
	var robot_console := station.consoles["robot"] as RobotConsole
	robot_console._refresh(0.1)
	assert_true(robot_console._telemetry.text.contains(tr("robot.from_base").get_slice("%", 0)), robot_console._telemetry.text)


## With the duct already found by the robot (K6), Hellem has nothing to point at.
func test_no_duct_line_once_sala_k_is_found() -> void:
	var lines: Array[String] = []
	Sim.sim.line_requested.connect(func(key: String, _h: bool) -> void: lines.append(key))
	Sim.sim.signals.discover("K6", Sim.sim.clock.time_s)
	Sim.sim.signals.discover("K5", Sim.sim.clock.time_s)
	Sim.sim.advance(2.0)
	assert_false(lines.has("m02.mara.k_duct"))


## Playtest 03: with a controller the robot's footer still said "W A S D". It follows the device,
## and is written again when the player switches device at the console.
func test_robot_footer_follows_the_controller() -> void:
	var was := InputHints.gamepad
	station.player.enter_focus(station.consoles["robot"])
	assert_true(station.player._leave_hint.text.contains(InputHints.move()), station.player._leave_hint.text)
	InputHints.gamepad = true
	InputHints.device_changed.emit(true)
	var text := station.player._leave_hint.text
	assert_true(text.contains(tr("input.left_stick")), text)
	assert_false(text.contains("W A S D"), text)
	assert_true(text.contains(InputHints.verb("robot_light")) and InputHints.verb("robot_light").begins_with("("), text)
	InputHints.gamepad = was
	InputHints.device_changed.emit(was)
	station.player.exit_focus()


## Finishing (the Eco's stutter, a blackout): a bulb's glass goes dark with its light.
func test_bulbs_go_dark_with_their_light() -> void:
	var bulbs: Array = station._room_lights.filter(func(l: Light3D) -> bool: return l.has_meta("glass"))
	assert_gt(bulbs.size(), 3, "the pendants and the wall lamps have their glass")
	station._process(0.1)
	var glass := (bulbs[0] as Light3D).get_meta("glass") as MeshInstance3D
	var mat := glass.material_override as StandardMaterial3D
	assert_gt(mat.emission_energy_multiplier, 1.0, "lit")
	# The room follows the panel's toggle as it lands (13b1b14: the effect after its cause), not the
	# instant the Simulation switches: wait for it, up to the panel's own give-way time.
	Sim.intent({"type": "power.switch", "load": "lights", "on": false})
	assert_true(await _glass_until(mat, func(e: float) -> bool: return e == 0.0), "dark with the light off")
	Sim.intent({"type": "power.switch", "load": "lights", "on": true})
	assert_true(await _glass_until(mat, func(e: float) -> bool: return e > 1.0), "lit again")


func _glass_until(mat: StandardMaterial3D, ok: Callable) -> bool:
	for i in 180:   # ~3 s of frames
		await wait_process_frames(1)
		station._process(0.016)
		if ok.call(mat.emission_energy_multiplier):
			return true
	return false


## PLAYTEST_02 item 18 / playtest 03: at a console the objective covered the Board's title and the
## radio's frequency card. At a console it is one short line (headline, steps done, the next one)
## in the top-right corner, smaller, and it comes back whole in the corner when the player stands up.
func test_the_objective_steps_aside_at_a_console() -> void:
	var objective_was: Variant = Settings.get_value("game/objective")
	var root_size := get_tree().root.size
	Settings._cfg.set_value("game", "objective", true)   # in memory only: nothing saved
	Sim.sim.advance(Sim.sim.time_until("01:31"))
	Sim.intent({"type": "signal.observe", "id": "K1"})
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		for i in 10:   # (headless, a first resize can be undone by the display server: retry)
			get_tree().root.size = size
			await wait_process_frames(1)
			if get_tree().root.size == size:
				break
		await wait_process_frames(2)
		var line := station.hint._line
		var full := line.text
		assert_true(full.contains("\n"), "the steps, one per line, while walking")
		var screen := get_tree().root.get_visible_rect().size
		assert_lt(line.get_global_rect().position.x, screen.x * 0.5, "top-left while walking")
		station.player.enter_focus(station.consoles["board"])
		await wait_process_frames(2)
		var r := line.get_global_rect()
		assert_false(line.text.contains("\n"), "one line at a console: " + line.text)
		assert_true(line.text.contains("(0/3)") or line.text.contains("(1/3)"), line.text)
		assert_gt(r.position.x, screen.x * 0.5, "%s: in the right half" % size)
		assert_lt(r.end.y, 80.0, "%s: in the top band" % size)
		assert_true(Rect2(Vector2.ZERO, screen).encloses(r), "%s: on screen" % size)
		station.player.exit_focus()
		await wait_process_frames(2)
		assert_eq(line.text, full, "whole again when the player stands up")
		assert_lt(line.get_global_rect().position.x, screen.x * 0.5)
	Settings._cfg.set_value("game", "objective", objective_was)
	get_tree().root.size = root_size


## Allan, 15/10: once Hellem is with you, you ask her in person and she just speaks (no intercom).
func test_hellem_is_asked_in_person_when_near() -> void:
	var hellem := station.get_node("Hellem") as MaraActor
	var talk := station.find_children("*", "HellemTalk", false, false)[0] as HellemTalk
	Sim.sim.signals.discover("K1", Sim.sim.clock.time_s)
	station.player.global_position = hellem.global_position + Vector3(-1.5, 0, 0)
	await wait_physics_frames(2)
	assert_true(HellemTalk.near(hellem, station.player), "a step and a half away, in sight")
	talk._open()
	var ask := _button_with(talk, tr("task.feeder_b_off"))
	assert_not_null(ask, "her errands are offered in person")
	ask.pressed.emit()
	assert_eq(str(Sim.sim.task.get("id", "")), "feeder_b_off", "asked in person, she goes")
	assert_false(talk._panel.visible)
	station._subtitles.on_radio_line("m02.mara.panel_ready", true)
	assert_false(str(station._subtitles._queue[-1]["text"]).contains(tr("sub.intercom")), "beside you: no intercom tag")
	station.player.global_position = hellem.global_position + Vector3(-20, 0, 0)
	assert_false(HellemTalk.near(hellem, station.player), "far away she is on the intercom again")


## Allan, 15/10: a portable radio, so asking her does not mean walking to the big set every time.
func test_hellem_is_asked_on_the_portable_radio_from_anywhere() -> void:
	var hellem := station.get_node("Hellem") as MaraActor
	var talk := station.find_children("*", "HellemTalk", false, false)[0] as HellemTalk
	Sim.sim.signals.discover("K1", Sim.sim.clock.time_s)
	station.player.global_position = hellem.global_position + Vector3(-20, 0, 0)
	var press := InputEventAction.new()
	press.action = "walkie"
	press.pressed = true
	talk._unhandled_input(press)
	assert_true(talk._panel.visible, "[V] anywhere: the radio's errands")
	var ask := _button_with(talk, tr("task.feeder_b_off"))
	ask.pressed.emit()
	assert_eq(str(Sim.sim.task.get("id", "")), "feeder_b_off")
	station._subtitles.on_radio_line("m02.mara.panel_ready", true)
	assert_true(str(station._subtitles._queue[-1]["text"]).contains(tr("sub.intercom")), "far off she answers over the radio")
