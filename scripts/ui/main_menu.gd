class_name MainMenu
extends Control
## Title screen: new game, continue (latest save), settings, quit. A slow static field behind it.

var _main: VBoxContainer
var _settings: SettingsPanel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = MenuTheme.build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Sim.stop()
	add_child(MenuBackdrop.new())
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var s := Shader.new()
	s.code = """shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = hash(floor(UV * vec2(480.0, 270.0)) + floor(TIME * 18.0));
	float scan = 0.85 + 0.15 * sin(UV.y * 900.0);
	float band = smoothstep(0.0, 0.1, abs(fract(UV.y * 0.7 - TIME * 0.05) - 0.5) - 0.38);
	float shade = smoothstep(0.2, 0.6, UV.x);   // darker on the left, behind the menu
	COLOR = vec4(vec3(n * 0.05 * scan + band * 0.015), 0.85 - 0.75 * shade);
}"""
	mat.shader = s
	bg.material = mat
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 140)
	add_child(margin)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(stack)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 14)
	stack.add_child(_main)
	var title := Label.new()
	title.text = "DEAD AIR"
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 120)
	title.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76))
	_main.add_child(title)
	var sub := Label.new()
	sub.text = tr("menu.subtitle")
	sub.add_theme_color_override("font_color", Color(0.55, 0.56, 0.52))
	_main.add_child(sub)
	_main.add_child(Control.new())
	var latest := SaveSystem.latest_slot()
	if latest != "":
		_button(tr("menu.continue"), func() -> void:
			Engine.get_main_loop().set_meta("load_slot", latest)
			Sim.new_game()
			get_tree().change_scene_to_file("res://scenes/station/station.tscn"))
	for spec in [["m01", "menu.chapter1"], ["m02", "menu.chapter2"], ["m03", "menu.chapter3"], ["m04", "menu.chapter4"], ["m05", "menu.chapter5"]]:
		var mission: String = spec[0]
		_button(tr(spec[1]), func() -> void:
			_ask_name(func() -> void:
				Sim.new_game(mission)
				get_tree().change_scene_to_file("res://scenes/station/station.tscn")))
	if SaveSystem.campaign_results("m01").is_empty():
		var hint := Label.new()
		hint.text = tr("menu.chapter2_note")
		hint.add_theme_font_size_override("font_size", 18)
		hint.add_theme_color_override("font_color", Color(0.45, 0.46, 0.43))
		_main.add_child(hint)
	if str(Settings.get_value("player/name")).strip_edges() != "":
		_button(StoryText.fill(tr("menu.operator")) + "  ·  " + tr("menu.change_name"), func() -> void:
			_ask_name(func() -> void: get_tree().reload_current_scene(), true))
	_button(tr("menu.manual"), func() -> void:
		var book := StationManual.new()
		add_child(book)
		book.closed.connect(func() -> void:
			book.queue_free()
			(_main.get_child(3) as Button).grab_focus()))
	_button(tr("menu.settings"), func() -> void:
		_main.visible = false
		_settings.visible = true)
	_button(tr("menu.quit"), func() -> void: get_tree().quit())
	var note := Label.new()
	note.text = tr("menu.prototype_note")
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color(0.45, 0.46, 0.43))
	_main.add_child(note)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_main.visible = true
		get_tree().reload_current_scene())
	stack.add_child(_settings)
	AudioDirector.set_loop("drone", -18.0)
	AudioDirector.set_loop("static", -30.0, 1.0, "Radio")
	(_main.get_child(3) as Button).grab_focus()
	if OS.get_cmdline_user_args().has("--settings"):   # dev: open straight on the settings
		_main.visible = false
		_settings.visible = true
		var tabs := _settings.find_children("*", "TabContainer", true, false)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--tab=") and not tabs.is_empty():
				(tabs[0] as TabContainer).current_tab = int(arg.trim_prefix("--tab="))


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 56)
	b.pressed.connect(func() -> void:
		AudioDirector.set_loop("static", -80.0)
		action.call())
	_main.add_child(b)


## The player names the operator once (the station logs it, and the story uses it); asked again
## only when they choose to change it.
func _ask_name(then: Callable, force: bool = false) -> void:
	if not force and str(Settings.get_value("player/name")).strip_edges() != "":
		then.call()
		return
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	var title := Label.new()
	title.text = tr("menu.name_title")
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 46)
	box.add_child(title)
	var hint := Label.new()
	hint.text = tr("menu.name_hint")
	hint.add_theme_color_override("font_color", Color(0.55, 0.56, 0.52))
	box.add_child(hint)
	var field := LineEdit.new()
	field.max_length = StoryText.MAX_NAME
	field.text = str(Settings.get_value("player/name"))
	field.placeholder_text = tr("player.default_name")
	field.custom_minimum_size = Vector2(520, 60)
	field.add_theme_font_override("font", UiTheme.mono())
	field.add_theme_font_size_override("font_size", 32)
	box.add_child(field)
	var ok := Button.new()
	ok.text = tr("menu.name_ok")
	ok.custom_minimum_size = Vector2(520, 56)
	box.add_child(ok)
	var accept := func(_t: String = "") -> void:
		var name := field.text.strip_edges()
		if name == "":
			name = tr("player.default_name")
		Settings.set_value("player/name", name)
		layer.queue_free()
		then.call()
	ok.pressed.connect(accept)
	field.text_submitted.connect(accept)
	field.grab_focus.call_deferred()
