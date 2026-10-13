class_name Subtitles
extends CanvasLayer
## Accessibility subtitles for radio lines (ART_BIBLE §8): queued, paced by length, sized by the
## player's setting, optional background. Also shows short system notes (saved, locked door).

const CHARS_PER_SECOND := 15.0

var _panel: PanelContainer
var _label: RichTextLabel
var _note: Label
var _queue: Array[String] = []
var _time_left: float = 0.0
var _note_left: float = 0.0


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.custom_minimum_size = Vector2(1100, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("normal_font", UiTheme.sans())
	_label.add_theme_color_override("default_color", Color(0.92, 0.93, 0.9))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 6)
	_panel.add_child(_label)
	_note = Label.new()
	_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # chapter intros run to two lines
	_note.add_theme_font_override("font", UiTheme.sans())
	_note.add_theme_font_size_override("font_size", 22)
	_note.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_note.add_theme_constant_override("outline_size", 6)
	add_child(_note)
	_panel.visible = false
	Settings.changed.connect(func(_k: String) -> void: _apply_style())
	_apply_style()


func _apply_style() -> void:
	var size := Settings.subtitle_font_size()
	_label.add_theme_font_size_override("normal_font_size", size)
	_label.add_theme_font_size_override("bold_font_size", size)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.62 if Settings.get_value("game/subtitle_background") else 0.0)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)


## Fed by the radio console, so subtitles only show what the receiver actually picked up.
func on_radio_line(key: String, heard: bool) -> void:
	if not Settings.get_value("game/subtitles"):
		return
	var text := StoryText.line(key) if heard else tr("radio.lost")
	var speaker := tr("speaker.hellem")
	var via := tr("sub.radio")
	if key.contains(".teo.") or key.contains(".hellem_radio."):
		speaker = tr("speaker.teo") if key.contains(".teo.") else tr("speaker.hellem")
		via = tr("sub.radio_teo")
	elif key.contains(".ensaio."):   # chapter 5: your own name on the speaker line
		speaker = StoryText.fill("{operator}").to_upper()
		via = tr("sub.all")
	elif key.contains(".fake."):
		speaker = tr("speaker.fake")
		via = tr("sub.radio")
	elif key.contains(".unknown."):
		speaker = tr("speaker.unknown")
		via = tr("sub.radio")
	elif Sim.sim and Sim.sim.world.is_flag("mara.in_station"):
		via = tr("sub.intercom")
	_queue.append("[b][color=#ffb347]%s[/color][/b]  [color=#8a8f86](%s)[/color]  %s" % [speaker, via, text])


var _notes: Array[Dictionary] = []


## Short system notes queue up so a burst (new signal + conflict) is read in order.
func show_note(text: String, seconds: float = 3.0) -> void:
	if _note_left > 0.0:
		_notes.append({"text": text, "seconds": seconds})
		return
	_set_note(text)
	_note_left = seconds


## The note across the top, wrapped inside the screen whatever its width.
func _set_note(text: String) -> void:
	var w := minf(1000.0, get_viewport().get_visible_rect().size.x - 80.0)
	_note.text = text
	# Offsets from its anchor (the top centre); `position` would be from the screen's corner.
	_note.offset_left = -w * 0.5
	_note.offset_right = w * 0.5
	_note.offset_top = 60.0
	_note.offset_bottom = 60.0


func _process(delta: float) -> void:
	_note_left -= delta
	if _note_left <= 0.0 and not _notes.is_empty():
		var next: Dictionary = _notes.pop_front()
		_set_note(str(next["text"]))
		_note_left = float(next["seconds"])
	_note.visible = _note_left > 0.0
	if get_tree().paused:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	if _queue.is_empty():
		_panel.visible = false
		return
	var line: String = _queue.pop_front()
	_label.text = "[center]%s[/center]" % line
	_label.custom_minimum_size.x = minf(1100.0, get_viewport().get_visible_rect().size.x - 80.0)
	_panel.visible = true
	_panel.reset_size()
	var size := _panel.size   # offsets from its anchor, the bottom centre
	_panel.offset_left = -size.x * 0.5
	_panel.offset_right = size.x * 0.5
	_panel.offset_top = -size.y - 70.0
	_panel.offset_bottom = -70.0
	_time_left = reading_time(line)


## Long enough to read: the words only (not the colour markup), at an easy subtitle pace.
static func reading_time(line: String) -> float:
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(line, "", true)
	return clampf(plain.length() / CHARS_PER_SECOND, 3.0, 12.0)
