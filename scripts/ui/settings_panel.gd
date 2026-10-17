class_name SettingsPanel
extends VBoxContainer
## Settings (TECH_DESIGN §11): video, audio, controls (remappable), language, subtitles and
## accessibility, in tabs. Every row writes straight to Settings.

signal closed

const REMAPPABLE := ["move_forward", "move_back", "move_left", "move_right", "sprint", "interact",
	"focus_exit", "flashlight", "wait_time", "robot_light", "robot_return", "robot_repeater", "walkie", "quick_save", "quick_load"]

var _waiting_action: String = ""
var _waiting_button: Button
## Every row's label, on every page: one column for all of them, as wide as the widest (finishing
## 15/10: "Mostrar objetivo atual (ajuda)" ran past 320 px and pushed its toggle out of the column;
## one column per page made the controls jump sideways from tab to tab).
var _labels: Array[Label] = []
const LABEL_MIN := 320.0
const LABEL_GAP := 16.0


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(_title(tr("settings.title")))
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(760, 560)
	tabs.use_hidden_tabs_for_min_size = true   # the panel keeps its width whichever tab is open
	add_child(tabs)
	var general := _page(tabs, tr("settings.tab.general"))
	var video := _page(tabs, tr("settings.tab.video"))
	var controls := _page(tabs, tr("settings.tab.controls"))
	video.add_child(_choice("settings.quality", "video/quality", ["low", "medium", "high"], [tr("settings.quality.low"), tr("settings.quality.medium"), tr("settings.quality.high")]))
	video.add_child(_slider("settings.fov", "video/fov", 50.0, 80.0, 1.0))
	video.add_child(_slider("settings.render_scale", "video/render_scale", 0.5, 1.0, 0.05))
	video.add_child(_toggle("settings.fullscreen", "video/fullscreen"))
	video.add_child(_toggle("settings.vsync", "video/vsync"))
	video.add_child(_choice("settings.max_fps", "video/max_fps", [0, 60, 30], [tr("settings.max_fps.none"), "60", "30"]))
	video.add_child(_toggle("settings.smooth_aa", "video/smooth_aa"))
	video.add_child(_toggle("settings.reduce_effects", "access/reduce_effects"))
	controls.add_child(_slider("settings.mouse", "controls/mouse_sensitivity", 0.0008, 0.006, 0.0002))
	controls.add_child(_slider("settings.stick", "controls/stick_sensitivity", 1.0, 5.0, 0.1))
	controls.add_child(_toggle("settings.invert_y", "controls/invert_y"))
	for action in REMAPPABLE:
		controls.add_child(_remap_row(action))
	var reset := Button.new()
	reset.text = tr("settings.reset_controls")
	reset.pressed.connect(func() -> void:
		Settings.reset_controls()
		for b in controls.find_children("*", "Button", true, false):
			if b.has_meta("action"):
				b.text = _binding_text(str(b.get_meta("action"))))
	controls.add_child(reset)
	_build_general(general)
	_align_labels()
	var back := Button.new()
	back.text = tr("ui.back")
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)


func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var margin := MarginContainer.new()   # room for the scroll bar beside the rows
	margin.add_theme_constant_override("margin_right", 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(box)
	return box


func _remap_row(action: String) -> HBoxContainer:
	var row := _row("action.%s" % action)
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 0)
	b.text = _binding_text(action)
	b.set_meta("action", action)
	b.pressed.connect(func() -> void:
		_waiting_action = action
		_waiting_button = b
		b.text = tr("settings.press_key"))
	row.add_child(b)
	return row


func _binding_text(action: String) -> String:
	var parts: Array[String] = []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			parts.append(OS.get_keycode_string(e.physical_keycode))
		elif e is InputEventMouseButton:
			parts.append(tr("settings.mouse_button") % e.button_index)
		elif e is InputEventJoypadButton:
			parts.append(str(InputHints.PAD_NAMES.get(e.button_index, "Pad %d" % e.button_index)))
	return " / ".join(parts)


## Captures the next key or mouse button for the action being remapped. It replaces the action's
## first key (a second one, like the arrows beside WASD, stays) and keeps the controller bindings.
## A key another action had is swapped: that action gets this one's old key. Esc cancels.
func _input(event: InputEvent) -> void:
	if _waiting_action == "":
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		_waiting_button.text = _binding_text(_waiting_action)
		_waiting_action = ""
		return
	var fresh: InputEvent
	if event is InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = event.physical_keycode
		fresh = k
	else:
		var m := InputEventMouseButton.new()
		m.button_index = event.button_index
		fresh = m
	var old := _primary(_waiting_action)
	for other in REMAPPABLE:
		if other != _waiting_action:
			for e in InputMap.action_get_events(other):
				if _same(e, fresh):
					Settings.remap_action(other, _replaced(other, e, old))
					for b in find_children("*", "Button", true, false):
						if b.get_meta("action", "") == other:
							(b as Button).text = _binding_text(other)
	Settings.remap_action(_waiting_action, _replaced(_waiting_action, old, fresh))
	_waiting_button.text = _binding_text(_waiting_action)
	_waiting_action = ""


## The action's first key or mouse button (the one a remap replaces), or null.
static func _primary(action: String) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null


## The action's events with `was` swapped for `now` (`now` first among the keys; dropped when null;
## no key twice), controller bindings unchanged.
static func _replaced(action: String, was: InputEvent, now: InputEvent) -> Array[InputEvent]:
	var keys: Array[InputEvent] = []
	var pads: Array[InputEvent] = []
	if now:
		keys.append(now)
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			pads.append(e)
		elif not _same(e, was) and not _same(e, now):
			keys.append(e)
	keys.append_array(pads)
	return keys


static func _same(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


func _build_general(page: VBoxContainer) -> void:
	page.add_child(_choice("settings.language", "game/language", ["pt_BR", "en"], ["Português (Brasil)", "English"]))
	page.add_child(_slider("settings.master", "audio/Master", 0.0, 1.0, 0.05))
	page.add_child(_slider("settings.radio", "audio/Radio", 0.0, 1.0, 0.05))
	page.add_child(_slider("settings.voice", "audio/Voice", 0.0, 1.0, 0.05))   # the dub, over the radio's static
	page.add_child(_slider("settings.ambience", "audio/Ambience", 0.0, 1.0, 0.05))
	page.add_child(_slider("settings.sfx", "audio/SFX", 0.0, 1.0, 0.05))
	page.add_child(_toggle("settings.subtitles", "game/subtitles"))
	page.add_child(_choice("settings.subtitle_size", "game/subtitle_size", [0, 1, 2, 3], [tr("settings.size.s"), tr("settings.size.m"), tr("settings.size.l"), tr("settings.size.xl")]))
	page.add_child(_toggle("settings.subtitle_bg", "game/subtitle_background"))
	page.add_child(_toggle("settings.objective", "game/objective"))
	page.add_child(_choice("settings.hints", "game/hints", [0, 1, 2], [tr("settings.hints.off"), tr("settings.hints.subtle"), tr("settings.hints.full")]))


## The labels' column: the widest label of all the pages (in this language) plus a gap, never
## under LABEL_MIN.
func _align_labels() -> void:
	var column := LABEL_MIN
	for l in _labels:
		var font := l.get_theme_font("font")
		var text_w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, l.get_theme_font_size("font_size")).x
		column = maxf(column, ceilf(text_w) + LABEL_GAP)
	for l in _labels:
		l.custom_minimum_size = Vector2(column, 0)


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	return l


func _row(label_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = tr(label_key)
	l.custom_minimum_size = Vector2(LABEL_MIN, 0)
	_labels.append(l)
	row.add_child(l)
	return row


func _slider(label_key: String, key: String, lo: float, hi: float, step: float) -> HBoxContainer:
	var row := _row(label_key)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.get_value(key))
	s.custom_minimum_size = Vector2(300, 28)
	s.value_changed.connect(func(v: float) -> void: Settings.set_value(key, v))
	row.add_child(s)
	return row


func _toggle(label_key: String, key: String) -> HBoxContainer:
	var row := _row(label_key)
	var c := CheckButton.new()
	c.button_pressed = bool(Settings.get_value(key))
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	row.add_child(c)
	return row


func _choice(label_key: String, key: String, values: Array, labels: Array) -> HBoxContainer:
	var row := _row(label_key)
	var o := OptionButton.new()
	for i in labels.size():
		o.add_item(str(labels[i]), i)
	var current: Variant = Settings.get_value(key)
	if current is String and current == "":
		current = TranslationServer.get_locale()
	o.selected = maxi(0, values.find(current))
	o.item_selected.connect(func(i: int) -> void: Settings.set_value(key, values[i]))
	row.add_child(o)
	return row
