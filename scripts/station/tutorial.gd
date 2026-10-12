class_name Tutorial
extends CanvasLayer
## Teaching the game (Allan: "I don't know how to play it myself: the game should teach first").
## Three layers, all from data/tutorial/<mission>.json:
##   • the shift procedure: step-by-step orientation at the start of a fresh chapter, with an arrow
##     over the console to use; the mission clock is held until it ends (or is skipped);
##   • "what to do now": one line derived from the Simulation, first matching rule wins;
##   • first-use tips: the first time a console is used, a short note on its controls.
## Step conditions are mission conditions, or {"ui": ...} for things only the station knows:
## "looked", "near:<console>", "focus:<console>", "unfocused", "waited".
## Text keys may carry {action} tokens, replaced by the key or button bound to that action.

signal finished

const TIP_SECONDS := 9.0

var active: bool = false
var _station: Station
var _steps: Array = []
var _objectives: Array = []
var _release_key: String = ""
var _index: int = 0
var _panel: PanelContainer
var _title: Label
var _body: Label
var _skip: Label
var _objective: Label
var _tip: Label
var _tip_left: float = 0.0
var _arrow: Label3D
var _look_accum: float = 0.0
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0
var _waited: bool = false
var _release_left: float = 0.0


func _init(station: Station) -> void:
	_station = station
	layer = 4


func _ready() -> void:
	_build_ui()
	var path := "res://data/tutorial/%s.json" % Sim.sim.mission_id
	if FileAccess.file_exists(path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_steps = data.get("orientation", [])
		_objectives = data.get("objectives", [])
		_release_key = str(data.get("release", ""))
	_station.player.focus_changed.connect(_on_focus_changed)


## Starts the shift procedure (fresh chapter, setting on). Holds the clock until it ends.
func start(force: bool = false) -> void:
	if _steps.is_empty() or not (force or Settings.get_value("game/tutorial")):
		return
	active = true
	Sim.hold = true
	_index = 0
	_enter_step()


## Dev: go straight to step `i` (captures of each step).
func jump(i: int) -> void:
	if active and i >= 0 and i < _steps.size():
		_index = i
		_enter_step()


func skip() -> void:
	if not active:
		return
	_index = _steps.size()
	_finish()


static func format(text: String) -> String:
	for action in ["interact", "focus_exit", "wait_time", "sprint", "flashlight", "pause"]:
		text = text.replace("{%s}" % action, InputHints.verb(action))
	return text


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if Sim.sim == null:
		return
	_track_look()
	if Sim.fast_forward:
		_waited = true
	if active and _index < _steps.size() and _step_done(_steps[_index]):
		AudioDirector.play_sfx("blip", -10.0, 1.4)
		_index += 1
		if _index >= _steps.size():
			_finish()
		else:
			_enter_step()
	if _release_left > 0.0:
		_release_left -= delta
		if _release_left <= 0.0:
			_panel.visible = false
	_update_arrow(delta)
	_update_objective()
	_tip_left -= delta
	_tip.visible = _tip_left > 0.0


func _track_look() -> void:
	var p := _station.player
	var yaw := p.rotation.y
	var pitch := p.head.rotation.x
	_look_accum += absf(angle_difference(_last_yaw, yaw)) + absf(pitch - _last_pitch)
	_last_yaw = yaw
	_last_pitch = pitch


func _step_done(step: Dictionary) -> bool:
	var done: Dictionary = step.get("done", {})
	if not done.has("ui"):
		return Condition.evaluate(done, Sim.sim)
	var ui := str(done["ui"])
	var p := _station.player
	if ui == "looked":
		return _look_accum > deg_to_rad(120.0)
	if ui == "unfocused":
		return p.console == null
	if ui == "waited":
		return _waited
	if ui.begins_with("near:"):
		var c := _station.consoles.get(ui.trim_prefix("near:")) as Node3D
		return c != null and Vector2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z).length() < 2.0
	if ui.begins_with("focus:"):
		return p.console != null and p.console == _station.consoles.get(ui.trim_prefix("focus:"))
	return false


func _enter_step() -> void:
	var step: Dictionary = _steps[_index]
	_look_accum = 0.0
	_waited = false
	_title.text = tr("tut.title") % [_index + 1, _steps.size()]
	_body.text = format(tr(str(step["text"])))
	_panel.visible = true
	_skip.visible = true


func _finish() -> void:
	active = false
	Sim.hold = false
	_arrow.visible = false
	_skip.visible = false
	if _release_key != "":
		_title.text = tr("tut.done_title")
		_body.text = format(tr(_release_key))
		_panel.visible = true
		_release_left = 14.0
	else:
		_panel.visible = false
	finished.emit()


## The arrow bobs over the console the current step points at.
func _update_arrow(delta: float) -> void:
	var target := ""
	if active and _index < _steps.size():
		target = str((_steps[_index] as Dictionary).get("target", ""))
	var console := _station.consoles.get(target) as Node3D
	_arrow.visible = console != null and _station.player.console != console and _arrow.is_inside_tree()
	if _arrow.visible:
		var t := Time.get_ticks_msec() / 1000.0
		_arrow.global_position = console.global_position + Vector3(0, 2.05 + 0.08 * sin(t * 3.0), 0)
	_arrow.modulate.a = lerpf(_arrow.modulate.a, 1.0, 4.0 * delta)


func _update_objective() -> void:
	var show: bool = not active and _release_left <= 0.0 and bool(Settings.get_value("game/objective")) \
		and not Sim.sim.ended and not _objectives.is_empty()
	_objective.visible = show
	if not show:
		return
	for rule in _objectives:
		if Condition.evaluate((rule as Dictionary).get("when", {}), Sim.sim):
			_objective.text = "▸ " + format(tr(str(rule["text"])))
			return


func _on_focus_changed(console: Console) -> void:
	if console == null:
		return
	var id := str(console.name)
	var key := "tip.%s" % id
	if tr(key) == key or active:
		return   # no tip for this console, or the procedure is already talking about it
	var seen: Array = Settings.get_value("game/tips_seen")
	if seen.has(id):
		return
	seen = seen.duplicate()
	seen.append(id)
	if DisplayServer.get_name() != "headless":   # automated runs must not use up the player's tips
		Settings.set_value("game/tips_seen", seen)
	_tip.text = format(tr(key))
	_tip_left = TIP_SECONDS


# ---------------------------------------------------------------- ui

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.035, 0.82)
	style.border_color = Color(0.45, 1.0, 0.62, 0.35)
	style.border_width_left = 3
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(28, 28)
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.stencil())
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", UiTheme.PHOSPHOR)
	box.add_child(_title)
	_body = _wrapped(24, Color(0.9, 0.91, 0.87))
	box.add_child(_body)
	_skip = _wrapped(16, Color(0.55, 0.57, 0.53))
	_skip.text = format(tr("tut.skip_hint"))
	box.add_child(_skip)
	_objective = _wrapped(20, Color(0.86, 0.87, 0.82, 0.9))
	_objective.position = Vector2(30, 28)
	_objective.custom_minimum_size = Vector2(620, 0)
	_objective.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_objective.add_theme_constant_override("outline_size", 6)
	_objective.visible = false
	root.add_child(_objective)
	_tip = _wrapped(22, Color(0.95, 0.85, 0.6))
	_tip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tip.position = Vector2(-380, -250)
	_tip.custom_minimum_size = Vector2(760, 0)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_tip.add_theme_constant_override("outline_size", 8)
	_tip.visible = false
	root.add_child(_tip)
	_arrow = Label3D.new()
	_arrow.text = "▼"
	_arrow.font_size = 96
	_arrow.pixel_size = 0.0024
	_arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_arrow.no_depth_test = true
	_arrow.modulate = Color(0.45, 1.0, 0.62, 0.0)
	_arrow.outline_size = 12
	_arrow.outline_modulate = Color(0, 0, 0, 0.7)
	_arrow.visible = false
	_station.add_child.call_deferred(_arrow)


func _wrapped(size: int, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(524, 0)
	l.add_theme_font_override("font", UiTheme.sans())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
