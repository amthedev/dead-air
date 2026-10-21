class_name MainMenu
extends Control
## Title screen (Allan: "psychological horror, and no chapter select: the story goes on by
## itself"). Over the radio room at four in the morning (MenuBackdrop): the title, which tears for
## an instant whenever someone stands in the doorway; a line of text; and few words to choose from.
##   • Continue: resumes the night in progress, or starts the next one (SaveSystem.resume()).
##   • New shift: the first night (asks first when a week is under way).
##   • Station manual, Settings, Credits (and the licences of what ships inside), Quit.
## The operator's name sits at the foot of the screen; it can be changed there.

const INK := MenuTheme.INK
const DIM := MenuTheme.DIM
const ENTRY_SIZE := 30

var _main: VBoxContainer
var _foot: HBoxContainer
var _settings: SettingsPanel
var _backdrop: MenuBackdrop
var _title: Label
var _ghosts: Array[Label] = []   # colour-split copies of the title, shown while it tears
var _tear: float = 0.0
var _next_tear: float = 7.0
var _t: float = 0.0
var _fade: ColorRect
var _entries: Array[Button] = []
var _leaving: bool = false
## A short window (1280x720, 1366x768): the menu is drawn tighter so its last entry clears the foot
## of the screen (with Continue and Credits it reached "On shift" at 720 px).
var _compact: bool = false
## The menu reloads itself to show a change (the settings' language, a new name): it comes back as it
## was, with no fade from black (audit 15/10: 3 s of black after closing the settings), the entry
## that was used in focus.
static var _quiet_reload: String = ""   # the text of the entry to focus ("" = a normal start)


func _reload_quietly(entry_text: String) -> void:
	_quiet_reload = entry_text
	get_tree().reload_current_scene()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = MenuTheme.build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Sim.stop()
	_backdrop = MenuBackdrop.new()
	add_child(_backdrop)
	_backdrop.presence_changed.connect(func(shown: bool) -> void:
		if shown:
			_tear = 0.35)
	_overlay()
	_build_menu()
	# The settings take the menu's place on the left, centred in the height.
	var side := MarginContainer.new()
	side.set_anchors_preset(Control.PRESET_FULL_RECT)
	side.add_theme_constant_override("margin_left", 140)
	side.add_theme_constant_override("margin_top", 30)
	side.add_theme_constant_override("margin_bottom", 30)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_reload_quietly(tr("menu.settings").to_upper()))
	side.add_child(_settings)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var quiet := _quiet_reload
	_quiet_reload = ""
	if quiet != "":
		_fade.color.a = 0.0
	else:
		create_tween().tween_property(_fade, "color:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	AudioDirector.set_loop("drone", -80.0)   # no room drone on the title screen: it carried into the night and read as the menu's music (Allan, 14/10)
	AudioDirector.set_loop("static", -33.0, 1.0, "Radio")
	AudioDirector.set_loop("vent", -30.0)
	if not _entries.is_empty():
		_entries[0].grab_focus()
		for e in _entries:
			if quiet != "" and e.text == quiet:
				e.grab_focus()
	_check_update()   # a newer build published on the server shows a notice (it does not block the menu)
	if OS.get_cmdline_user_args().has("--settings"):   # dev: open straight on the settings
		_open_settings()
		var tabs := _settings.find_children("*", "TabContainer", true, false)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--tab=") and not tabs.is_empty():
				(tabs[0] as TabContainer).current_tab = int(arg.trim_prefix("--tab="))
	if OS.get_cmdline_user_args().has("--backdrop"):   # dev: the room alone (trailer opening)
		_main.visible = false
		_foot.visible = false
	if OS.get_cmdline_user_args().has("--confirm"):   # dev: the new-shift question
		_new_shift(true)
	if OS.get_cmdline_user_args().has("--name"):      # dev: the operator's name
		_ask_name(func() -> void: pass, true)
	if OS.get_cmdline_user_args().has("--update"):   # dev: the update window, with a made-up notice
		_open_update({"version": "9.9", "notes": "As vozes do Teo foram regravadas e o quadro da rede ganhou uma linha nova.", "url": "https://allanmt-dev.itch.io/dead-air"},
			{"version": "9.9", "url": "https://exemplo/DeadAir-9.9.pck", "size": 1590849472, "sha256": ""})


## Darkness on the left behind the words, a vignette, a faint drift of scanlines.
func _overlay() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var s := Shader.new()
	s.code = """shader_type canvas_item;
void fragment() {
	vec2 c = UV - vec2(0.62, 0.5);
	float vig = smoothstep(0.35, 0.95, length(c * vec2(1.25, 1.0)));
	float left = 1.0 - smoothstep(0.08, 0.55, UV.x);
	float band = smoothstep(0.0, 0.08, abs(fract(UV.y * 0.6 - TIME * 0.02) - 0.5) - 0.42);
	COLOR = vec4(vec3(band * 0.012), clamp(vig * 0.8 + left * 0.82, 0.0, 0.94));
}"""
	mat.shader = s
	bg.material = mat
	add_child(bg)


func _build_menu() -> void:
	_compact = get_viewport().get_visible_rect().size.y < 860.0
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 150)
	margin.add_theme_constant_override("margin_bottom", 56 if _compact else 70)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	margin.add_child(column)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 6)
	column.add_child(_main)
	# The title, with two colour-split copies under it that show only while it tears.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(700, 116 if _compact else 150)
	_main.add_child(holder)
	for tint in [Color(0.9, 0.15, 0.1, 0.0), Color(0.2, 0.75, 0.9, 0.0)]:
		var ghost := _title_label(tint)
		holder.add_child(ghost)
		_ghosts.append(ghost)
	_title = _title_label(INK)
	holder.add_child(_title)
	# The subtitle under the title, in the same stencil but small: DEAD AIR / LAST TRANSMISSION.
	var subtitle := Label.new()
	subtitle.text = "LAST TRANSMISSION"
	subtitle.add_theme_font_override("font", UiTheme.stencil())
	subtitle.add_theme_font_size_override("font_size", 30 if _compact else 38)
	subtitle.add_theme_color_override("font_color", Color(INK, 0.85))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_main.add_child(subtitle)
	var tagline := Label.new()
	tagline.text = tr("menu.tagline")
	tagline.add_theme_font_size_override("font_size", 24)
	tagline.add_theme_color_override("font_color", DIM)
	_main.add_child(tagline)
	var readout := Label.new()
	readout.text = tr("menu.readout")
	readout.add_theme_font_override("font", UiTheme.mono())
	readout.add_theme_font_size_override("font_size", 22)
	readout.add_theme_color_override("font_color", Color(UiTheme.PHOSPHOR_DIM, 0.8))
	_main.add_child(readout)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14 if _compact else 46)
	_main.add_child(gap)
	# What to do.
	var resume := SaveSystem.resume()
	if not resume.is_empty():
		if not Demo.on() or str(resume.get("mission", Demo.NIGHT)) == Demo.NIGHT and (not resume.has("slot") or SaveSystem.mission_of(str(resume["slot"])) == Demo.NIGHT):
			_entry(tr("menu.continue"), _night_line(resume), _continue.bind(resume))
	_entry(tr("menu.new_shift"), tr("demo.first_night") if Demo.on() else "", _new_shift.bind(not resume.is_empty() or SaveSystem.next_chapter() == "end"))
	if Demo.on():   # (the free first night: the rest of the week is in the full game)
		_entry(tr("demo.buy"), tr("demo.buy_line"), func() -> void: OS.shell_open(Demo.STORE_URL))
	_entry(tr("menu.manual"), "", func() -> void:
		var book := StationManual.new()
		add_child(book)
		book.closed.connect(func() -> void:
			book.queue_free()
			_entries[0].grab_focus()))
	_entry(tr("menu.settings"), "", _open_settings)
	_entry(tr("menu.credits"), "", func() -> void:
		var credits := CreditsScreen.new()
		add_child(credits)
		credits.closed.connect(func() -> void:
			credits.queue_free()
			_entries[0].grab_focus()))
	_entry(tr("menu.quit"), "", func() -> void: get_tree().quit())
	# The foot of the screen: who is on shift.
	var foot := HBoxContainer.new()
	_foot = foot
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(150, -40 if _compact else -64)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.add_theme_constant_override("separation", 14)
	add_child(foot)
	var who := str(Settings.get_value("player/name")).strip_edges()
	if who != "":
		var shift := Label.new()
		shift.text = StoryText.fill(tr("menu.on_shift"))
		shift.add_theme_font_size_override("font_size", 19)
		shift.add_theme_color_override("font_color", DIM)
		foot.add_child(shift)
		var change := _link(tr("menu.change_name"), func() -> void:
			_ask_name(func() -> void: _reload_quietly("-"), true))
		foot.add_child(change)


func _title_label(color: Color) -> Label:
	var l := Label.new()
	l.text = "DEAD AIR"
	l.add_theme_font_override("font", UiTheme.stencil())
	l.add_theme_font_size_override("font_size", 110 if _compact else 138)
	l.add_theme_color_override("font_color", color)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## "Night 3 — The Impossible City", for the Continue entry.
## A newer build the admin published (VoiceSync.latest_update) shows a clickable notice in the menu,
## opening the update window. It runs in the background: no update, server down or offline, nothing
## appears. (Only a logged-in buyer reaches this menu, so the licence session is there.)
func _check_update() -> void:
	if License.session == "":
		return
	var feed: Dictionary = await VoiceSync.latest_update()
	var version := str(feed.get("version", ""))
	var here := str(ProjectSettings.get_setting("application/config/version", ""))
	if version == "" or version == here or not is_instance_valid(_foot):
		return
	var notice := _link(tr("menu.update") % version, func() -> void: _open_update(feed))
	notice.add_theme_color_override("font_color", UiTheme.AMBER)
	_foot.add_child(notice)


## The update window: the notes, the version that is ready and the button that installs it (the
## launcher comes back, downloads the new pack and opens the game again).
func _open_update(feed: Dictionary, content: Dictionary = {}) -> void:
	var dialog := UpdateDialog.new(feed, content)
	add_child(dialog)
	dialog.closed.connect(func() -> void: dialog.queue_free())


func _night_line(resume: Dictionary) -> String:
	var mission := str(resume.get("mission", ""))
	var from_save := resume.has("slot")
	if from_save:
		var data := SaveSystem.read(str(resume["slot"]))
		mission = str((data.get("sim", {}) as Dictionary).get("mission", ""))
	var n := SaveSystem.CHAPTERS.find(mission) + 1
	if n <= 0:
		return ""
	var day := int((JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s/mission.json" % mission)) as Dictionary).get("day", n + 2))
	var line := tr("menu.night") % [day, tr("%s.title" % mission)]   # (the day, as the chapter card and the clocks say it: "Noite 3" next to "Dia 5" did not add up)
	# "where you left it" on a line of its own: on one line it ran over the console in the room
	# behind the menu (playtest 15/10, 1280×720).
	return line + "\n" + tr("menu.resume_where") if from_save else line


## A menu entry: plain words that light up under the pointer, with a mark and a click of static.
func _entry(text: String, detail: String, action: Callable) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_main.add_child(box)
	var b := MenuTheme.entry_button(text, ENTRY_SIZE - 4 if _compact else ENTRY_SIZE)
	b.pressed.connect(func() -> void:
		if not _leaving:
			action.call())
	box.add_child(b)
	_entries.append(b)
	if detail != "":
		var d := Label.new()
		d.text = detail
		d.add_theme_font_size_override("font_size", 19)
		d.add_theme_color_override("font_color", DIM)
		d.add_theme_constant_override("margin_left", 28)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 28)
		pad.add_child(d)
		box.add_child(pad)


func _link(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", Color(UiTheme.AMBER, 0.65))
	b.add_theme_color_override("font_hover_color", UiTheme.AMBER)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(action)
	return b


## Continuing asks the objective question too, if it was never asked (playtest 03: whoever came in
## through "Continue" never saw it, and the line stayed off).
func _continue(resume: Dictionary) -> void:
	if resume.has("slot"):
		_ask_hints(func() -> void:
			_leave(func() -> void:
				Engine.get_main_loop().set_meta("load_slot", str(resume["slot"]))
				Sim.new_game(SaveSystem.mission_of(str(resume["slot"])))   # the saved night, not night 1
				get_tree().change_scene_to_file("res://scenes/station/station.tscn")))
	else:
		var mission := str(resume["mission"])
		_ask_name(func() -> void:
			_ask_hints(func() -> void:
				_leave(func() -> void:
					Sim.new_game(mission)
					get_tree().change_scene_to_file("res://scenes/station/station.tscn"))))


## The first night. A week under way is erased only after asking.
func _new_shift(ask: bool) -> void:
	var begin := func() -> void:
		_ask_name(func() -> void:
			_ask_hints(func() -> void:
				SaveSystem.start_over()
				_leave(func() -> void:
					Sim.new_game(SaveSystem.CHAPTERS[0])
					get_tree().change_scene_to_file("res://scenes/station/station.tscn"))))
	if not ask:
		begin.call()
		return
	_dialog(tr("menu.confirm_title"), tr("menu.confirm_body"), tr("menu.confirm_ok"), begin)


func _open_settings() -> void:
	_main.visible = false
	_foot.visible = false
	_settings.visible = true


## Out to black under a burst of static, then go.
func _leave(then: Callable) -> void:
	_leaving = true
	AudioDirector.set_loop("static", -12.0, 1.0, "Radio")
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		AudioDirector.stop_all_loops()
		# Said on the black before the station is built: building it and readying its look holds
		# the screen (the first time on a machine, a minute), and a black screen read as a crash.
		var wait := Label.new()
		wait.text = tr("menu.loading")
		wait.add_theme_font_override("font", UiTheme.mono())
		wait.add_theme_font_size_override("font_size", 18)
		wait.add_theme_color_override("font_color", Color(MenuTheme.DIM, 0.8))
		wait.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		wait.grow_horizontal = Control.GROW_DIRECTION_BOTH
		wait.position.y -= 80.0
		_fade.add_child(wait)
		await RenderingServer.frame_post_draw   # (it has to be on the screen before the hold)
		await RenderingServer.frame_post_draw
		then.call())


func _process(delta: float) -> void:
	_t += delta
	# The title tears for a moment now and then, and whenever someone is in the doorway.
	if _tear <= 0.0 and _t >= _next_tear:
		_tear = 0.12
		_next_tear = _t + randf_range(6.0, 13.0)
	if _tear > 0.0:
		_tear -= delta
		var k := randf_range(-1.0, 1.0)
		_title.position.x = k * 6.0
		_ghosts[0].position = Vector2(-5.0 + k * 9.0, 1.0)
		_ghosts[1].position = Vector2(5.0 - k * 7.0, -1.0)
		for g in _ghosts:
			g.add_theme_color_override("font_color", Color(g.get_theme_color("font_color"), 0.55))
		_title.modulate.a = 0.75 if randf() < 0.5 else 1.0
	else:
		_title.position.x = 0.0
		_title.modulate.a = 0.94 + 0.06 * sin(_t * 1.7)
		for g in _ghosts:
			g.add_theme_color_override("font_color", Color(g.get_theme_color("font_color"), 0.0))


## A question over the screen with one answer and a way back. The way back has the focus (Enter
## must not start a new game over a saved one) unless `focus_ok` says the answer is the safe one.
func _dialog(title_text: String, body_text: String, ok_text: String, on_ok: Callable, back_text: String = "", on_back: Callable = Callable(), focus_ok: bool = false) -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 46)
	box.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(620, 0)
	body.add_theme_color_override("font_color", DIM)
	box.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var ok := Button.new()
	ok.text = ok_text
	ok.custom_minimum_size = Vector2(260, 54)
	ok.pressed.connect(func() -> void:
		layer.queue_free()
		on_ok.call())
	row.add_child(ok)
	var back := Button.new()
	back.text = back_text if back_text != "" else tr("menu.back")
	back.custom_minimum_size = Vector2(200, 54)
	back.pressed.connect(func() -> void:
		layer.queue_free()
		if on_back.is_valid():
			on_back.call()
		else:
			_entries[0].grab_focus())
	row.add_child(back)
	(ok if focus_ok else back).grab_focus.call_deferred()


## The objective line used to be asked about before the first night; it is on by default now, its
## notes the operator's own questions, never the answer (Allan, 15/10), so nothing is asked.
func _ask_hints(then: Callable) -> void:
	then.call()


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
	dim.color = Color(0, 0, 0, 0.88)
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
	hint.add_theme_color_override("font_color", DIM)
	box.add_child(hint)
	var field := LineEdit.new()
	field.max_length = StoryText.MAX_NAME
	field.text = str(Settings.get_value("player/name"))
	field.placeholder_text = tr("player.default_name")
	field.custom_minimum_size = Vector2(520, 60)
	field.add_theme_font_override("font", UiTheme.mono())
	field.add_theme_font_size_override("font_size", 32)
	box.add_child(field)
	SteamService.keyboard_for(field)   # the Deck's floating keyboard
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
