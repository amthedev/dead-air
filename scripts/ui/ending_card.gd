class_name EndingCard
extends CanvasLayer
## End of Mission 1 (MISSION_01 §10): the outcome, what carries into the campaign, and the
## transmission in the operator's own voice that arrived with the Eco.

var _root: Control
var _text: RichTextLabel
var _mission: String = "m01"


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
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.custom_minimum_size = Vector2(980, 0)
	_text.add_theme_font_size_override("normal_font_size", 26)
	_text.add_theme_font_size_override("bold_font_size", 44)
	box.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var again := Button.new()
	again.text = tr("end.again")
	again.pressed.connect(func() -> void:
		get_tree().paused = false
		Sim.new_game(_mission)
		get_tree().reload_current_scene())
	row.add_child(again)
	var menu := Button.new()
	menu.text = tr("end.menu")
	menu.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	row.add_child(menu)


func show_outcome(outcome: String, results: Dictionary) -> void:
	_mission = Sim.sim.mission_id if Sim.sim else "m01"
	var lines: Array[String] = []
	lines.append("[b]%s[/b]" % tr("end.%s.title" % outcome))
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
