extends GutTest
## Help without instructions on screen: the station manual (book), the optional objective line
## (off by default) and the faint way-out reminder at a console.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func test_objective_line_is_off_by_default_and_follows_the_mission() -> void:
	assert_false(bool(Settings.DEFAULTS["game/objective"]), "no instructions on screen unless asked")
	assert_eq(station.hint.current(), "▸ " + InputHints.format(tr("obj.m01.wait_call")))
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	assert_eq(station.hint.current(), "▸ " + InputHints.format(tr("obj.m01.answer")))


func test_manual_pages_turn_and_close() -> void:
	var book := StationManual.new()
	add_child_autofree(book)
	await wait_frames(1)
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
	for mission in ["m01", "m02"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints/%s.json" % mission))
		var sim := Simulation.create(mission)
		for rule in data["objectives"]:
			Condition.evaluate(rule["when"], sim)
			for locale in ["en", "pt_BR"]:
				TranslationServer.set_locale(locale)
				assert_ne(tr(str(rule["text"])), str(rule["text"]), "%s missing in %s" % [rule["text"], locale])
		Settings.apply_all()
		assert_true(Condition.evaluate((data["objectives"] as Array).back()["when"], sim), "last rule is the fallback")
