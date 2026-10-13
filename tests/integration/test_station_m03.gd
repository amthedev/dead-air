extends GutTest
## Chapter 3 in the real station scene (CHAPTER_03): CAM-04 on the camera bank, the timeline wall,
## the archive cabinet, Teo on 151.10 through the radio menu, the SE-07 relay and Hellem's errands.

var station: Station


func before_each() -> void:
	Sim.new_game("m03")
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


func _answer_teo(radio: RadioConsole) -> void:
	radio.frequency = RadioConsole.TEO_FREQ
	radio._refresh(0.1)
	Sim.sim.advance(Sim.sim.time_until("02:27"))
	radio._refresh(0.1)
	await wait_frames(1)
	var answer := _button_with(radio._menu, StoryText.fill(tr("radio.teo_answer")))
	assert_not_null(answer, "the answer button for Teo")
	answer.pressed.emit()


func test_chapter_three_station_layout() -> void:
	assert_true(station.consoles.has("timeline"))
	assert_true(station.consoles.has("cabinet"))
	assert_not_null(station.get_node_or_null("Hellem"))
	assert_not_null(station.get_node_or_null("KDoor"), "the welded door found on night four is still there")
	var bank := station.consoles["cameras"] as CameraBank
	assert_true(bank._feeds[0]["set"] is AuroraStreet, "CAM-04 replaces CAM-01")


func test_answering_teo_wakes_cam04() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	await _answer_teo(radio)
	assert_true(Sim.sim.world.is_flag("teo.contacted"))
	assert_true(Sim.sim.signals.is_discovered("A3"))
	assert_ne(Sim.sim.feed_frame("cam04"), "")


func test_watching_cam04_records_the_frame_it_shows() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	await _answer_teo(radio)
	var bank := station.consoles["cameras"] as CameraBank
	bank.focused = true
	var seen := {}
	for k in 8:   # through a full cycle of the other version
		for i in 12:
			bank._refresh(0.25)
		seen[Sim.sim.feed_frame("cam04")] = true
		Sim.sim.advance(24.0)
	for id in seen:
		assert_true(Sim.sim.signals.is_discovered(str(id)), "recorded %s" % id)
	assert_gt(Sim.sim.timeline.arrangement["aurora"]["tonight"].size(), 3)


func test_timeline_wall_moves_clips_and_checks() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	await _answer_teo(radio)
	for id in ["R2", "R3", "R4"]:
		Sim.intent({"type": "signal.observe", "id": id})
	var wall := station.consoles["timeline"] as TimelineWall
	wall._refresh(0.1)
	await wait_frames(1)
	assert_eq(wall._cards.get_child_count(), 4, "A3 and three frames pinned")
	for id in ["R2", "R3", "R4"]:
		Sim.intent({"type": "timeline.move", "thread": "aurora", "clip": id, "step": 0, "swap": true})
	# The other string gets them in the order they were moved: R2, R3, R4 — causal order.
	wall._check()
	assert_true(Sim.sim.signals.is_discovered("T1"))
	assert_string_contains(wall._result.text, tr("timeline.holds"))


func test_teo_plan_menu_needs_the_montage() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	await _answer_teo(radio)
	radio._menu_state = "teo_plan"
	radio._refresh(0.1)
	await wait_frames(1)
	_button_with(radio._menu, tr("plan.viaduto")).pressed.emit()
	radio._refresh(0.1)
	await wait_frames(1)
	_button_with(radio._menu, tr("radio.trust_me")).pressed.emit()
	assert_ne(Sim.sim.world.flag("group.plan"), "viaduto", "Teo wants proof")


func test_field_controls_list_the_substations() -> void:
	var field := station.consoles["field"] as FieldControl
	field._refresh(0.1)
	assert_not_null(field._load_rows.button("relay_se07"))
	assert_not_null(field._load_rows.button("gate_patio"))
	assert_null(field._load_rows.button("cam01"))


func test_hellem_walks_to_the_cabinet_and_opens_the_drawer() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio._menu_state = "tasks"
	radio._refresh(0.1)
	await wait_frames(1)
	var go := _button_with(radio._menu, tr("task.find_plan"))
	assert_not_null(go)
	go.pressed.emit()
	var mara := station.get_node("Hellem") as MaraActor
	var start := mara.global_position
	for i in 80:   # (first the flashlight off her strap, 4 s)
		mara._process(0.1)
	assert_true(mara._lamp.visible and not mara._lamp_strap.visible, "the flashlight in her hand")
	assert_gt(mara.global_position.distance_to(start), 1.5, "she is on her way to the archive")
	Sim.sim.advance(61.0)
	assert_true(Sim.sim.signals.is_discovered("G214"))
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	cabinet._refresh(0.1)
	assert_true(cabinet._opened, "the forced drawer stands open")
