class_name EndingCard
extends CanvasLayer
## The end of a night: the outcome, what carries into the next one, and the way on (the next night;
## after the last, the week from the start). There is no chapter select: the story goes on by itself.

var _root: Control
var _text: RichTextLabel
var _night: Label
var _title: Label
var _failed := false
var _outcome: String = ""
var _scroll: ScrollContainer
var _mission: String = "m01"
var _row: VBoxContainer


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = MenuTheme.build()
	_root.visible = false
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	# "NIGHT 1 · 04:12" in phosphor, the outcome in stencil, then what happened.
	_night = Label.new()
	_night.add_theme_font_override("font", UiTheme.mono())
	_night.add_theme_font_size_override("font_size", 22)
	_night.add_theme_color_override("font_color", Color(UiTheme.PHOSPHOR_DIM, 0.9))
	box.add_child(_night)
	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.stencil())
	_title.add_theme_font_size_override("font_size", 92)
	_title.add_theme_color_override("font_color", MenuTheme.INK)
	box.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(980, 0)
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_font_size_override("italics_font_size", 25)
	_text.add_theme_constant_override("line_separation", 6)
	_text.add_theme_color_override("default_color", Color(0.8, 0.79, 0.74))
	_scroll = ScrollContainer.new()   # a long ending scrolls; the buttons below always show
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_text)
	box.add_child(_scroll)
	box.add_child(ScrollCue.new(_scroll, Color(0.79, 0.73, 0.54)))   # a long ending: more below
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 0)
	box.add_child(gap)
	_row = VBoxContainer.new()
	_row.add_theme_constant_override("separation", 2)
	box.add_child(_row)


## The way on: the next night (the story goes on by itself), or, after the last one, the week from
## the start; and the menu.
func _buttons() -> void:
	for c in _row.get_children():
		c.queue_free()
	var next := SaveSystem.next_chapter()
	if Demo.on() and not _failed:   # (the free first night ends here: the week goes on in the full game)
		_demo_buttons()
		return
	if _failed:   # only the night again (from its start, or from its decision), or the menu
		var retry := MenuTheme.entry_button(tr("end.try_again"))
		retry.pressed.connect(func() -> void:
			get_tree().paused = false
			SaveSystem.replay(_mission)
			get_tree().reload_current_scene())
		_row.add_child(retry)
		_decision_button()
		var back := MenuTheme.entry_button(tr("end.menu"))
		back.pressed.connect(func() -> void:
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
		_row.add_child(back)
		retry.grab_focus.call_deferred()
		return
	var go := MenuTheme.entry_button(tr("end.next_night" if next != "" and next != "end" else "end.new_journey"))
	if next != "" and next != "end":
		go.pressed.connect(func() -> void:
			get_tree().paused = false
			Sim.new_game(next)
			get_tree().reload_current_scene())
	else:
		go.pressed.connect(func() -> void:
			get_tree().paused = false
			SaveSystem.start_over()
			Sim.new_game(SaveSystem.CHAPTERS[0])
			get_tree().reload_current_scene())
	_row.add_child(go)
	var again := MenuTheme.entry_button(tr("end.replay_night"))
	again.pressed.connect(func() -> void:
		get_tree().paused = false
		SaveSystem.replay(_mission)
		get_tree().reload_current_scene())
	_row.add_child(again)
	_decision_button()
	var menu := MenuTheme.entry_button(tr("end.menu"))
	menu.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	_row.add_child(menu)
	go.grab_focus.call_deferred()


## The night again from its last decision point, with the moment it goes back to.
func _decision_button() -> void:
	# The night again from its last decision point (audit 15/10: a whole night is 36 to 82 real
	# minutes to try one decision another way), with the moment it goes back to.
	var point := SaveSystem.decision_point(_mission)
	if not point.is_empty():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		var from := MenuTheme.entry_button(tr("end.replay_decision"))
		from.pressed.connect(func() -> void:
			get_tree().paused = false
			if SaveSystem.replay_from_decision(_mission):
				get_tree().reload_current_scene())
		box.add_child(from)
		var detail := Label.new()
		detail.text = decision_detail(_mission, point)
		detail.add_theme_font_size_override("font_size", 19)
		detail.add_theme_color_override("font_color", Color(0.62, 0.62, 0.58))
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 28)
		pad.add_child(detail)
		box.add_child(pad)
		_row.add_child(box)


## "03:14, before proposing a route to Hellem": when the decision point is and what it is before.
static func decision_detail(mission_id: String, point: Dictionary) -> String:
	var label := TranslationServer.translate("decision.%s.%s" % [mission_id, str(point.get("id", ""))])
	return TranslationServer.translate("end.replay_decision_at") % [MissionClock.format(float(point.get("time_s", 0.0))), label]


## The shift report under the outcome (13/10 UX audit: an ending should say what decided the night
## and what else was possible): what decided it, another way, and how much of the night was seen.
## One outcome can be reached in opposite ways (the long way: led there by the player, or she gave
## up waiting), so the lines may come in variants chosen by how the night went: see report_variant.
static func report(outcome: String, sim: Simulation) -> Array[String]:
	var out: Array[String] = ["", "[color=#c9b98a]%s[/color]" % TranslationServer.translate("end.report")]
	var variant := report_variant(outcome, sim)
	var decided := _report_key("end.%s.decided" % outcome, variant)
	if TranslationServer.translate(decided) != decided:
		out.append("[color=#b8b4a8]%s[/color]" % _fill_facts(TranslationServer.translate(decided), sim))
	var other := _report_key("end.%s.other" % outcome, variant)
	if TranslationServer.translate(other) != other:
		out.append("[color=#8a8f86]%s %s[/color]" % [TranslationServer.translate("end.other_way"), _fill_facts(TranslationServer.translate(other), sim)])
	if sim:
		out.append("[color=#8a8f86]%s[/color]" % (TranslationServer.translate("end.signals") % [sim.signals.discovered_ids().size(), sim.signals.ids().size()]))
	return out


## The week's pieces night five's hidden frame asks for (m05 acts.send_d1) that the campaign did not
## keep, by name ("Hellem's recorder (day 3)"); empty with all of them.
static func missing_pieces(sim: Simulation) -> Array[String]:
	var out: Array[String] = []
	if sim == null:
		return out
	var w := sim.world
	for spec: Array in [["carry.recorder", "end.piece.recorder"], ["carry.teo_heard", "end.piece.teo"], ["carry.tape_k", "end.piece.tape_k"],
			["carry.drawer_214", "end.piece.drawer"]]:
		var v: Variant = w.flag(spec[0])
		if v == null or (v is bool and not v) or ((v is int or v is float) and float(v) < 1.0):
			out.append(str(TranslationServer.translate(spec[1])))
	if not w.is_flag("carry.lab_video") and not w.is_flag("carry.lab_tape"):
		out.append(str(TranslationServer.translate("end.piece.lab")))
	return out


## "{fact:se07.tripped_at}" in a report line: that fact as the night left it (a time, a state), so the
## report can say when the player acted ("You tripped SE-07 at 03:33; the arc came first").
static func _fill_facts(text: String, sim: Simulation) -> String:
	if sim == null or not text.contains("{fact:"):
		return text
	var re := RegEx.create_from_string("\\{fact:([^}]+)\\}")
	for m in re.search_all(text):
		var value: Variant = sim.world.fact(m.get_string(1))
		text = text.replace(m.get_string(0), str(value) if value != null else "?")
	return text


## Which variant of the shift report fits the night ("" = the plain lines). mission.json
## "report_variants": {outcome: [{"when": condition, "variant": name}, ...]}, the first match wins.
## A variant's lines are end.<outcome>.decided.<variant> and end.<outcome>.other.<variant>; either
## may be left out, and then the plain line is used.
static func report_variant(outcome: String, sim: Simulation) -> String:
	if sim == null:
		return ""
	var variants: Dictionary = sim.mission_data().get("report_variants", {})
	for rule: Dictionary in variants.get(outcome, []):
		if Condition.evaluate(rule.get("when", {}), sim):
			return str(rule["variant"])
	return ""


static func _report_key(base: String, variant: String) -> String:
	if variant != "":
		var key := "%s.%s" % [base, variant]
		if TranslationServer.translate(key) != key:
			return key
	return base


func show_outcome(outcome: String, results: Dictionary) -> void:
	_outcome = outcome
	_mission = Sim.sim.mission_id if Sim.sim else "m01"
	_failed = Sim.sim != null and Sim.sim.failed()
	if _failed:   # (lost: the story stays on this night; "Continue" plays it again)
		SaveSystem.stay_on(_mission)
	else:
		SaveSystem.advance_after(_mission)   # the story goes on: "Continue" now starts the next night
	_buttons()
	var lines: Array[String] = []
	var n := SaveSystem.CHAPTERS.find(_mission) + 1
	var day := int(Sim.sim.mission_data().get("day", n + 2)) if Sim.sim else n + 2   # (the day the clocks say, as the menu: R3b)
	_night.text = (tr("menu.night") % [day, tr("%s.title" % _mission)]).to_upper() if n > 0 else ""
	_title.text = tr("end.%s.title" % outcome)
	lines.append(tr("end.%s.body" % outcome))
	lines.append("")
	if _failed:
		lines.append("[color=#d9826b]%s[/color]" % tr("end.failed"))
		lines.append("")
	if results.has("hold"):   # chapter 5: the end
		var coda := "end.%s.coda" % outcome
		if tr(coda) != coda:
			lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.fill(tr(coda)))
			lines.append("")
		var hellem := "end.m05.hellem_lost" if results.get("hellem_lost", false) else ("end.m05.hellem_here" if results.get("in_station", false) else "end.m05.hellem_left")
		lines.append("[color=#8a8f86]%s[/color]" % tr(hellem))
		lines.append("[color=#8a8f86]%s[/color]" % (tr("end.m05.hold") % int(results.get("hold", 0) if results.get("hold") != null else 0)))
		var missing := missing_pieces(Sim.sim) if outcome != "antes" else []
		if not missing.is_empty():   # (what the week did not keep: no one has to replay it all to find out; R3b)
			lines.append("[color=#8a8f86]%s[/color]" % (tr("end.m05.missing") % ", ".join(missing)))
		lines.append("")
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype5"))
		_present(lines)
		return
	if results.has("lab_reached"):   # chapter 4
		var hellem := "end.hellem_left" if results.get("hellem_left", false) else ("end.hellem_stays" if results.get("confessed", false) else "")
		if hellem != "":
			lines.append("[color=#8a8f86]%s[/color]" % StoryText.fill(tr(hellem)))
		lines.append("[color=#8a8f86]%s: %s · %s: %s[/color]" % [tr("end.scar"), tr("ui.yes") if results.get("scar", false) else tr("ui.no"),
			tr("end.robot_lost"), tr("ui.yes") if results.get("robot_lost", false) else tr("ui.no")])
		lines.append("")
		lines.append("[color=#8a8f86]%s[/color]" % trust_words(int(results.get("trust", 0))))
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype4"))
		_present(lines)
		return
	if results.has("group_safe"):   # chapter 3
		for spec in [["end.montage", "montage"], ["end.drawer", "drawer_214"], ["end.double", "saw_double"]]:
			lines.append("[color=#8a8f86]%s: %s[/color]" % [tr(spec[0]), tr("ui.yes") if results.get(spec[1], false) else tr("ui.no")])
		lines.append("")
		lines.append("[color=#8a8f86]%s[/color]" % trust_words(int(results.get("trust", 0))))
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype3"))
		_present(lines)
		return
	if results.has("teo_heard"):   # chapter 2
		lines.append(tr("end.teo") % int(results.get("teo_heard", 0) if results.get("teo_heard") != null else 0))
		if results.get("tape_k", false):
			lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.line("tapes.k_loop_meta"))
		lines.append("")
		lines.append("[color=#8a8f86]%s[/color]" % trust_words(int(results.get("trust", 0))))
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype2"))
		_present(lines)
		return
	lines.append("[color=#8a8f86]%s[/color]" % StoryText.line("end.transmission"))
	var tx := "end.tx_new" if results.get("heard_tx", false) else "end.tx_first"
	lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.line(tx))
	lines.append("")
	lines.append("[color=#8a8f86]%s · %s %s · %s %s[/color]" % [trust_words(int(results.get("trust", 0))),
		tr("end.recorder"), tr("ui.yes") if results.get("recorder", false) else tr("ui.no"),
		tr("end.anomaly"), tr("ui.yes") if results.get("saw_cam03_anomaly", false) else tr("ui.no")])
	lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype"))
	_present(lines)


## Her trust at the end, in words (it is never a number on screen).
static func trust_words(trust: int) -> String:
	var level := "end.trust.low" if trust < 40 else ("end.trust.mid" if trust < 65 else "end.trust.high")
	return TranslationServer.translate(level)


func _present(lines: Array[String]) -> void:
	# The report right under what happened (the details after it may need scrolling).
	var rep := report(_outcome, Sim.sim)
	for i in rep.size():
		lines.insert(mini(1 + i, lines.size()), rep[i])
	_text.text = "\n".join(lines)
	_fit_text.call_deferred()
	_root.visible = true
	_root.modulate.a = 0.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	create_tween().tween_property(_root, "modulate:a", 1.0, 2.5)
	AudioDirector.stop_all_loops()


func _fit_text() -> void:
	# Night, title and gaps (~290 px), and the buttons under the text (three, or four with the decision).
	var room := get_viewport().get_visible_rect().size.y - 290.0 - _row.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(1000, minf(room, _text.get_content_height() + 8.0))


func _process(delta: float) -> void:
	if _root.visible and _scroll:   # the stick scrolls a long ending (the buttons keep the focus)
		var stick := Input.get_axis("look_up", "look_down")
		if absf(stick) > 0.2:
			_scroll.scroll_vertical += int(stick * 700.0 * delta)


## The free first night is over: what comes next is in the full game (the store page), or this night
## again, or the menu.
func _demo_buttons() -> void:
	var line := Label.new()
	line.text = tr("demo.end")
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(900, 0)
	line.add_theme_font_size_override("font_size", 24)
	line.add_theme_color_override("font_color", UiTheme.AMBER)
	_row.add_child(line)
	var buy := MenuTheme.entry_button(tr("demo.buy"))
	buy.pressed.connect(func() -> void: OS.shell_open(Demo.STORE_URL))
	_row.add_child(buy)
	var again := MenuTheme.entry_button(tr("end.replay_night"))
	again.pressed.connect(func() -> void:
		get_tree().paused = false
		SaveSystem.replay(_mission)
		get_tree().reload_current_scene())
	_row.add_child(again)
	var menu := MenuTheme.entry_button(tr("end.menu"))
	menu.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	_row.add_child(menu)
	buy.grab_focus.call_deferred()
