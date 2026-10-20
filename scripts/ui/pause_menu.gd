class_name PauseMenu
extends CanvasLayer
## Pause (TECH_DESIGN §4/§11): continue, save, load, settings, quit to menu. Pauses the tree,
## which also stops the mission clock.

var _root: Control
var _main: VBoxContainer
var _settings: SettingsPanel
var _book: StationManual
var _was_captured: bool = false
var _objective: Label      # where the night stands: the time, the Eco, what the night is waiting for
var _status: Label
var _restart: Button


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
	# The objective beside the buttons, not above them (audit 15/10: a long one, like "decide" in
	# nights 2 and 3, pushed "Sair para o menu" off a 720p screen).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	center.add_child(row)
	_objective = Label.new()
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(560, 0)
	_objective.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_objective.add_theme_font_override("font", UiTheme.mono())
	_objective.add_theme_font_size_override("font_size", 26)
	_objective.add_theme_color_override("font_color", UiTheme.PHOSPHOR)
	row.add_child(_objective)
	var stack := VBoxContainer.new()
	row.add_child(stack)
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
			_status.text = tr("ui.saved"))   # here: the station's notes wait under the page until it closes
	_button(tr("pause.load"), func() -> void:
		var slot := SaveSystem.latest_loadable()   # the quick save or the autosave, whichever is newer
		if slot == "":
			_status.text = tr("pause.no_save")
			return
		close()
		Engine.get_main_loop().set_meta("load_slot", slot)
		get_tree().reload_current_scene())
	var restart := _button(tr("pause.restart"), Callable())
	restart.pressed.connect(func() -> void:   # asks once: the night is lost if pressed by mistake
		if restart.text != tr("pause.restart_confirm"):
			restart.text = tr("pause.restart_confirm")
			return
		close()
		SaveSystem.replay(Sim.sim.mission_id)
		get_tree().reload_current_scene())
	_restart = restart
	_button(tr("pause.manual"), open_manual)
	_button(tr("pause.manual_video"), func() -> void:   # (the manual seen working: Cutscene)
		close()
		var station := get_tree().get_first_node_in_group("station") as Station
		if station:
			station.play_opening.call_deferred("manual"))
	_button(tr("pause.settings"), func() -> void:
		_main.visible = false
		_objective.visible = false   # the settings take the whole width
		_settings.visible = true)
	_button(tr("pause.menu"), func() -> void:
		close()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.85, 0.5, 0.4))
	_main.add_child(_status)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_objective.visible = true
		_main.visible = true)
	stack.add_child(_settings)
	_book = StationManual.new()
	_book.visible = false
	_book.closed.connect(func() -> void:
		_book.visible = false
		_main.visible = true
		(_main.get_child(1) as Button).grab_focus())
	_root.add_child(_book)
	_root.visible = false
	SteamService.overlay_opened.connect(auto_pause)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 52)
	if action.is_valid():
		b.pressed.connect(action)
	_main.add_child(b)
	return b


## Leaving the game pauses it (Alt+Tab, minimising, the Steam overlay, the Deck's Steam button): the
## night runs in real time, and Hellem would walk on and the Eco come while nobody is watching.
## Not in dev runs (arguments after "--", the movie writer): captures go on in the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		auto_pause()


func auto_pause() -> void:
	if is_inside_tree() and not _root.visible and not dev_run():
		open()   # does nothing when something else already paused the night (a document, the ending)


static func dev_run() -> bool:
	# (the Movie Maker's own flag: --write-movie never reaches get_cmdline_args; dev/human_play sets
	# the meta, run without arguments like a player's game but beside other windows)
	return not OS.get_cmdline_user_args().is_empty() or OS.has_feature("movie") or Engine.has_meta("human_play")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _root.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


## The station manual over the pause menu.
func open_manual() -> void:
	_main.visible = false
	_book.visible = true


func open() -> void:
	if get_tree().paused:
		return
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_root.visible = true
	_main.visible = true
	_objective.visible = true
	_settings.visible = false
	_book.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_status.text = ""
	_restart.text = tr("pause.restart")
	_objective.text = objective_text()
	(_main.get_child(1) as Button).grab_focus()


## The night at a glance, always here (the corner hint is optional): the time, the Eco, and what
## the night is waiting for.
func objective_text() -> String:
	if Sim.sim == null:
		return ""
	var sim := Sim.sim
	var to_eco := int(ceil(sim.seconds_to_eco() / 60.0))
	var head := "%s · %s" % [MissionClock.format(sim.clock.time_s), (tr("radio.eco_in") % to_eco) if to_eco > 0 else tr("radio.eco_now")]
	var station := get_parent() as Station
	if station and station.epilogue:   # the night is over: only what the ending asks of you
		var asked := station.epilogue.objective
		return MissionClock.format(sim.clock.time_s) + ("\n▸ " + StoryText.fill(tr(asked)) if asked != "" else "")
	var goal := station.hint.current() if station and station.hint else ""
	return head + ("\n" + goal if goal != "" else "")


func close() -> void:
	_root.visible = false
	get_tree().paused = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
