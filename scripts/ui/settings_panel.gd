class_name SettingsPanel
extends VBoxContainer
## Minimal settings for the prototype (TECH_DESIGN §11): volumes, mouse, language, subtitles,
## reduced effects, fullscreen, FOV. Every row writes straight to Settings.

signal closed


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(_title(tr("settings.title")))
	add_child(_slider("settings.master", "audio/Master", 0.0, 1.0, 0.05))
	add_child(_slider("settings.radio", "audio/Radio", 0.0, 1.0, 0.05))
	add_child(_slider("settings.ambience", "audio/Ambience", 0.0, 1.0, 0.05))
	add_child(_slider("settings.mouse", "controls/mouse_sensitivity", 0.0008, 0.006, 0.0002))
	add_child(_slider("settings.fov", "video/fov", 50.0, 80.0, 1.0))
	add_child(_toggle("settings.invert_y", "controls/invert_y"))
	add_child(_choice("settings.language", "game/language", ["pt_BR", "en"], ["Português (Brasil)", "English"]))
	add_child(_toggle("settings.subtitles", "game/subtitles"))
	add_child(_choice("settings.subtitle_size", "game/subtitle_size", [0, 1, 2, 3], [tr("settings.size.s"), tr("settings.size.m"), tr("settings.size.l"), tr("settings.size.xl")]))
	add_child(_toggle("settings.subtitle_bg", "game/subtitle_background"))
	add_child(_toggle("settings.reduce_effects", "access/reduce_effects"))
	add_child(_toggle("settings.fullscreen", "video/fullscreen"))
	var back := Button.new()
	back.text = tr("ui.back")
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	return l


func _row(label_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = tr(label_key)
	l.custom_minimum_size = Vector2(320, 0)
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
