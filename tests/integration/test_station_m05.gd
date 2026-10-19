extends GutTest
## Chapter 5 in the real station scene (CHAPTER_05): the ENSAIO on every speaker, answering it from
## the radio, CAM-03 turned on the radio room, the open drawer, the broadcast button, and the robot
## that may not have come back.

var station: Station


func before_each() -> void:
	Sim.new_game("m05")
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


func _menu(radio: RadioConsole) -> void:
	radio._menu_signature = ""
	radio._refresh(0.1)
	await wait_frames(1)


func test_cam03_watches_the_radio_room() -> void:
	var bank := station.consoles["cameras"] as CameraBank
	var eye: Dictionary = bank._feeds[2]
	assert_null(eye["set"], "no city set: the station's own world")
	assert_eq((eye["def"] as Dictionary)["set"], "station_eye")
	var cams := (eye["screen"] as ScreenSurface).viewport.find_children("*", "Camera3D", false, false)
	assert_eq(cams.size(), 1)


func test_the_ensaio_speaks_on_the_radio_log() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	Sim.sim.advance(Sim.sim.time_until("02:41:10"))
	assert_string_contains(radio._log.text, StoryText.fill("{operator}").to_upper())


func test_answering_a_claim_from_the_radio() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	Sim.sim.advance(Sim.sim.time_until("02:51"))
	await _menu(radio)
	var answer := _button_with(radio._menu, tr("radio.ensaio"))
	assert_not_null(answer)
	answer.pressed.emit()
	await _menu(radio)
	_button_with(radio._menu, "E1").pressed.emit()
	await _menu(radio)
	var tx := _button_with(radio._menu, "TX")
	assert_not_null(tx, "the Eco transmission is offered: it looks like proof")
	_button_with(radio._menu, "F5").pressed.emit()
	assert_eq(int(Sim.sim.world.flag("ensaio.hold")), 4)


func test_broadcast_needs_the_amplifier() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	await _menu(radio)
	var go := _button_with(radio._menu, tr("radio.broadcast"))
	assert_not_null(go)
	assert_true(go.disabled)
	var field := station.consoles["field"] as FieldControl
	field._refresh(0.1)
	assert_not_null(field._load_rows.button("amplifier"), "the amplifier is a field relay")


func test_the_drawer_is_open_tonight() -> void:
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet if station.consoles.has("cabinet") else null
	assert_not_null(cabinet, "the archive cabinet is in the station")
	if cabinet:
		cabinet._refresh(0.1)
		assert_true(cabinet._opened)


func test_the_ensaio_names_your_console_first() -> void:
	Sim.sim.advance(Sim.sim.time_until("02:45"))
	var lines: Array[String] = []
	Sim.sim.line_requested.connect(func(key: String, _h: bool) -> void: lines.append(key))
	station.player.enter_focus(station.consoles["power"])
	assert_true(lines.has("m05.ensaio.focus_power"))
	station.player.exit_focus()


func test_cutting_the_k_cable_in_the_shaft() -> void:
	Sim.intent({"type": "mara.task", "task": "cut_k49"})
	Sim.sim.advance(181.0)
	assert_true(Sim.sim.act_available("cut_riser"))
	var riser: Interactable = null
	for node in station.get_node("KDoor").find_children("*", "Interactable", true, false):
		riser = node
	assert_not_null(riser, "the cutters' hook in the K-49 shaft")
	riser.used.emit(station.player)
	assert_false(Sim.sim.world.is_flag("k.cut.riser"), "a scene, not a button: nothing is cut on the press")
	await wait_until(func() -> bool: return Sim.sim.world.is_flag("k.cut.riser"), 10.0)
	assert_true(Sim.sim.world.is_flag("k.cut.riser"), "cut on the snap")
	await wait_seconds(3.2)   # (the lights back on, the operator's own again)


func test_shift_215_on_the_desk() -> void:
	var notes := station.consoles["shift_notes"] as DocumentProp
	assert_eq(notes.body_key, "doc.shift_notes.body_215")


func test_without_hellem_the_door_is_still_there() -> void:
	Sim.stop()
	Sim.new_game("m05")
	Sim.sim.world.set_flag("hellem.left", true)
	Sim.sim.world.set_flag("mara.in_station", false)
	var empty := load("res://scenes/station/station.tscn").instantiate() as Station
	add_child_autofree(empty)
	await wait_frames(2)
	assert_null(empty.get_node_or_null("Hellem"))
	assert_not_null(empty.get_node_or_null("KDoor"))


func test_the_robot_reaches_the_lab_breaker() -> void:
	var t: Array = Sim.sim.mission_data()["k_network"]["targets"]["lab_breaker"]
	var tunnel := station.tunnel
	var spot := Vector3(float(t[0]) - 1.2, -3.0, float(t[2]))
	var found := tunnel.target_near(tunnel.to_global(spot), tunnel.global_basis * Vector3(1, 0, 0))
	assert_eq(found, "lab_breaker", "the robot facing the breaker from 1.2 m")
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.62, 0.36, 0.5)
	query.shape = box
	query.transform = Transform3D(tunnel.global_basis, tunnel.to_global(spot + Vector3(0, 0.25, 0)))
	query.exclude = [station.robot.get_rid()]
	assert_true(tunnel.get_world_3d().direct_space_state.intersect_shape(query, 4).is_empty(), "room for the robot there")
	# Nothing between the robot's camera and the breaker on the east wall (the projector cart).
	var space := tunnel.get_world_3d().direct_space_state
	var from := tunnel.to_global(spot + Vector3(-0.4, 0.5, 0))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, tunnel.to_global(Vector3(float(t[0]) + 1.0, -2.5, float(t[2])))))
	assert_false(hit.is_empty())
	if not hit.is_empty():
		assert_gt(tunnel.to_local(hit["position"]).x, float(t[0]) - 0.3, "first thing in the way is the wall the breaker hangs on")


func test_hellem_climbs_down_the_shaft_and_back_up() -> void:
	# She used to vanish at door K-49 (13/10 animation audit): she climbs down its ladder now, out
	# of sight below the sill, and back up when her errand is done.
	Sim.sim.world.add_trust(80 - Sim.sim.world.trust)
	for f in ["k49.open", "robot.lost"]:
		Sim.sim.world.set_flag(f, true)
	Sim.intent({"type": "mara.task", "task": "descend_k"})
	assert_eq(str(Sim.sim.task.get("id", "")), "descend_k")
	var hellem := station.get_node("Hellem") as MaraActor
	hellem.global_position = MaraActor.SPOTS["k49"]["pos"]
	hellem._at = "k49"
	hellem._path = PackedVector3Array()
	for i in 300:
		hellem._process(0.1)
		if hellem._shaft == "below":
			break
	assert_eq(hellem._shaft, "below", "down the ladder")
	assert_false(hellem.visible, "out of sight below the sill")
	assert_lt(hellem.global_position.x, -11.1, "in the pit beyond the doorway")
	Sim.sim.advance(1501.0)
	assert_ne(str(Sim.sim.task.get("id", "")), "descend_k", "errand done")
	for i in 300:
		hellem._process(0.1)
		if hellem._shaft == "":
			break
	assert_eq(hellem._shaft, "", "up and out")
	assert_true(hellem.visible)
	assert_almost_eq(hellem.global_position.y, 0.0, 0.001, "back on the floor")


func _run_epilogue(seconds: float) -> void:
	var t := 0.0
	while t < seconds and station.epilogue and station.epilogue._i < station.epilogue._steps.size():
		station.epilogue._process(0.1)
		t += 0.1
	await wait_frames(2)


func test_the_silence_ending_is_played_before_its_card() -> void:
	# 13/10 ("desfecho"): the last night's endings happen in the station first: in "Silence" the
	# blast door opens on the dawn and the night ends when the operator walks out through it.
	Sim.sim.outcome = "silencio_real"
	Sim.sim.ended = true
	assert_true(station.play_epilogue("silencio_real", Sim.sim.campaign_results()))
	assert_false(station._ending._root.visible, "no card yet")
	await _run_epilogue(40.0)
	assert_null(station.get_node_or_null("DoorBlocker"), "the blast door is open")
	assert_eq(station.epilogue.objective, "epi.silence.leave")
	assert_eq(station._mara.epilogue_spot, "vestibule", "Hellem waits for you past the door")
	assert_false(station._ending._root.visible, "it waits for the operator to walk out")
	station.player.global_position = Vector3(14.2, 0, 0)
	await _run_epilogue(20.0)   # (then the tape runs back: the scare, before the card)
	assert_true(station._ending._root.visible, "out of the door: the card")


func test_the_operator_ending_waits_for_the_shift_notes() -> void:
	Sim.sim.outcome = "operador"
	Sim.sim.ended = true
	station.play_epilogue("operador", Sim.sim.campaign_results())
	await _run_epilogue(90.0)   # (her walk out is not timed here: the wait for it gives up after 45 s)
	assert_eq(station.epilogue.objective, "epi.op.desk")
	assert_gte(station.clock_override, 0.0, "the clocks are running back to three")
	var notes := station.consoles["shift_notes"] as DocumentProp
	assert_eq(notes.body_key, "doc.shift_notes.epi_215")
	notes._on_used(null)
	await get_tree().create_timer(0.4).timeout
	station.epilogue._process(0.1)
	notes._reader.queue_free()
	get_tree().paused = false
	await wait_frames(2)
	await _run_epilogue(20.0)   # (then the tape runs back: the scare, before the card)
	assert_true(station._ending._root.visible, "read: the card")


func test_the_hidden_ending_empties_the_room_but_the_radio() -> void:
	Sim.sim.outcome = "antes"
	Sim.sim.ended = true
	station.play_epilogue("antes", Sim.sim.campaign_results())
	await _run_epilogue(40.0)
	await wait_seconds(1.8)   # the last ones fade out
	var radio: Node3D = station.consoles["radio"]
	for id in station.consoles:
		if id != "radio":
			assert_false((station.consoles[id] as Node3D).visible, "%s is gone" % id)
	assert_true(radio.visible, "the radio is left, calling")
