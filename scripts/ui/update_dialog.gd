class_name UpdateDialog
extends Control
## The window the update notice in the menu opens: what changed, how big the download is, and the
## button that installs the new version.
##
## The update happens inside the game: it downloads the new pack and restarts itself (Allan, 20/10:
## update without closing the game and opening the launcher again). The player sees a progress bar,
## the screen blinks once, and the game is back updated — the launcher never shows. Only when the
## program file itself changed and cannot be replaced while it runs (Windows locks the running .exe)
## does it fall back to the old way: hand the session to the launcher, which replaces it with the
## game closed. (Before 19/10 the button only opened the itch.io page; then it went through the
## launcher every time; now it updates in place.)

signal closed

const INK := MenuTheme.INK
const DIM := MenuTheme.DIM

var _update: Dictionary = {}       ## what the admin published (version, notes, url)
var _content: Dictionary = {}      ## where the pack is (version, url, size)
var _notes: Label
var _version: Label
var _size: Label
var _status: Label
var _do: Button
var _bar: ProgressBar
var _busy := false


func _init(update: Dictionary = {}, content: Dictionary = {}) -> void:
	_update = update
	_content = content


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.045, 0.05)
	style.border_color = Color(UiTheme.AMBER, 0.5)
	style.set_border_width_all(2)
	style.set_content_margin_all(36)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 24
	paper.add_theme_stylebox_override("panel", style)
	paper.custom_minimum_size = Vector2(760, 0)
	center.add_child(paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	paper.add_child(box)
	var title := Label.new()
	title.text = tr("update.title")
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", UiTheme.AMBER)
	box.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.4, 0.33)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	_version = Label.new()
	_version.add_theme_font_override("font", UiTheme.mono())
	_version.add_theme_font_size_override("font_size", 22)
	_version.add_theme_color_override("font_color", INK)
	box.add_child(_version)
	_size = Label.new()
	_size.add_theme_font_override("font", UiTheme.mono())
	_size.add_theme_font_size_override("font_size", 18)
	_size.add_theme_color_override("font_color", DIM)
	box.add_child(_size)
	var head := Label.new()
	head.text = tr("update.notes")
	head.add_theme_font_override("font", UiTheme.mono())
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", DIM)
	box.add_child(head)
	_notes = Label.new()
	_notes.add_theme_font_override("font", UiTheme.sans())
	_notes.add_theme_font_size_override("font_size", 20)
	_notes.add_theme_color_override("font_color", INK)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.custom_minimum_size = Vector2(680, 0)
	box.add_child(_notes)
	_status = Label.new()
	_status.add_theme_font_override("font", UiTheme.mono())
	_status.add_theme_font_size_override("font_size", 18)
	_status.add_theme_color_override("font_color", UiTheme.ALERT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(680, 0)
	box.add_child(_status)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(680, 10)
	_bar.show_percentage = false
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.visible = false
	box.add_child(_bar)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var later := _button(tr("update.later"), DIM)
	later.pressed.connect(func() -> void: closed.emit())
	row.add_child(later)
	_do = _button(tr("update.do"), UiTheme.AMBER)
	_do.pressed.connect(_start)
	row.add_child(_do)
	_fill()
	_do.grab_focus()

func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", UiTheme.stencil())
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color.BLACK)
	b.add_theme_color_override("font_pressed_color", Color.BLACK)
	b.add_theme_color_override("font_focus_color", color)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = color
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	var hover := StyleBoxFlat.new()
	hover.bg_color = color
	hover.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", normal)
	return b


## What the player sees: the version they have, the one that is ready, and the notes.
func _fill() -> void:
	var here := str(ProjectSettings.get_setting("application/config/version", ""))
	var want := str(_update.get("version", ""))
	_version.text = tr("update.have") % here
	if want != "":
		_version.text += "   ·   " + tr("update.new") % want
	var notes := str(_update.get("notes", "")).strip_edges()
	_notes.text = notes if notes != "" else tr("update.no_notes")
	_size.text = ""
	_do.disabled = false
	_do.text = tr("update.do")
	if _content.is_empty():
		_check()
	else:
		_apply_content()


## Asks the server where the pack is (the launcher will download it from there).
func _check() -> void:
	var pack := ContentPack.new()
	add_child(pack)
	var feed: Dictionary = await pack.feed()
	pack.queue_free()
	_content = feed
	_apply_content()


## What the server says about the pack: how big it is and whether it is another version.
func _apply_content() -> void:
	if _content.has("error"):
		_status.text = str(_content["error"])
		_do.disabled = true
		return
	var size := int(_content.get("size", 0))
	if size > 0:
		_size.text = tr("update.size") % ("%.1f GB" % (size / 1073741824.0) if size > 1073741824 else "%.0f MB" % (size / 1048576.0))
	var have := str(ProjectSettings.get_setting("application/config/version", ""))
	if str(_content.get("version", "")) == "":
		_status.text = tr("update.no_pack")
		_do.disabled = true
		return
	if not ContentPack.needs_update(have, _content):
		_status.text = tr("update.same")
		_do.disabled = true


## The update: the game downloads the new pack and restarts itself, in place — the launcher never
## shows. It only falls back to the launcher when the running program itself cannot be replaced
## (Windows locks the .exe in use), or when this copy is a full build with no pack to swap.
func _start() -> void:
	if _busy:
		return
	_busy = true
	_do.disabled = true
	_status.add_theme_color_override("font_color", UiTheme.AMBER)
	_status.text = tr("update.working")
	# The full game in one file (editor or a full build) has no separate pack to update here.
	if OS.has_feature("editor") or (ContentPack.present() and ContentPack.launcher_path() == ""):
		_to_launcher_or_page()
		return
	var pack := ContentPack.new()
	add_child(pack)
	pack.status.connect(func(t: String) -> void: _status.text = t)
	pack.progress.connect(func(done: int, total: int) -> void:
		_bar.visible = true
		_bar.value = float(done) / float(total) if total > 0 else 0.0)
	var feed: Dictionary = _content if not _content.is_empty() else await pack.feed()
	var err := await pack.update_in_place(feed)
	# "" or "quit" mean the new game is up and this one is on its way out. Nothing else to do.
	if err == "" or err == "quit":
		return
	if err == ContentPack.RELAUNCH_NEEDS_LAUNCHER:
		pack.queue_free()
		_to_launcher_or_page()
		return
	# A real failure (no space, no connection, corrupt download): say so and let the player retry.
	pack.queue_free()
	_bar.visible = false
	_status.add_theme_color_override("font_color", UiTheme.ALERT)
	_status.text = err
	_busy = false
	_do.disabled = false


## The old way, for the two cases update-in-place cannot handle: hand the session to the launcher
## (it replaces the program with the game closed), or, for a full build, open the download page.
func _to_launcher_or_page() -> void:
	var exe := ContentPack.launcher_path()
	if exe == "":
		var url := str(_update.get("url", ""))
		if url == "":
			_busy = false
			_do.disabled = false
			_bar.visible = false
			_status.text = tr("update.no_page")
			return
		OS.shell_open(url)
		closed.emit()
		return
	License.write_handoff("launcher")
	if not ContentPack.start_launcher(exe):
		_busy = false
		_do.disabled = false
		_bar.visible = false
		_status.text = tr("update.error_launcher")
		return
	print("update: the launcher is coming back (%s)" % exe)
	_status.text = tr("update.working")
	await get_tree().create_timer(1.2).timeout
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _busy:
		return
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("focus_exit")):
		closed.emit()
		get_viewport().set_input_as_handled()
