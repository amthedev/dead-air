class_name SignalBoard
extends Console
## The Signal Board (MISSION_01 §5, TECH_DESIGN §5): every discovered signal with its source,
## relay chain and timestamps; conflicts listed at the top without a verdict; "open metadata"
## reveals dependencies (the bulletin only repeats CAM-01) and source notes.

var _list: VBoxContainer
var _detail: RichTextLabel
var _conflicts: RichTextLabel
var _header: Label
var _inspect: Button
var _relay_log: Button
var _selected: String = ""
var _signature: String = ""


func _build() -> void:
	power_load = "board"
	var b := StationBuilder
	var steel := b.paint(Color(0.32, 0.37, 0.34), 0.6, 0.3)
	b.box(self, Vector3(1.1, 1.0, 0.55), Vector3(0, 0.5, 0), steel)
	b.box(self, Vector3(1.1, 0.75, 0.25), Vector3(0, 1.38, -0.15), steel)
	b.box(self, Vector3(0.84, 0.62, 0.02), Vector3(0, 1.38, -0.015), b.paint(Color(0.05, 0.05, 0.05), 0.3))
	add_blocker(Vector3(1.1, 1.75, 0.55), Vector3(0, 0.875, 0))
	add_interactable("console.board", Vector3(1.1, 0.8, 0.4), Vector3(0, 1.3, 0.2))
	add_screen(Vector2(0.8, 0.6), Transform3D(Basis(), Vector3(0, 1.38, 0.0)), Vector2i(800, 600))
	focus.transform = Transform3D(Basis(), Vector3(0, 1.45, 0.82)).looking_at(Vector3(0, 1.36, 0.0), Vector3.UP)
	_build_ui()


func _build_ui() -> void:
	var root := UiTheme.screen_root(screens[0].viewport)
	_header = UiTheme.label("", 26, UiTheme.PHOSPHOR_DIM)
	_header.position = Vector2(16, 8)
	root.add_child(_header)
	_conflicts = RichTextLabel.new()
	_conflicts.bbcode_enabled = true
	_conflicts.position = Vector2(16, 42)
	_conflicts.size = Vector2(768, 96)
	_conflicts.add_theme_font_size_override("normal_font_size", 22)
	root.add_child(_conflicts)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 146)
	scroll.size = Vector2(300, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(284, 0)
	scroll.add_child(_list)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.position = Vector2(326, 146)
	_detail.size = Vector2(462, 390)
	_detail.add_theme_font_size_override("normal_font_size", 22)
	root.add_child(_detail)
	_inspect = Button.new()
	_inspect.text = tr("board.open_meta")
	_inspect.position = Vector2(326, 544)
	_inspect.add_theme_font_size_override("font_size", 24)
	_inspect.pressed.connect(func() -> void:
		Sim.intent({"type": "signal.inspect", "id": _selected})
		AudioDirector.play_sfx("blip", -10.0)
		_signature = "")
	root.add_child(_inspect)
	_relay_log = Button.new()
	_relay_log.text = tr("board.relay_log")
	_relay_log.position = Vector2(560, 6)
	_relay_log.add_theme_font_size_override("font_size", 20)
	_relay_log.add_theme_color_override("font_color", UiTheme.AMBER)
	_relay_log.pressed.connect(func() -> void:
		Sim.intent({"type": "signal.observe", "id": "S13"})
		_selected = "S13"
		AudioDirector.play_sfx("blip", -10.0))
	root.add_child(_relay_log)


func _refresh(_delta: float) -> void:
	var sim := Sim.sim
	_header.text = "%s   %s 3 · %s" % [tr("board.title"), tr("cam.day"), MissionClock.format(sim.clock.time_s)]
	_relay_log.visible = sim.world.is_flag("cam03.anomaly_logged") and not sim.signals.is_discovered("S13")
	var ids := sim.signals.discovered_ids()
	var sig := "%s|%s|%d" % [",".join(ids), _selected, sim.signals.to_dict()["inspected"].size()]
	if sig == _signature:
		return
	_signature = sig
	if _selected == "" and not ids.is_empty():
		_selected = ids[ids.size() - 1]
	for c in _list.get_children():
		c.queue_free()
	for id in ids:
		var sid: String = id
		var b := Button.new()
		b.text = "%s %s" % [sid, tr("sig.%s.short" % sid)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size = Vector2(284, 0)
		b.clip_text = true
		if sid == _selected:
			b.add_theme_color_override("font_color", Color.BLACK)
			b.add_theme_stylebox_override("normal", (UiTheme.screen_theme().get_stylebox("hover", "Button")))
		b.pressed.connect(func() -> void:
			_selected = sid
			AudioDirector.play_sfx("button", -12.0))
		_list.add_child(b)
	if ids.is_empty():
		_list.add_child(UiTheme.label(tr("board.empty"), 22, UiTheme.PHOSPHOR_DIM))
	_conflicts.text = _conflict_text(sim)
	_detail.text = _detail_text(sim, _selected) if _selected != "" else ""
	_inspect.visible = _selected != "" and not sim.signals.is_inspected(_selected)


func _conflict_text(sim: Simulation) -> String:
	var lines: Array[String] = []
	for c in sim.signals.conflicts():
		var parts: Array[String] = []
		for value in c["values"]:
			parts.append("%s %s" % [tr("val.%s" % value), "/".join(c["values"][value])])
		lines.append("[color=#ffb347]%s[/color] %s: %s" % [tr("board.conflict"), tr("fact.%s" % c["fact"]), "  ×  ".join(parts)])
	if lines.is_empty():
		return "[color=#2f6b40]%s[/color]" % tr("board.no_conflict")
	return "\n".join(lines)


func _detail_text(sim: Simulation, id: String) -> String:
	var def := sim.signals.definition(id)
	var src: Dictionary = sim.signals.sources.get(def["source"], {})
	var out: Array[String] = []
	out.append("[b]%s[/b]  %s" % [id, tr("sig.%s.short" % id)])
	out.append("%s: %s" % [tr("board.source"), tr(str(src.get("label_key", "")))])
	out.append("%s: %s → RK-7" % [tr("board.chain"), " → ".join(src.get("chain", []))])
	out.append("%s: %s" % [tr("board.observed"), _time_text(str(def.get("observed_at", "live")), sim)])
	if def.has("received_at"):
		out.append("%s: %s" % [tr("board.received"), def["received_at"]])
	out.append("[color=#73ff9e]%s:[/color]" % tr("board.claims"))
	for claim in def.get("claims", []):
		var support := sim.signals.independent_support(claim["fact"], claim["value"])
		out.append("  • %s: %s  [color=#2f6b40](%s %d)[/color]" % [tr("fact.%s" % claim["fact"]), tr("val.%s" % claim["value"]), tr("board.support"), support])
	if def.get("claims", []).is_empty():
		out.append("  • %s" % tr("sig.%s.note" % id))
	if sim.signals.is_inspected(id):
		var deps := sim.signals.revealed_dependencies(id)
		out.append("%s: %s" % [tr("board.depends"), ", ".join(deps) if not deps.is_empty() else tr("board.none")])
		for meta in def.get("meta", []):
			out.append("[color=#ffb347]› %s[/color]" % tr("meta.%s" % meta))
	return "\n".join(out)


func _time_text(observed: String, sim: Simulation) -> String:
	if observed == "live":
		return "%s (%s)" % [tr("board.live"), MissionClock.format(sim.clock.time_s)]
	return observed
