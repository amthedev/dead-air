class_name PowerConsole
extends Console
## Power distribution (MISSION_01 §7): the panel model with the main breaker lever, and a control
## screen listing every load with its units. Over capacity trips the breaker: the station goes
## dark and the player has to reset it here, by the lever or the screen.

const MODEL := preload("res://assets/models/station/power_panel.glb")

var _rows: VBoxContainer
var _demand: Label
var _bar: ProgressBar
var _breaker: Label
var _reset: Button
var _row_buttons: Dictionary = {}   # load id -> Button
var _lever: Interactable


func _build() -> void:
	instance_model(MODEL)
	add_blocker(Vector3(1.22, 1.8, 0.54), Vector3(0, 0.9, 0))
	var b := StationBuilder
	var steel := b.paint(Color(0.3, 0.34, 0.31), 0.6, 0.3)
	b.box(self, Vector3(0.7, 1.0, 0.5), Vector3(1.05, 0.5, 0.1), steel)
	b.box(self, Vector3(0.66, 0.5, 0.14), Vector3(1.05, 1.25, -0.02), steel)
	add_blocker(Vector3(0.7, 1.5, 0.5), Vector3(1.05, 0.75, 0.1))
	var t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(1.05, 1.25, 0.11))
	add_screen(Vector2(0.56, 0.42), t, Vector2i(640, 480))
	add_interactable("console.power", Vector3(0.7, 0.6, 0.4), Vector3(1.05, 1.2, 0.25))
	focus.transform = Transform3D(Basis(), Vector3(1.02, 1.4, 0.66)).looking_at(Vector3(1.05, 1.25, 0.11), Vector3.UP)
	_lever = Interactable.new("console.breaker", Vector3(0.35, 0.5, 0.3))
	_lever.position = Vector3(0.38, 1.2, 0.35)
	add_child(_lever)
	_lever.used.connect(func(_p: Node) -> void: _reset_breaker())
	_build_ui()


func _build_ui() -> void:
	var root := UiTheme.screen_root(screens[0].viewport)
	root.add_child(_at(UiTheme.label(tr("power.title"), 24, UiTheme.PHOSPHOR_DIM), Vector2(14, 6)))
	_demand = _at(UiTheme.label("", 30), Vector2(14, 34))
	root.add_child(_demand)
	_bar = ProgressBar.new()
	_bar.position = Vector2(320, 44)
	_bar.size = Vector2(300, 22)
	_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.PHOSPHOR
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.12, 0.07)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", bg)
	root.add_child(_bar)
	_breaker = _at(UiTheme.label("", 24), Vector2(14, 72))
	root.add_child(_breaker)
	_reset = Button.new()
	_reset.text = tr("power.reset")
	_reset.position = Vector2(14, 104)
	_reset.add_theme_font_size_override("font_size", 22)
	_reset.pressed.connect(_reset_breaker)
	root.add_child(_reset)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 146)
	scroll.size = Vector2(620, 328)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.custom_minimum_size = Vector2(604, 0)
	_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_rows)


func _at(c: Control, pos: Vector2) -> Control:
	c.position = pos
	return c


func _reset_breaker() -> void:
	var ok := bool(Sim.intent({"type": "power.reset_breaker"}).get("ok", false))
	AudioDirector.play_sfx("breaker" if ok else "thunk", -2.0, 1.0 if ok else 0.7)


func _refresh(_delta: float) -> void:
	var p := Sim.sim.power
	_demand.text = "%s %d/%d U" % [tr("power.load"), p.demand(), p.capacity]
	_bar.max_value = p.capacity
	_bar.value = p.demand()
	_breaker.text = tr("power.breaker_ok") if p.breaker_ok else tr("power.breaker_tripped")
	if not p.breaker_ok and p.lockout_left > 0.0:
		_breaker.text += "  " + tr("power.lockout") % int(ceil(p.lockout_left))
	_breaker.add_theme_color_override("font_color", UiTheme.PHOSPHOR if p.breaker_ok else UiTheme.ALERT)
	_reset.visible = not p.breaker_ok
	if _row_buttons.is_empty():
		_build_rows()
	# Update in place: rebuilding while the player clicks would drop the click.
	for id in p.ids():
		var row: Button = _row_buttons[id]
		var def := p.definition(id)
		row.set_pressed_no_signal(p.is_switched(id))
		var note := ""
		if def.has("pulse_seconds"):
			note = tr("power.pulse") % int(def["pulse_seconds"]) if p.pulse_left(id) <= 0.0 else tr("power.pulsing") % int(p.pulse_left(id))
		elif def.has("warmup_seconds") and p.is_switched(id) and p.warmup_left(id) > 0.0:
			note = tr("power.warming") % int(p.warmup_left(id))
		row.text = "%s %-22s %dU  %s" % ["[■]" if p.is_switched(id) else "[ ]", tr(str(def.get("label_key", id))), int(def["units"]), note]


func _build_rows() -> void:
	var p := Sim.sim.power
	for id in p.ids():
		var load_id: String = id
		var row := Button.new()
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 24)
		row.custom_minimum_size = Vector2(600, 0)
		row.toggled.connect(func(on: bool) -> void:
			var result := Sim.intent({"type": "power.switch", "load": load_id, "on": on})
			if result.get("result", "") == "tripped":
				AudioDirector.play_sfx("breaker", 0.0, 0.8)
			else:
				AudioDirector.play_sfx("relay", -6.0))
		_rows.add_child(row)
		_row_buttons[load_id] = row
