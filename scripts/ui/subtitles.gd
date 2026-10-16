class_name Subtitles
extends CanvasLayer
## Accessibility subtitles for radio lines (ART_BIBLE §8): queued, paced by length, sized by the
## player's setting, optional background. Also shows short system notes (saved, locked door).

const CHARS_PER_SECOND := 15.0
const LINE_MAX := 18.0
const WORDS_PER_SECOND := 3.5   # a note's reading pace

## A line comes up now (subtitles on or off): the radio plays its recorded voice, if the dub has one,
## so the voice and the subtitle start together and the next line waits for both.
signal line_started(key: String, heard: bool)
## Controls that hold a piece of the top of the screen (the objective line in the corner). A note
## across the top that would share their band drops below them (playtest 13/10, 1280×720: "NOVO
## SINAL" was written across the objective and neither could be read).
const TOP_GROUP := "hud_top"
## The station's subtitles, for whoever needs to know whether a line is being said (Sim's nudges).
const GROUP := "subtitles"
const NOTE_TOP := 60.0
const NOTE_GAP := 12.0
## The note's band (with "subtitle background" on): readable over a lit screen or paper, and over
## a pendant lamp glowing right behind it (playtest 15/10: at 0.45 the bulb showed through), as
## dark as the subtitles' own box.
const NOTE_PAD := Vector2(12.0, 3.0)
const BAND_ALPHA := 0.62
const NOTE_BAND_ALPHA := 0.7
## The subtitles' foot above the bottom of the screen, and the lowest it goes to keep clear of a
## console's screens (Console.hud_keep_clear: four lines touched the radio's buttons).
const SUB_BOTTOM := 70.0
const SUB_BOTTOM_MIN := 46.0   # above the "[Q] leave" hint
const KEEP_GAP := 8.0
## Room a note needs beside a part of the frame it keeps off; with less it goes below it.
const NOTE_SIDE_MIN := 220.0

var _panel: PanelContainer
var _label: RichTextLabel
var _note: Label
## The radio's word on a line it did not hear (RadioConsole.lost_reason), set by the station.
var lost_reason: Callable
var _queue: Array[Dictionary] = []   # {text, key, heard}
var _time_left: float = 0.0
var _note_left: float = 0.0
var _note_top: float = 0.0   # where the note on screen stands: it may drop, never climb, until the next
var _note_y: float = -1.0    # where it is drawn: drops at once (never across the objective), climbs gliding
var _held_x: String = ""     # the columns the TOP_GROUP controls stood in (a control moved: the hold ends)
## How fast a note climbs back up when what held it down has moved away (px/s).
const NOTE_CLIMB := 900.0
## At a console in focus the screens are the picture: a note goes to the top-right corner, in the
## column of the compact objective (ObjectiveHint.FOCUS_*), smaller, under it (finishing 15/10:
## "NOVO SINAL" across the top covered the Board's title for its 3 s).
const NOTE_FONT := 22
const NOTE_FOCUS_FONT := 18
var _note_focus: bool = false
var _note_fade: Tween


func _ready() -> void:
	add_to_group(GROUP)
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1   # after the objective line has its text and height for this frame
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
	_note.add_theme_font_size_override("font_size", NOTE_FONT)
	_note.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_note.add_theme_constant_override("outline_size", 6)
	add_child(_note)
	_panel.visible = false
	Settings.changed.connect(func(_k: String) -> void: _apply_style())
	_apply_style()
	# A page can open after this frame's _process (the document reader comes from a tween's end):
	# looked at again just before drawing, so nothing of this layer is drawn on the page's first frame.
	RenderingServer.frame_pre_draw.connect(_follow_pause)


func _exit_tree() -> void:
	Sim.presenting = false
	if RenderingServer.frame_pre_draw.is_connected(_follow_pause):
		RenderingServer.frame_pre_draw.disconnect(_follow_pause)


## Under a page (a document, the pause menu, the ending card: all pause the night) the HUD steps aside.
func _follow_pause() -> void:
	visible = not get_tree().paused


func _apply_style() -> void:
	var size := Settings.subtitle_font_size()
	_label.add_theme_font_size_override("normal_font_size", size)
	_label.add_theme_font_size_override("bold_font_size", size)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, BAND_ALPHA if Settings.get_value("game/subtitle_background") else 0.0)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	var band := StyleBoxFlat.new()
	band.bg_color = Color(0, 0, 0, NOTE_BAND_ALPHA if Settings.get_value("game/subtitle_background") else 0.0)
	band.content_margin_left = NOTE_PAD.x
	band.content_margin_right = NOTE_PAD.x
	band.content_margin_top = NOTE_PAD.y
	band.content_margin_bottom = NOTE_PAD.y
	_note.add_theme_stylebox_override("normal", band)


## Whether Hellem is beside the player (HellemTalk.near): her lines are then plain speech.
var mara_near: Callable

## Fed by the radio console, so subtitles only show what the receiver actually picked up.
func on_radio_line(key: String, heard: bool) -> void:
	var text := StoryText.line(key)
	if not heard:   # tuned away from Hellem, the subtitle says where she is (PLAYTEST 02, item 8)
		var why := str(lost_reason.call()) if lost_reason.is_valid() else ""
		text = why if why != "" else tr("radio.lost")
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
		via = "" if mara_near.is_valid() and mara_near.call() else tr("sub.intercom")   # (beside you she just speaks)
	var tag := "  [color=#8a8f86](%s)[/color]" % via if via != "" else ""
	_queue.append({"text": "[b][color=#ffb347]%s[/color][/b]%s  %s" % [speaker, tag, text],
		"key": key, "heard": heard})


var _notes: Array[Dictionary] = []


## A line is on screen (its reading time or its recording not over) or waiting its turn.
func busy() -> bool:
	return _time_left > 0.0 or not _queue.is_empty()


## Short system notes queue up so a burst (new signal + conflict) is read in order. `first`: a
## reveal (the player's name on the lab's slide) goes up at once; the note it covers waits its turn
## again with the time it had left.
func show_note(text: String, seconds: float = 3.0, first: bool = false) -> void:
	seconds = maxf(seconds, note_time(text))   # never shorter than it takes to read (audit 15/10)
	if first and _note_left > 0.0 and _note.text != text:
		_notes.push_front({"text": _note.text, "seconds": maxf(_note_left, 1.5)})
		_note_left = 0.0
	# The same note again (a lever pulled five times) renews its time instead of queueing copies.
	if _note_left > 0.0 and _note.text == text:
		_note_left = maxf(_note_left, seconds)
		return
	for queued in _notes:
		if str(queued["text"]) == text:
			return
	if _note_left > 0.0:
		_notes.append({"text": text, "seconds": seconds})
		return
	_set_note(text)
	_note_left = seconds


## Takes a note away, on screen or still waiting in the queue: what it says is no longer true (the
## clocks stopped running fast).
func drop_note(text: String) -> void:
	_notes = _notes.filter(func(n: Dictionary) -> bool: return str(n["text"]) != text)
	if _note.text == text and _note_left > 0.0:
		_note_left = 0.0
		_note.visible = false


## The note across the top, wrapped inside the screen whatever its width.
func _set_note(text: String) -> void:
	_note.text = text
	_note_top = 0.0
	_note_y = -1.0
	# A new note shows at once, where it belongs now (only a note moving corners fades).
	if _note_fade:
		_note_fade.kill()
	_note.modulate.a = 1.0
	_follow_focus(false)
	_place_note()


## Font and alignment for where notes go now (top centre, or the top-right corner at a console),
## followed every frame, even with no note up. `fade`: a note on screen moving corners fades in at
## its new place, like the objective (no jump across the screen).
func _follow_focus(fade: bool) -> void:
	var focus := _console_in_focus()
	if focus == _note_focus:
		return
	_note_focus = focus
	_note.add_theme_font_size_override("font_size", NOTE_FOCUS_FONT if focus else NOTE_FONT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if focus else HORIZONTAL_ALIGNMENT_CENTER
	_note_top = 0.0
	_note_y = -1.0
	if not fade:
		return
	_note.modulate.a = 0.0
	if _note_fade:
		_note_fade.kill()
	_note_fade = _note.create_tween()
	_note_fade.tween_property(_note, "modulate:a", 1.0, ObjectiveHint.FADE_S).set_delay(
		0.0 if focus else ObjectiveHint.FADE_DELAY_S)


## The note's width for `room`: its lines balanced (a note just over the column does not leave a
## word alone on its second line, under a band as wide as the column: finishing 15/10).
var _fit_key: String = ""
var _fit_w: float = 0.0
func _fit_width(room: float) -> float:
	var font := _note.get_theme_font("font")
	var size := _note.get_theme_font_size("font_size")
	var key := "%s|%d|%d" % [_note.text, roundi(room), size]
	if key == _fit_key:
		return _fit_w
	var extra := 2.0 * (_note.get_theme_constant("outline_size") + NOTE_PAD.x) + 4.0
	var text_w := font.get_multiline_string_size(_note.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var inner := maxf(40.0, room - extra)
	var lines := maxi(1, ceili(text_w / inner))
	var line_h := font.get_height(size)
	var w := minf(inner, ceilf(text_w / float(lines)))
	# Words break where they may: widen until the text fits in that many lines (never past the room).
	while w < inner and font.get_multiline_string_size(_note.text, HORIZONTAL_ALIGNMENT_LEFT, w, size).y > line_h * lines + 1.0:
		w = minf(inner, w + 6.0)
	_fit_key = key
	_fit_w = w + extra
	return _fit_w


## Centred at the top, as wide as its text (up to 1000 px or the screen), and below anything in
## TOP_GROUP that it would otherwise cross. Run every frame: the objective changes and the window may.
func _place_note() -> void:
	var screen := get_viewport().get_visible_rect().size
	var focus := _note_focus
	var room := maxf(200.0, minf(1000.0, screen.x - 80.0))
	if focus:
		room = minf(ObjectiveHint.WIDTH, screen.x * ObjectiveHint.FOCUS_SHARE)
	var w := _fit_width(room)
	var left := (screen.x - w) * 0.5
	var top := NOTE_TOP
	if focus:
		left = screen.x - w - ObjectiveHint.FOCUS_MARGIN.x
		top = ObjectiveHint.FOCUS_MARGIN.y
	var held_x := ""
	for node in get_tree().get_nodes_in_group(TOP_GROUP):
		var held := node as Control
		if held == null or not held.is_visible_in_tree():
			continue
		var r := held.get_global_rect()
		held_x += "%d:%d," % [roundi(r.position.x), roundi(r.end.x)]
		if r.position.x < left + w and r.end.x > left:   # the same columns: keep to the band below
			top = maxf(top, r.end.y + NOTE_GAP)
	# A part of the console's frame the note keeps off (the zoomed camera's stamp): beside it, in the
	# room to its right, or under it when that room is too narrow.
	if focus:
		var h := _note_height(w)
		for keep in _keep_clear():
			if not keep.grow(NOTE_GAP).intersects(Rect2(left, top, w, h)):
				continue
			var room_right := screen.x - ObjectiveHint.FOCUS_MARGIN.x - (keep.end.x + NOTE_GAP)
			if room_right >= NOTE_SIDE_MIN:
				w = _fit_width(minf(room, room_right))
				left = screen.x - w - ObjectiveHint.FOCUS_MARGIN.x
			else:
				top = maxf(top, keep.end.y + NOTE_GAP)
	if held_x != _held_x:
		if held_x != "" and _held_x != "":   # the objective moved to another corner (a console in focus): the hold ends
			_note_top = 0.0
		_held_x = held_x
	top = maxf(top, _note_top)   # a shorter objective does not pull a note up while it is read
	_note_top = top
	# Down at once (it never crosses the objective), back up gliding (no jump while it is read).
	_note_y = top if _note_y < 0.0 or top > _note_y else move_toward(_note_y, top, NOTE_CLIMB * get_process_delta_time())
	top = _note_y
	# Offsets from its anchor (the top centre); `position` would be from the screen's corner.
	_note.offset_left = left - screen.x * 0.5
	_note.offset_right = left + w - screen.x * 0.5
	_note.offset_top = top
	_note.offset_bottom = top
	# As tall as its lines at this width: a control never shrinks by itself, and the box kept the
	# height it was given when the text was first laid out at the previous note's width (finishing
	# 15/10: the K3 and K8 notes stood in a box two lines tall, the second one empty).
	_note.update_minimum_size()
	_note.size = Vector2(w, 0.0)


## The note's height at width `w` (its band included).
func _note_height(w: float) -> float:
	var font := _note.get_theme_font("font")
	var size := _note.get_theme_font_size("font_size")
	var inner := w - 2.0 * (_note.get_theme_constant("outline_size") + NOTE_PAD.x)
	return font.get_multiline_string_size(_note.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, inner), size).y + 2.0 * NOTE_PAD.y


## What the console in focus asks the HUD to keep off (none while walking).
func _keep_clear() -> Array[Rect2]:
	var player := get_tree().get_first_node_in_group("player")
	var console: Variant = player.get("console") if player else null
	if console is Console:
		return (console as Console).hud_keep_clear()
	return []


## The subtitles' box at the bottom centre, its foot lowered (never under SUB_BOTTOM_MIN) when a
## console's screens reach down to it. Run every frame: the camera glides, the window may change.
func _place_subtitle() -> void:
	var screen := get_viewport().get_visible_rect().size
	var size := _panel.size
	var bottom := SUB_BOTTOM
	var keeps := _keep_clear()
	for keep in keeps:
		if keep.position.x > (screen.x + size.x) * 0.5 or keep.end.x < (screen.x - size.x) * 0.5:
			continue   # beside the box
		var top := screen.y - bottom - size.y
		if top >= keep.end.y + KEEP_GAP or screen.y - bottom <= keep.position.y - KEEP_GAP:
			continue   # clear of it already
		var lowered := screen.y - size.y - (keep.end.y + KEEP_GAP)
		if keep.end.y > screen.y * 0.8 and keep.position.y - KEEP_GAP - size.y >= 0.0:
			# Down at the foot of the screen (the wall's check result): the box goes up above it.
			bottom = maxf(bottom, screen.y - (keep.position.y - KEEP_GAP))
		else:   # screens above it: the box goes down, as far as just over the "[Q] leave" hint
			bottom = minf(bottom, maxf(SUB_BOTTOM_MIN, lowered))
	# Offsets from its anchor, the bottom centre.
	_panel.offset_left = -size.x * 0.5
	_panel.offset_right = size.x * 0.5
	_panel.offset_top = -size.y - bottom
	_panel.offset_bottom = -bottom


## The operator is at a console (focus mode), as ObjectiveHint sees it.
func _console_in_focus() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.get("console") != null


func _process(delta: float) -> void:
	_follow_pause()
	if get_tree().paused:   # its clocks stop too: a note or a line resumes once the page is gone
		return
	_note_left -= delta
	if _note_left <= 0.0 and not _notes.is_empty():
		var next: Dictionary = _notes.pop_front()
		_set_note(str(next["text"]))
		_note_left = float(next["seconds"])
	_follow_focus(_note.visible and _note_left > 0.0)
	_note.visible = _note_left > 0.0
	if _note.visible:
		_place_note()
	_time_left -= delta
	if _panel.visible:
		_place_subtitle()
	# While a line is said or read (and while more are waiting) the clock does not hurry by itself.
	Sim.presenting = busy()
	if _time_left > 0.0:
		return
	if _queue.is_empty():
		_panel.visible = false
		return
	var entry: Dictionary = _queue.pop_front()
	var line := str(entry["text"])
	var heard := bool(entry["heard"])
	line_started.emit(str(entry["key"]), heard)
	_time_left = reading_time(line)
	if heard:
		_time_left = maxf(_time_left, VoiceLines.length(str(entry["key"])) + VoiceLines.TAIL)
	_panel.visible = Settings.get_value("game/subtitles")   # off: the lines keep their pace, unseen
	if not _panel.visible:
		return
	_label.text = "[center]%s[/center]" % line
	_label.custom_minimum_size.x = minf(1100.0, get_viewport().get_visible_rect().size.x - 80.0)
	_panel.reset_size()
	_place_subtitle()


## Long enough to read: the words only (not the colour markup), at an easy subtitle pace. Up to
## LINE_MAX: the long confessions and plans (~260 characters) were cut at 12 s, 5 s short.
static func reading_time(line: String) -> float:
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(line, "", true)
	return clampf(plain.length() / CHARS_PER_SECOND, 3.0, LINE_MAX)


## A note's least time on screen: a second to notice it, then WORDS_PER_SECOND (audit 15/10: the
## chapter intros had 7 s for 23-32 words, "trip: switch something off and reset it in the POWER
## room" 3 s, and most locks' lines 4 s for 11-27 words).
static func note_time(text: String) -> float:
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true)
	return 1.0 + plain.split(" ", false).size() / WORDS_PER_SECOND
