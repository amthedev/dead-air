extends GutTest
## Help without instructions on screen: the station manual (book), the optional objective line
## (off by default) and the faint way-out reminder at a console.

var station: Station
var _objective_was: Variant
var _root_size: Vector2i


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	_objective_was = Settings.get_value("game/objective")
	_root_size = get_tree().root.size
	await wait_process_frames(3)


func after_each() -> void:
	get_tree().paused = false
	Settings._cfg.set_value("game", "objective", _objective_was)   # in memory only: nothing saved
	get_tree().root.size = _root_size


## The objective line on, for this test only (the player's settings file is not touched).
func _objective_on() -> void:
	Settings._cfg.set_value("game", "objective", true)


## The window at this size (headless, a first resize can be undone by the display server: retry).
func _screen(size: Vector2i) -> void:
	for i in 10:
		get_tree().root.size = size
		await wait_process_frames(1)
		if get_tree().root.size == size:
			return


func test_objective_line_is_on_by_default_and_follows_the_mission() -> void:
	assert_true(bool(Settings.DEFAULTS["game/objective"]), "on by default: its notes hint, they do not solve (Allan, 15/10)")
	assert_eq(station.hint.current(), "▸ " + InputHints.format(ObjectiveHint.line("obj.m01.wait_call")))
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	assert_eq(station.hint.current(), "▸ " + InputHints.format(ObjectiveHint.line("obj.m01.answer")))


func test_manual_pages_turn_and_close() -> void:
	var book := StationManual.new()
	add_child_autofree(book)
	await wait_process_frames(1)
	for i in StationManual.PAGES.size():
		var id: String = StationManual.PAGES[i]
		assert_ne(tr("book.%s.title" % id), "book.%s.title" % id)
		assert_ne(tr("book.%s.body" % id), "book.%s.body" % id)
	book.turn(1)
	assert_eq(book.page, 1)
	book.turn(-5)
	assert_eq(book.page, 0, "stops at the first page")


func test_way_out_reminder_only_at_a_console() -> void:
	var p := station.player
	assert_false(p._leave_hint.visible)
	p.enter_focus(station.consoles["radio"])
	assert_true(p._leave_hint.visible)
	p.exit_focus()
	assert_false(p._leave_hint.visible)


func test_hint_rules_have_text_in_both_languages() -> void:
	for mission in ["m01", "m02", "m03", "m04", "m05"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints/%s.json" % mission))
		var sim := Simulation.create(mission)
		for rule in data["objectives"]:
			Condition.evaluate(rule["when"], sim)
			for locale in ["en", "pt_BR"]:
				TranslationServer.set_locale(locale)
				assert_ne(tr(str(rule["text"])), str(rule["text"]), "%s missing in %s" % [rule["text"], locale])
		Settings.apply_all()
		assert_true(Condition.evaluate((data["objectives"] as Array).back()["when"], sim), "last rule is the fallback")


## Playtest 13/10 at 1280×720: the notes across the top ("NOVO SINAL", "CONFLITO") were written over
## the objective line in the corner. From the Deck's screen to 4K (the UI grows above 1080p), a note,
## short or long, never shares a pixel with the objective, whatever its length.
func test_notes_never_cross_the_objective() -> void:
	_objective_on()
	var notes: Array[String] = [tr("note.new_signal") % ("S03 — " + tr("sig.S03.short")),
		tr("note.conflict") % tr("fact.ponte.pista"), tr("m01.intro")]
	for answered in [false, true]:   # a two-line objective, then the long one about routes
		if answered:
			Sim.sim.advance(Sim.sim.time_until("03:02:30"))
			Sim.intent({"type": "radio.answer"})
		for size in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(3840, 2160)]:
			await _screen(size)
			for text in notes:
				station._subtitles._set_note(text)
				station._subtitles._note_left = 3.0
				await wait_process_frames(2)
				var line := station.hint._line
				var note := station._subtitles._note
				assert_true(line.visible and note.visible, "both on screen")
				var screen := get_tree().root.get_visible_rect().size
				var a := line.get_global_rect()
				var b := note.get_global_rect()
				assert_false(a.intersects(b), "%s, %s: objective %s and note %s" % [size, text.left(20), a, b])
				assert_true(Rect2(Vector2.ZERO, screen).encloses(b), "%s: the note fits the screen" % size)
				assert_true(Rect2(Vector2.ZERO, screen).encloses(a), "%s: so does the objective" % size)


## A note that crosses nothing keeps its place at the top centre (a wide screen, a short note).
func test_a_note_clear_of_the_objective_stays_up_top() -> void:
	_objective_on()
	await _screen(Vector2i(2560, 1080))
	station._subtitles._set_note(tr("ui.saved"))
	station._subtitles._note_left = 3.0
	await wait_process_frames(2)
	assert_eq(station._subtitles._note.offset_top, Subtitles.NOTE_TOP)
	await _screen(Vector2i(1280, 720))
	station._subtitles._set_note(tr("m01.intro"))
	await wait_process_frames(2)
	assert_gt(station._subtitles._note.offset_top, Subtitles.NOTE_TOP, "a long one on a small screen drops below it")


## Playtest 13/10: the objective was drawn over the paper of a document. Under a page (a document,
## the pause menu, the ending card: all of them pause the night) it steps aside.
func test_the_objective_steps_aside_under_a_page() -> void:
	_objective_on()
	await wait_process_frames(2)   # the line follows _process (wait_frames counts physics frames)
	assert_true(station.hint._line.visible, "on while the night runs")
	var doc := station.consoles["shift_notes"] as DocumentProp
	doc._on_used(null)
	await get_tree().create_timer(0.4).timeout   # the clipboard is picked up first
	assert_not_null(doc._reader, "the page is open")
	assert_true(get_tree().paused)
	station.hint._process(0.0)   # (GUT stands still in a paused tree: one step by hand)
	assert_false(station.hint._line.visible, "hidden under the document")
	var subs := station._subtitles
	subs.show_note("x", 3.0)
	var left := subs._note_left
	subs._process(1.0)
	assert_false(subs.visible, "the notes and subtitles step aside too")
	assert_eq(subs._note_left, left, "and their clocks wait for the page to close")
	doc._reader.queue_free()
	get_tree().paused = false
	await wait_process_frames(2)
	assert_true(station.hint._line.visible, "back once the page is closed")
	station._pause.open()
	station.hint._process(0.0)
	assert_false(station.hint._line.visible, "hidden under the pause menu")
	station._pause.close()


## A note being read never climbs (a shorter objective, the objective switched off) and is laid out
## after the objective has its height for the frame (finishing inspector 14/10: one-frame overlaps).
func test_a_note_holds_its_place_while_read() -> void:
	assert_gt(station._subtitles.process_priority, station.hint.process_priority, "objective first, then the notes")
	_objective_on()
	await _screen(Vector2i(1280, 720))
	station._subtitles._set_note(tr("note.new_signal") % ("S03 — " + tr("sig.S03.short")))
	station._subtitles._note_left = 3.0
	await wait_process_frames(2)
	var low := station._subtitles._note.offset_top
	assert_gt(low, Subtitles.NOTE_TOP, "below the objective")
	Settings._cfg.set_value("game", "objective", false)
	await wait_process_frames(2)
	assert_eq(station._subtitles._note.offset_top, low, "it does not jump up mid-read")
	station._subtitles._set_note(tr("ui.saved"))
	await wait_process_frames(2)
	assert_eq(station._subtitles._note.offset_top, Subtitles.NOTE_TOP, "the next note starts up top")


## Playtest 13/10: CAM-03's anomaly went by unseen. With its feed powered, the bank tears CAM-03's
## picture and the note comes in the frame the anomaly reaches the screen, never before.
func test_cam03_anomaly_is_announced_with_its_picture() -> void:
	var bank := station.consoles["cameras"] as CameraBank
	Sim.sim.advance(Sim.sim.time_until("03:24:01"))
	assert_true(Sim.sim.world.is_flag("cam03.anomaly"))
	assert_true(bank._anomaly_cue, "the cue waits for the bank's next refresh")
	bank._refresh(0.016)
	assert_false(bank._anomaly_cue)
	var feed: Dictionary = bank._feeds[2]
	assert_gt(float(feed["glitch"]), 0.0, "CAM-03 tears as the picture changes")
	var said := tr("note.cam03_irregular")
	var notes: Array = station._subtitles._notes.map(func(n: Dictionary) -> String: return str(n["text"]))
	assert_true(station._subtitles._note.text == said or notes.has(said), "the note is on screen or next in line")


func test_a_dark_cam03_says_nothing() -> void:
	var bank := station.consoles["cameras"] as CameraBank
	Sim.intent({"type": "power.switch", "load": "cam03", "on": false})
	Sim.sim.advance(Sim.sim.time_until("03:24:01"))
	assert_false(bank._anomaly_cue, "nothing on the screen, nothing to announce")



## Playtest 15/10: at 1080p the HUD kept its 720p pixel size (objective and notes ~17 px). The
## interface keeps its share of the screen from 810 px up; below that, its own size (the Deck fits).
func test_the_interface_grows_with_the_window_from_810p() -> void:
	assert_almost_eq(Settings.ui_scale(Vector2(1280, 720)), 1.0, 0.001)
	assert_almost_eq(Settings.ui_scale(Vector2(1280, 800)), 1.0, 0.001)
	assert_almost_eq(Settings.ui_scale(Vector2(1920, 1080)), 1.333, 0.001)
	assert_almost_eq(Settings.ui_scale(Vector2(2560, 1440)), 1.778, 0.001)
	assert_almost_eq(Settings.ui_scale(Vector2(2560, 1080)), 1.333, 0.001, "ultrawide: by its height")
	await _screen(Vector2i(1920, 1080))
	assert_almost_eq(get_tree().root.content_scale_factor, 1.333, 0.001)
	var layout := get_tree().root.get_visible_rect().size
	assert_almost_eq(layout.y, 810.0, 1.0, "1080p lays out the 1440×810 interface")
