extends GutTest
## The radio's reply menus in the real station (PLAYTEST_02 items 1, 2 and 6): marks that tell the
## truth about a retry, rows that never wrap or move under the pointer, a list that scrolls and still
## takes clicks, and Hellem answering when she accepts a route.

var station: Station
var radio: RadioConsole


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	radio = station.consoles["radio"] as RadioConsole


func after_each() -> void:
	get_tree().paused = false
	Sim.fast_forward = false


## Hellem on the line, the given signals in hand.
func _contact(ids: Array) -> void:
	radio.frequency = RadioConsole.MARA_FREQ   # she hears the operator only on her frequency
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	for id in ids:
		Sim.sim.signals.discover(str(id), Sim.sim.clock.time_s)


## The station rebuilt for another chapter (each night builds its own consoles).
func _night(mission: String) -> void:
	station.queue_free()
	await wait_frames(1)
	Sim.new_game(mission)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	radio = station.consoles["radio"] as RadioConsole


func _refresh() -> void:
	radio._refresh(0.1)
	await wait_frames(1)


func _open(state: String, route: String = "") -> void:
	radio._menu_state = state
	radio._menu_route = route
	await _refresh()


func _rows() -> Array[Button]:
	var out: Array[Button] = []
	for c in radio._list.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _row(text: String) -> Button:
	for b in _rows():
		if b.text.contains(text):
			return b
	return null


func _mark(b: Button) -> String:
	var l := b.get_node_or_null("Mark") as Label
	return l.text if l else ""


func test_a_refused_contest_invites_a_retry_once_its_requirement_is_met() -> void:
	_contact(["S01", "S02", "S03"])
	assert_false(Sim.intent({"type": "radio.contest", "evidence": "S03"})["accepted"], "two against one")
	assert_false(Sim.intent({"type": "radio.contest", "evidence": "S02"})["accepted"], "the camera says nothing against the road")
	await _open("contest")
	var s03 := _row("S03")
	assert_eq(_mark(s03), RadioConsole.MARK_TRIED, "nothing changed yet: it would fail again")
	assert_eq(s03.get_theme_color("font_color"), UiTheme.PHOSPHOR_DIM, "dim letters")
	assert_true(radio._legend_line.visible, "what ✗ means is on the title line")
	assert_string_contains(radio._legend_line.text, tr("radio.tried"))
	Sim.intent({"type": "signal.inspect", "id": "S01"})   # the bulletin only repeats the camera
	await _refresh()   # no forced rebuild: the menu notices by itself
	s03 = _row("S03")
	assert_eq(_mark(s03), RadioConsole.MARK_RETRY, "S01's metadata changed what S03 is worth")
	assert_eq(s03.get_theme_color("font_color"), UiTheme.AMBER, "not dimmed but lit amber: trying again is invited")
	assert_string_contains(radio._legend_line.text, tr("m01.radio.changed"), "and the title line says why")
	assert_false(s03.disabled)
	assert_false(s03.text.contains(tr("radio.tried")), "the text never says it failed")
	assert_eq(_mark(_row("S02")), RadioConsole.MARK_TRIED, "S02 still fails the same way: its mark stays")
	s03.pressed.emit()
	assert_true(Sim.sim.world.is_flag("mara.doubts_deck"), "and the retry wins")


func test_a_refused_route_invites_a_retry_when_what_refused_it_changes() -> void:
	_contact(["S03", "S11"])
	Sim.sim.world.set_flag("mara.doubts_deck", true)
	Sim.sim.world.add_trust(40 - Sim.sim.world.trust)
	assert_false(Sim.intent({"type": "radio.propose", "route": "walkway", "evidence": "trust"})["accepted"], "not enough trust")
	assert_false(Sim.intent({"type": "radio.propose", "route": "walkway", "evidence": "S11"})["accepted"], "paper vs the sign")
	await _open("evidence", "walkway")
	assert_eq(_mark(_row(tr("radio.trust_me"))), RadioConsole.MARK_TRIED)
	assert_eq(_mark(_row("S11")), RadioConsole.MARK_TRIED)
	Sim.sim.world.add_trust(80 - Sim.sim.world.trust)
	await _refresh()
	assert_eq(_mark(_row(tr("radio.trust_me"))), RadioConsole.MARK_RETRY, "she trusts the operator enough now")
	assert_eq(_mark(_row("S11")), RadioConsole.MARK_TRIED, "a counter-argument stays answered")
	assert_not_null(_row(tr("radio.no_argument")), "no argument is still offered")
	assert_eq(_mark(_row(tr("radio.no_argument"))), "", "never tried: no mark")


func test_rows_are_single_lines_of_one_height() -> void:
	_contact(["S01", "S02", "S03", "S04", "S05", "S07", "S08", "S10", "S14", "S15", "I1"])
	Sim.intent({"type": "radio.contest", "evidence": "S02"})
	Sim.intent({"type": "radio.contest", "evidence": "S05"})
	for menu in [["root", ""], ["contest", ""], ["route", ""]]:
		await _open(menu[0], menu[1])
		await wait_frames(1)
		for b in _rows():
			assert_false(b.text.contains("\n"), "'%s' has no line break" % b.text)
			assert_eq(b.autowrap_mode, TextServer.AUTOWRAP_OFF, "'%s' never wraps" % b.text)
			assert_eq(b.size.y, RadioConsole.ROW_H, "'%s' is one row tall" % b.text)
			var room := b.size.x - 20.0 - (RadioConsole.MARK_W + 4.0 if b.has_node("Mark") else 0.0)
			var width := UiTheme.mono().get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			assert_lte(width, room + 0.5, "'%s' fits whole, no '…'" % b.text)
	var long_row := _row(tr("route.long"))
	assert_not_null(long_row)
	Sim.sim.world.set_flag("mara.doubts_deck", true)
	await _open("evidence", "long")
	await wait_frames(1)
	var i1 := _row("I1")
	assert_not_null(i1, "the long deduction is listed")
	assert_eq(i1.size.y, RadioConsole.ROW_H)
	var font := UiTheme.mono()
	var room := i1.size.x - 20.0 - RadioConsole.MARK_W
	var px := i1.get_theme_font_size("font_size")
	assert_lte(font.get_string_size(i1.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, room + 0.5,
		"a long row shrinks to fit instead of wrapping")


func test_root_options_keep_their_places_when_she_doubts_the_road() -> void:
	_contact(["S01", "S03", "S07"])
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	await _open("root")
	var before: Array[String] = []
	var tops: Array[float] = []
	for b in _rows():
		before.append(b.text)
		tops.append(b.position.y)
	assert_true(before.has(tr("radio.contest")))
	var wait_at := radio._wait.global_position
	assert_false(radio._list.is_ancestor_of(radio._wait), "WAIT is not one of the choices")
	assert_true(Sim.intent({"type": "radio.contest", "evidence": "S03"})["accepted"])
	await _refresh()
	await wait_frames(1)
	var after: Array[String] = []
	for b in _rows():
		after.append(b.text)
	assert_eq(after, before, "same options, same order")
	for i in _rows().size():
		assert_eq(_rows()[i].position.y, tops[i], "'%s' did not move" % after[i])
	var contest := _row(tr("radio.contest"))
	assert_true(contest.disabled, "settled: kept as a greyed line")
	assert_eq(_mark(contest), RadioConsole.MARK_OK)
	assert_false(_row(tr("radio.propose")).disabled)
	assert_eq(radio._wait.global_position, wait_at, "WAIT stays where it was")
	# She leaves on a route: the rows stay, greyed, and the status goes under them.
	await _open("route")
	Sim.intent({"type": "radio.propose", "route": "long", "evidence": "S07"})
	Sim.sim.advance(30.0)
	await _open("root")
	var walking: Array[String] = []
	for b in _rows():
		walking.append(b.text)
	assert_eq(walking.slice(0, 2), before.slice(0, 2), "contest and propose still first")
	assert_true(_row(tr("radio.propose")).disabled, "nothing to propose while she walks")


func test_accepting_the_long_route_says_so() -> void:
	_contact(["S01", "S03", "S07"])
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	Sim.intent({"type": "radio.contest", "evidence": "S03"})
	var heard: Array[String] = []
	Sim.line.connect(func(key: String, _heard: bool) -> void: heard.append(key))
	await _open("evidence", "long")
	_row("S07").pressed.emit()
	assert_eq(Sim.sim.mara.route_id, "long")
	assert_true(heard.has("m01.mara.accept_long"), "she answers when she accepts")
	await _refresh()
	assert_string_contains(radio._log.text, StoryText.line("m01.mara.accept_long"), "and it reaches the radio log")
	assert_ne(tr("m01.mara.accept_long"), "m01.mara.accept_long", "translated")


func test_a_scrolled_list_takes_the_first_click() -> void:
	_contact(["S01", "S02", "S03", "S04", "S05", "S07", "S08", "S09", "S10", "S11", "S12", "S14", "S15"])
	Sim.sim.world.set_flag("mara.doubts_deck", true)
	await _open("evidence", "walkway")
	for i in 6:   # past the click shield (0.1 s a refresh)
		await _refresh()
	var vp := radio._right.viewport
	var over := radio._scroll.global_position + Vector2(180, 120)
	_mouse(vp, over, -1, false)
	for i in 8:
		_mouse(vp, over, MOUSE_BUTTON_WHEEL_DOWN, true)
		_mouse(vp, over, MOUSE_BUTTON_WHEEL_DOWN, false)
		await wait_frames(1)
	assert_gt(radio._scroll.scroll_vertical, 0, "the list scrolled")
	var target: Button = null
	for b in _rows():
		if b.get_global_rect().has_point(over) and b.text.begins_with("S"):
			target = b
	assert_not_null(target, "a signal row under the pointer")
	if target == null:
		return
	var key := target.text.get_slice(" ", 0)
	_mouse(vp, over, MOUSE_BUTTON_LEFT, true)
	Sim.sim.signals.discover("S13", Sim.sim.clock.time_s)   # something new while the button is down
	await _refresh()
	_mouse(vp, over, MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_ne(str(Sim.sim.world.flags.get("tried.walkway.%s" % key, "")), "", "the first click proposed with %s" % key)


func _mouse(vp: SubViewport, at: Vector2, button: int, pressed: bool) -> void:
	var e: InputEvent
	if button < 0:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		e = m
	else:
		var b := InputEventMouseButton.new()
		b.button_index = button as MouseButton
		b.pressed = pressed
		b.factor = 1.0
		b.position = at
		b.global_position = at
		e = b
	vp.push_input(e, true)


func test_a_short_menu_after_a_long_one_has_no_stale_scroll_bar() -> void:
	_contact(["S01", "S02", "S03", "S04", "S05", "S07", "S08", "S10", "S11", "S14", "S15"])
	Sim.sim.world.set_flag("mara.doubts_deck", true)
	await _open("evidence", "walkway")
	await wait_frames(2)
	radio._scroll.scroll_vertical = 10000
	await wait_frames(1)
	assert_gt(radio._scroll.scroll_vertical, 0)
	radio._menu_state = "root"
	radio._refresh(0.1)   # the frame the menu changes: no layout pass of the engine in between
	var bar := radio._scroll.get_v_scroll_bar()
	assert_false(bar.visible, "not even for one frame")
	await _refresh()
	assert_eq(radio._scroll.scroll_vertical, 0, "a menu just opened starts at its top")
	assert_false(bar.visible, "three rows need no scroll bar (the long list's range is gone)")


func test_judging_an_argument_changes_nothing() -> void:
	_contact(["S01", "S03", "S07"])
	var sim := Sim.sim
	var trust := sim.world.trust
	var flags := sim.world.flags.duplicate(true)
	var said: Array[String] = []
	Sim.line.connect(func(key: String, _heard: bool) -> void: said.append(key))
	assert_false(bool(sim.judge_contest("S03")["accepted"]), "two against one")
	assert_true(bool(sim.judge_route("long", "S07")["gate"]), "she has not let go of the road yet")
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	assert_true(bool(sim.judge_contest("S03")["accepted"]))
	assert_eq(sim.world.trust, trust, "no trust spent or earned by asking")
	assert_eq(sim.world.flags, flags, "no flag set by asking")
	assert_true(said.is_empty(), "and Hellem said nothing")


## A double click: the second click, on a menu that just replaced the one clicked, lands nowhere.
func test_the_second_click_of_a_double_click_lands_nowhere() -> void:
	_contact(["S01", "S02", "S03", "S07"])
	Sim.intent({"type": "signal.read", "id": "S07"})   # the warning row is there, under the click
	await _open("contest")
	for i in 6:   # past the click shield (0.1 s a refresh)
		await _refresh()
	var vp := radio._right.viewport
	var s02 := _row("S02")
	var at := s02.get_global_rect().get_center()
	_mouse(vp, at, -1, false)
	_mouse(vp, at, MOUSE_BUTTON_LEFT, true)
	_mouse(vp, at, MOUSE_BUTTON_LEFT, false)
	assert_eq(str(Sim.sim.world.flags.get("tried.contest.S02", "")), "no", "the first click argued with S02")
	await _refresh()   # back at the root, whose rows sit where S02 was
	assert_eq(radio._menu_state, "root")
	_mouse(vp, at, MOUSE_BUTTON_LEFT, true)
	_mouse(vp, at, MOUSE_BUTTON_LEFT, false)
	await _refresh()
	assert_false(Sim.sim.world.is_flag("mara.knows_overpass"), "the second click did not warn her")
	assert_eq(radio._menu_state, "root", "nor opened anything")


func test_chapter_one_choices_stay_out_of_the_station_chapters() -> void:
	for mission in ["m02", "m03", "m05"]:
		await _night(mission)
		await _refresh()
		assert_null(_row(tr("radio.contest")), "%s: no 'the road is not safe'" % mission)
		assert_null(_row(tr("radio.propose")), "%s: no route to propose" % mission)


func test_teo_rows_keep_their_places() -> void:
	await _night("m03")
	radio.frequency = RadioConsole.TEO_FREQ
	await _refresh()
	Sim.sim.advance(Sim.sim.time_until("02:27"))
	await _refresh()
	var answer := _row(StoryText.fill(tr("radio.teo_answer")))
	assert_not_null(answer)
	answer.pressed.emit()
	await _refresh()
	await wait_frames(1)
	var keys := [tr("radio.teo_plan"), tr("radio.teo_hold"), tr("radio.teo_go"), tr("radio.teo_ask")]
	var tops: Array[float] = []
	for k in keys:
		assert_not_null(_row(k), "'%s' is listed" % k)
		tops.append(_row(k).position.y)
	_row(tr("radio.teo_hold")).pressed.emit()
	await _refresh()
	await wait_frames(1)
	for i in keys.size():
		assert_eq(_row(keys[i]).position.y, tops[i], "'%s' did not move" % keys[i])
	assert_true(_row(tr("radio.teo_hold")).disabled, "the signal is given")
	assert_eq(_mark(_row(tr("radio.teo_hold"))), RadioConsole.MARK_OK)
	radio.frequency = 160.0   # tuned away: greyed out, still in place
	await _refresh()
	await wait_frames(1)
	for i in keys.size():
		assert_eq(_row(keys[i]).position.y, tops[i], "'%s' stays put off frequency" % keys[i])
		assert_true(_row(keys[i]).disabled)
	radio.frequency = RadioConsole.TEO_FREQ
	await _refresh()
	assert_false(_row(tr("radio.teo_ask")).disabled, "back on 151.10 he can be asked")
	Sim.sim.eco_active = true   # in the Eco nothing gets through: greyed out (audit 15/10: a silent blip)
	await _refresh()
	assert_true(_row(tr("radio.teo_ask")).disabled, "no asking Teo in the Eco")
	Sim.sim.eco_active = false


func test_long_texts_take_two_lines_instead_of_being_cut() -> void:
	await _night("m05")
	for id in ["C1", "C3", "C6", "F2", "TX"]:
		if Sim.sim.signals.is_defined(id):
			Sim.sim.signals.discover(id, Sim.sim.clock.time_s)
	radio._menu_state = "teo_evidence"   # a plain evidence list, every discovered signal in it
	radio._menu_route = "viaduto"
	radio._menu_signature = ""
	await _refresh()
	await wait_frames(1)
	var font := UiTheme.mono()
	var two_lines := 0
	for b in _rows():
		two_lines += 1 if b.autowrap_mode != TextServer.AUTOWRAP_OFF else 0
		var px := b.get_theme_font_size("font_size")
		assert_gte(px, RadioConsole.ROW_FONT_MIN, "'%s' stays legible" % b.text)
		var room := b.size.x - 20.0 - (RadioConsole.MARK_W + 4.0 if b.has_node("Mark") else 0.0)
		if b.autowrap_mode == TextServer.AUTOWRAP_OFF:
			assert_eq(b.size.y, RadioConsole.ROW_H)
			assert_lte(font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, room + 0.5, "'%s' whole" % b.text)
		else:
			assert_eq(b.size.y, RadioConsole.ROW_H2, "'%s' is a fixed two-line row" % b.text)
			assert_lte(font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, room, px).y,
				2.0 * font.get_height(px) + 0.5, "'%s' fits its two lines" % b.text)
	assert_gt(two_lines, 0, "the chapter's long signals are listed whole, on two lines")


## Waits on the screens count real seconds (Allan, 14/10): Hellem's errand countdown too.
func test_hellems_errand_counts_down_in_real_seconds() -> void:
	await _night("m02")
	Sim.sim.signals.discover("K1", Sim.sim.clock.time_s)
	var r := Sim.intent({"type": "mara.task", "task": "feeder_b_off"})
	assert_true(bool(r.get("ok", false)), "she takes the errand")
	await _refresh()
	var left := float(Sim.sim.task["left"])
	var real := ceili(PowerConsole.real(left))
	assert_ne(real, ceili(left), "the clock runs faster than real time tonight")
	var shown := ""
	for c in radio._list.get_children():
		if c is Label and (c as Label).text.contains(tr("task.feeder_b_off")):
			shown = (c as Label).text
	assert_eq(shown, tr("radio.mara_busy") % [tr("task.feeder_b_off"), real])


## The shield takes clicks only: the pointer still lights the row under it, and the list starts dark
## for a moment (no ghost of the old menu) and then shows.
func test_the_click_shield_keeps_hover_and_the_swap_blanks_briefly() -> void:
	_contact(["S01", "S03"])
	await _open("route")
	assert_gt(radio._shield_left, 0.0, "a menu just opened is shielded")
	assert_eq(radio._list.modulate.a, 0.0, "and dark for a moment")
	var vp := radio._right.viewport
	var row := _row(tr("route.long"))
	var at := row.get_global_rect().get_center()
	_mouse(vp, at + Vector2(1, 0), -1, false)
	_mouse(vp, at, -1, false)
	await wait_frames(1)
	assert_true(row.is_hovered(), "the row under the pointer lights up even while shielded")
	_mouse(vp, at, MOUSE_BUTTON_LEFT, true)
	_mouse(vp, at, MOUSE_BUTTON_LEFT, false)
	assert_eq(radio._menu_state, "route", "but its click is swallowed")
	for i in 8:
		await _refresh()
	assert_eq(radio._list.modulate.a, 1.0, "the new rows show after the blank")


## Playtest 02 (item 8): Hellem is heard only on 147.30. Off it, after contact, her line is missed,
## the log says where to tune, and she repeats it once the receiver is back on her frequency.
func test_off_frequency_lines_are_missed_and_repeated_on_retune() -> void:
	_contact([])
	await _refresh()
	var heard: Array = []
	radio.line_received.connect(func(key: String, audible: bool) -> void: heard.append([key, audible]))
	var notes: Array[String] = []
	radio.off_tune.connect(func(text: String) -> void: notes.append(text))
	radio.frequency = 149.30   # the playtest's tuning: "SIGNAL ........"
	Sim.sim.line_requested.emit("m01.mara.impatient", true)
	assert_eq(heard, [["m01.mara.impatient", false]], "off frequency the line is not heard")
	assert_true(radio._log.text.contains(tr("radio.off_tune") % RadioConsole._freq_text(RadioConsole.MARA_FREQ)),
		"the log says she is calling, and where")
	assert_false(radio._log.text.contains(tr("m01.mara.impatient")), "and not what she said")
	assert_eq(notes.size(), 1, "a note on the screen says to tune the radio")
	radio.frequency = RadioConsole.MARA_FREQ
	radio._tuned_time = 0.0
	await _refresh()
	assert_eq(heard.size(), 1, "not repeated before the receiver settles on her")
	for i in 12:
		await _refresh()
	assert_eq(heard.back(), ["m01.mara.impatient", true], "back on 147.30 she says it again")
	assert_true(radio._log.text.contains(tr("m01.mara.impatient")))
	assert_true(radio._missed.is_empty(), "said once, not again")


## Near her frequency a line bleeds through in fragments; far from it, only the call.
func test_near_her_frequency_a_line_comes_in_fragments() -> void:
	var text := "one two three four five six seven eight nine ten"
	var some := RadioConsole.garble(text, 0.5, 7)
	assert_ne(some, text)
	assert_true(some.contains("…"))
	assert_eq(some, RadioConsole.garble(text, 0.5, 7), "the same fragments every time")
	assert_eq(RadioConsole.garble(text, 1.0, 7), text)
	assert_eq(RadioConsole.garble(text, 0.0, 7), "…")


## A reply sent off her frequency reaches no one: nothing is argued, and the log says why.
func test_a_reply_off_frequency_is_not_heard() -> void:
	_contact(["S01", "S03"])
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	await _open("contest")
	radio.frequency = 160.0
	for i in 6:
		await _refresh()
	_row("S03").pressed.emit()
	assert_false(Sim.sim.world.is_flag("mara.doubts_deck"), "she did not hear the argument")
	assert_false(Sim.sim.world.flags.has("tried.contest.S03"), "nor was it counted as tried")
	assert_true(radio._log.text.contains(RadioConsole._freq_text(160.0)), "the log says where the set is tuned")
	radio.frequency = RadioConsole.MARA_FREQ
	await _open("contest")
	for i in 6:
		await _refresh()
	_row("S03").pressed.emit()
	assert_true(Sim.sim.world.is_flag("mara.doubts_deck"), "on her frequency the same argument lands")


## Playtest 02 (item 7): the overpass warning shows only once the chained gate was read on the board.
func test_overpass_row_waits_for_the_chain_to_be_read() -> void:
	_contact(["S01", "S03", "S07"])
	await _refresh()
	assert_null(_row(tr("m01.radio.overpass")), "S07 on file, not read: no warning to give")
	Sim.intent({"type": "signal.read", "id": "S07"})
	for i in 6:
		await _refresh()
	assert_not_null(_row(tr("m01.radio.overpass")), "read on the board: the warning is offered")


## One click goes to the next station the operator knows, and the button says which (playtest 03:
## from 144.10 to Teo's 151.10 was 14 clicks on ">>" every night). Teo joins once he is known. The
## dial sweeps there (the hand first), and pressed again it steps on along the list.
func test_memory_button_goes_to_the_next_known_station() -> void:
	radio.frequency = 144.10
	await _refresh()
	assert_almost_eq(radio.next_known(), RadioConsole.MARA_FREQ, 0.001, "from the bottom of the band: Hellem first")
	assert_string_contains(radio._memory.text, "147", "the button names where it goes")
	radio._memory_shield = 0.0
	radio._memory.pressed.emit()
	radio._refresh(0.05)
	assert_false(radio.tuned_to(RadioConsole.MARA_FREQ), "the dial sweeps, it does not jump")
	_press_memory_done()
	assert_true(radio.tuned_to(RadioConsole.MARA_FREQ), "one click lands on 147.30")
	_press_memory()
	assert_true(radio.tuned_to(RadioConsole.DC_FREQ), "then the civil defence, the card's other line")
	_press_memory()
	assert_true(radio.tuned_to(RadioConsole.MARA_FREQ), "past the last one it goes round; Teo is not known yet")
	Sim.sim.world.set_flag("teo.calling", true)
	_press_memory()
	assert_true(radio.tuned_to(RadioConsole.TEO_FREQ), "whoever is calling comes first")
	_press_memory()
	assert_true(radio.tuned_to(RadioConsole.DC_FREQ), "pressed again it steps on (no 151.10 <-> 152.40 loop)")
	_press_memory()
	assert_true(radio.tuned_to(RadioConsole.MARA_FREQ), "and round the whole list")


func _press_memory() -> void:
	radio._memory_shield = 0.0
	radio._memory.pressed.emit()
	_press_memory_done()


func _press_memory_done() -> void:
	for i in 100:
		radio._refresh(0.05)
