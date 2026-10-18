class_name CreditsScreen
extends Control
## Credits and licences, from the main menu. What ships inside the game carries its notice, as its
## licence asks: Godot's MIT text and its third-party components (from the engine itself), the
## plugins' MIT texts and the fonts' copyright lines with the SIL Open Font License
## (data/credits.json, built by tools/build_credits.py). Esc closes.

signal closed

const DATA := "res://data/credits.json"
const INK := StationManual.INK
const SOFT := Color(0.4, 0.37, 0.31)

var _body: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.PAPER
	style.border_color = Color(0.55, 0.5, 0.4)
	style.set_border_width_all(2)
	style.set_content_margin_all(48)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 24
	paper.add_theme_stylebox_override("panel", style)
	paper.custom_minimum_size = Vector2(1000, 760)
	center.add_child(paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	paper.add_child(box)
	var title := Label.new()
	title.text = tr("credits.title")
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", INK)
	box.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.4, 0.33)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	_body = RichTextLabel.new()
	_body.scroll_active = true
	_body.selection_enabled = true
	_body.focus_mode = Control.FOCUS_ALL   # arrows and the stick scroll it
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.custom_minimum_size = Vector2(880, 560)
	_body.add_theme_font_override("normal_font", UiTheme.sans())
	_body.add_theme_font_size_override("normal_font_size", 20)
	_body.add_theme_color_override("default_color", INK)
	_body.add_theme_constant_override("line_separation", 4)
	box.add_child(_body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var close := Button.new()
	close.text = tr("book.close")
	close.flat = true
	close.add_theme_font_override("font", UiTheme.sans())
	close.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close.add_theme_color_override(state, INK if state != "font_hover_color" else Color(0.55, 0.25, 0.12))
	close.pressed.connect(func() -> void: closed.emit())
	row.add_child(close)
	fill()
	_body.grab_focus()


## The whole text, plain (add_text: licence texts are never read as markup).
func fill() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_body.clear()
	_line("DEAD AIR: LAST TRANSMISSION", 30, UiTheme.stencil())
	_line(tr("credits.game"))
	_heading(tr("credits.assets"))   # "Autoria" / "Made by"
	_line(tr("credits.author.name"), 24, UiTheme.stencil())
	_line(tr("credits.author.roles"))
	for a in data.get("assets", []):
		_line(tr(str(a)) if str(a).begins_with("credits.") else str(a))
	_heading(tr("credits.voices"))   # "Dublagem" / "Voice cast"
	_line(tr("credits.voice.operator"))
	_line(tr("credits.voice.hellem"))
	_line(tr("credits.voice.teo"))
	_line(tr("credits.voice.unknown"))
	_heading(tr("credits.fonts"))
	for f: Dictionary in data.get("fonts", []):
		_line("%s — SIL Open Font License 1.1" % f["name"])
		_line(str(f["copyright"]), 17, null, SOFT)
	_heading(tr("credits.software"))
	_line("Godot Engine %s — MIT" % Engine.get_version_info()["string"])
	_line(Engine.get_copyright_info()[0]["parts"][0]["copyright"][0] if not Engine.get_copyright_info().is_empty() else "", 17, null, SOFT)
	for w: Dictionary in data.get("works", []):
		_line("%s (%s) — MIT" % [w["name"], w["use"]])
	for o in data.get("other", []):
		_line(str(o), 17, null, SOFT)
	_heading(tr("credits.licenses"))
	_license("Godot Engine", Engine.get_license_text())
	for w: Dictionary in data.get("works", []):
		_license(str(w["name"]), str(w["license"]))
	_license("SIL Open Font License 1.1", str(data.get("ofl", "")))
	_heading(tr("credits.engine_parts"))
	for part: Dictionary in Engine.get_copyright_info().slice(1):
		_line(str(part["name"]), 18, UiTheme.mono())
		for p: Dictionary in part["parts"]:
			for c in p["copyright"]:
				_line("© " + str(c), 16, null, SOFT)
			_line(str(p["license"]), 16, null, SOFT)
	var texts := Engine.get_license_info()
	for name in texts:
		_license(str(name), str(texts[name]))


func _heading(text: String) -> void:
	_body.add_text("\n")
	_line(text.to_upper(), 24, UiTheme.stencil())


func _license(name: String, text: String) -> void:
	_line("\n" + name, 18, UiTheme.mono())
	_line(text, 15, UiTheme.mono(), SOFT)


func _line(text: String, size: int = 20, font: Font = null, color: Color = INK) -> void:
	if font:
		_body.push_font(font, size)
	else:
		_body.push_font_size(size)
	_body.push_color(color)
	_body.add_text(text + "\n")
	_body.pop()
	_body.pop()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("focus_exit")):
		closed.emit()
		get_viewport().set_input_as_handled()
