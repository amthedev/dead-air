class_name PauseMenu
extends CanvasLayer
## Pause (TECH_DESIGN §4/§11): continue, save, load, settings, quit to menu. Pauses the tree,
## which also stops the mission clock.

var _root: Control
var _main: VBoxContainer
var _settings: SettingsPanel
var _manual: OperatorManual
var _skip: Button
var _was_captured: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = MenuTheme.build()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var stack := VBoxContainer.new()
	center.add_child(stack)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	stack.add_child(_main)
	var title := Label.new()
	title.text = tr("pause.title")
	title.add_theme_font_size_override("font_size", 40)
	_main.add_child(title)
	_button(tr("pause.continue"), close)
	_button(tr("pause.save"), func() -> void:
		if SaveSystem.save(SaveSystem.QUICK):
			_flash(tr("ui.saved")))
	_button(tr("pause.load"), func() -> void:
		if SaveSystem.has_save(SaveSystem.QUICK):
			close()
			Engine.get_main_loop().set_meta("load_slot", SaveSystem.QUICK)
			get_tree().reload_current_scene())
	_skip = _button(tr("pause.skip_tutorial"), func() -> void:
		var station := get_parent() as Station
		if station and station.tutorial:
			station.tutorial.skip()
		close())
	_button(tr("pause.manual"), func() -> void:
		_main.visible = false
		_manual.visible = true)
	_button(tr("pause.settings"), func() -> void:
		_main.visible = false
		_settings.visible = true)
	_button(tr("pause.menu"), func() -> void:
		close()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_main.visible = true)
	stack.add_child(_settings)
	_manual = OperatorManual.new()
	_manual.visible = false
	_manual.closed.connect(func() -> void:
		_manual.visible = false
		_main.visible = true)
	stack.add_child(_manual)
	_root.visible = false


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 52)
	b.pressed.connect(action)
	_main.add_child(b)
	return b


func _flash(text: String) -> void:
	var station := get_parent() as Station
	if station:
		station.note(text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _root.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	if get_tree().paused:
		return
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_root.visible = true
	_main.visible = true
	_settings.visible = false
	_manual.visible = false
	var station := get_parent() as Station
	_skip.visible = station != null and station.tutorial != null and station.tutorial.active
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_main.get_child(1) as Button).grab_focus()


func close() -> void:
	_root.visible = false
	get_tree().paused = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
