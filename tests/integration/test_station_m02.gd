extends GutTest
## Chapter 2 in the real station scene (CHAPTER_02): the recorder, the intercom errands and Mara
## walking to them, the feeder switches, Teo on 151.10, the cable tag, the shelf and Sala K.

var station: Station


func before_each() -> void:
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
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
	assert_false(station.consoles.has("works_log"), "chapter 1's works log is not on the desk")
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
	assert_true(Sim.sim.signals.is_discovered("K5"))
	var shelf := station.get_node("Shelf2") as Node3D
	var before := shelf.position
	station._process(0.1)
	await wait_seconds(2.5)
	assert_gt(shelf.position.distance_to(before), 0.5, "the shelf slid away from the door")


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
