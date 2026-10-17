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


## Chapter 3: Hellem searches for the cabinet key with her flashlight; finding it only reveals the
## key (cabinet_key.spotted), not the plans. The operator picks up the key and unlocks the cabinet;
## only then are the traction plans (A0) and the jammed drawer (G214) found, and the drawer opens.
func test_hellem_finds_the_key_and_the_cabinet_opens_once_it_is_used() -> void:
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
	# She found the key, not the plans: it is only spotted now, nothing read yet.
	assert_true(Sim.sim.world.is_flag("cabinet_key.spotted"), "her light turned up the key")
	assert_false(Sim.sim.signals.is_discovered("G214"), "the drawer is not found until it is opened")
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	assert_eq(Sim.sim.locks.state("archive_cabinet"), Locks.LOCKED, "still locked without the key in hand")
	# The operator picks up the key and unlocks the cabinet.
	Sim.sim.world.set_flag("found.cabinet_key", true)
	assert_eq(Sim.sim.locks.state("archive_cabinet"), Locks.OPEN, "the key unlocks it")
	cabinet._on_used(station.player)
	assert_true(Sim.sim.signals.is_discovered("A0"), "the traction plans")
	assert_true(Sim.sim.signals.is_discovered("G214"), "and the jammed drawer")
	for i in 120:   # the drawer gives with a jolt and runs out
		cabinet._refresh(0.1)
	assert_true(cabinet._opened, "the jammed drawer stands open")


## At a console in focus, the camera already where the glide ends.
func _focus_at(console: Console, view: Transform3D) -> void:
	var p := station.player
	if p.console != console:
		p.enter_focus(console)
	if p._tween:
		p._tween.kill()
	p.camera.global_transform = view
	await wait_process_frames(2)


## The window at this size (headless, a first resize can be undone by the display server: retry).
func _screen(size: Vector2i) -> void:
	for i in 10:
		get_tree().root.size = size
		await wait_process_frames(1)
		if get_tree().root.size == size:
			return


## Playtest 03: a four-line subtitle touched the buttons under the radio's screens. Its box keeps
## clear of both screens, at 1280×720 and at 1080p (where the interface is drawn ×1.33).
func test_subtitles_keep_clear_of_the_radio_screens() -> void:
	var was := get_tree().root.size
	var radio := station.consoles["radio"] as RadioConsole
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await _screen(size)
		await _focus_at(radio, radio.focus.global_transform)
		station._subtitles._queue.clear()
		station._subtitles._time_left = 0.0
		station._subtitles.on_radio_line("m03.teo.where", true)   # four lines at the default size
		await wait_process_frames(3)
		var box := station._subtitles._panel.get_global_rect()
		assert_true(station._subtitles._panel.visible)
		for keep in radio.hud_keep_clear():
			assert_gt(keep.size.x, 50.0, "the screen is on the HUD")
			assert_true(box.position.y >= keep.end.y, "%s: box %s under the screen %s" % [size, box, keep])
		assert_true(box.end.y <= get_tree().root.get_visible_rect().size.y, "%s: still on screen" % size)
	get_tree().root.size = was


## Playtest 03: "NOVO SINAL" sat on the zoomed CAM-04's stamp, the frame's clue to its time.
func test_a_note_keeps_off_the_zoomed_cameras_stamp() -> void:
	var was := get_tree().root.size
	Settings._cfg.set_value("game", "objective", true)
	var bank := station.consoles["cameras"] as CameraBank
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await _screen(size)
		await _focus_at(bank, bank.focus.global_transform)
		if bank._zoom != 0:
			bank._toggle_zoom(0)
			await wait_seconds(1.5)   # (the view leans in once the hand has pushed the stick over)
		await _focus_at(bank, (bank._feeds[0]["zoom"] as Marker3D).global_transform)
		station._subtitles._set_note(tr("note.new_signal") % ("R1 — " + tr("sig.R1.short")))
		station._subtitles._note_left = 3.0
		await wait_process_frames(3)
		var stamp: Rect2 = bank.hud_keep_clear()[0]
		var note := station._subtitles._note.get_global_rect()
		assert_gt(stamp.size.x, 100.0)
		assert_false(stamp.intersects(note), "%s: note %s on the stamp %s" % [size, note, stamp])
	Settings._cfg.set_value("game", "objective", false)
	get_tree().root.size = was


## Playtest 03: Teo's call came while the set was tuned elsewhere (or while CHECK ran): the log showed
## "[carrier]" and the first words heard were the answer's. Tuned in while he still calls, his call
## comes through.
func test_a_missed_call_from_teo_comes_through_once_tuned() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	radio.frequency = 144.1
	radio._refresh(0.1)
	Sim.sim.advance(Sim.sim.time_until("02:26:30"))
	radio._refresh(0.1)
	var call := StoryText.line("m03.teo.call")
	assert_false("\n".join(radio._log_lines).contains(call), "tuned away: only the carrier")
	radio.frequency = RadioConsole.TEO_FREQ
	for i in 4:
		radio._refresh(0.5)
	assert_true("\n".join(radio._log_lines).contains(call), "his call, once locked on 151.10")


## The check's result says a call came in while the tapes ran.
func test_the_wall_tells_a_call_that_came_during_the_check() -> void:
	Sim.sim.advance(Sim.sim.time_until("02:25"))
	var wall := station.consoles["timeline"] as TimelineWall
	wall._check()
	assert_true(wall._deduced.text.contains(tr("timeline.call_teo")))


## A card's words are big enough to read from the wall's focus view (playtest 15/10: ~9 px).
func test_timeline_cards_read_at_720p() -> void:
	for id in ["R2", "R3", "R4"]:
		Sim.intent({"type": "signal.observe", "id": id})
	var wall := station.consoles["timeline"] as TimelineWall
	wall._refresh(0.1)
	await wait_frames(1)
	assert_eq(TimelineWall.card_caption("R4"), tr("sig.R4.card"), "the card's own line, without 'CAM-04:'")
	# The board fills the frame's width from the focus view (16:9, the player's vertical field of view):
	# a 30 px caption is ~16 px at 1280×720.
	var tan_h := tan(deg_to_rad(float(Settings.get_value("video/fov")) * 0.5)) * 16.0 / 9.0
	var share := (TimelineWall.BOARD_SIZE.x * 0.5 / TimelineWall.FOCUS_DISTANCE) / tan_h
	var px := TimelineWall.CAPTION_FONT * share * 1280.0 / float(TimelineWall.BOARD_RES.x)
	assert_gt(px, 14.0, "caption ~%.1f px at 1280×720" % px)
	assert_lt(share, 1.0, "the whole board in the frame")
