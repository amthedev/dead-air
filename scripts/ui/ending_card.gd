class_name EndingCard
extends CanvasLayer
## The end of a night: the outcome, what carries into the next one, and the way on (the next night;
## after the last, the week from the start). There is no chapter select: the story goes on by itself.

var _root: Control
var _text: RichTextLabel
var _night: Label
var _title: Label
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
	_text.custom_minimum_size = Vector2(980, 0)
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_font_size_override("italics_font_size", 25)
	_text.add_theme_constant_override("line_separation", 6)
	_text.add_theme_color_override("default_color", Color(0.8, 0.79, 0.74))
	box.add_child(_text)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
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
	var menu := MenuTheme.entry_button(tr("end.menu"))
	menu.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	_row.add_child(menu)
	go.grab_focus.call_deferred()


func show_outcome(outcome: String, results: Dictionary) -> void:
	_mission = Sim.sim.mission_id if Sim.sim else "m01"
	SaveSystem.advance_after(_mission)   # the story goes on: "Continue" now starts the next night
	_buttons()
	var lines: Array[String] = []
	var n := SaveSystem.CHAPTERS.find(_mission) + 1
	_night.text = (tr("menu.night") % [n, tr("%s.title" % _mission)]).to_upper() if n > 0 else ""
	_title.text = tr("end.%s.title" % outcome)
	lines.append(tr("end.%s.body" % outcome))
	lines.append("")
	if results.has("hold"):   # chapter 5: the end
		var coda := "end.%s.coda" % outcome
		if tr(coda) != coda:
			lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.fill(tr(coda)))
			lines.append("")
		var hellem := "end.m05.hellem_lost" if results.get("hellem_lost", false) else ("end.m05.hellem_here" if results.get("in_station", false) else "end.m05.hellem_left")
		lines.append("[color=#8a8f86]%s[/color]" % tr(hellem))
		lines.append("[color=#8a8f86]%s[/color]" % (tr("end.m05.hold") % int(results.get("hold", 0) if results.get("hold") != null else 0)))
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
		lines.append("[color=#8a8f86]%s %d[/color]" % [tr("end.trust"), int(results.get("trust", 0))])
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype4"))
		_present(lines)
		return
	if results.has("group_safe"):   # chapter 3
		for spec in [["end.montage", "montage"], ["end.drawer", "drawer_214"], ["end.double", "saw_double"]]:
			lines.append("[color=#8a8f86]%s: %s[/color]" % [tr(spec[0]), tr("ui.yes") if results.get(spec[1], false) else tr("ui.no")])
		lines.append("")
		lines.append("[color=#8a8f86]%s %d[/color]" % [tr("end.trust"), int(results.get("trust", 0))])
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype3"))
		_present(lines)
		return
	if results.has("teo_heard"):   # chapter 2
		lines.append(tr("end.teo") % int(results.get("teo_heard", 0) if results.get("teo_heard") != null else 0))
		if results.get("tape_k", false):
			lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.line("tapes.k_loop_meta"))
		lines.append("")
		lines.append("[color=#8a8f86]%s %d[/color]" % [tr("end.trust"), int(results.get("trust", 0))])
		lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype2"))
		_present(lines)
		return
	lines.append("[color=#8a8f86]%s[/color]" % StoryText.line("end.transmission"))
	var tx := "end.tx_new" if results.get("heard_tx", false) else "end.tx_first"
	lines.append("[i][color=#73ff9e]%s[/color][/i]" % StoryText.line(tx))
	lines.append("")
	lines.append("[color=#8a8f86]%s %d · %s %s · %s %s[/color]" % [tr("end.trust"), int(results.get("trust", 0)),
		tr("end.recorder"), tr("ui.yes") if results.get("recorder", false) else tr("ui.no"),
		tr("end.anomaly"), tr("ui.yes") if results.get("saw_cam03_anomaly", false) else tr("ui.no")])
	lines.append("[color=#8a8f86]%s[/color]" % tr("end.prototype"))
	_present(lines)


func _present(lines: Array[String]) -> void:
	_text.text = "\n".join(lines)
	_root.visible = true
	_root.modulate.a = 0.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	create_tween().tween_property(_root, "modulate:a", 1.0, 2.5)
	AudioDirector.stop_all_loops()
