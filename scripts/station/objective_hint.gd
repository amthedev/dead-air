class_name ObjectiveHint
extends CanvasLayer
## Optional help (Settings → "Show current objective", off by default): one quiet line in the
## corner with what the mission is waiting for. The game is meant to explain itself through the
## station (the radio's call lamp, the frequency card, the shift notes, Mara herself) and the
## station manual; this line is only for players who ask for it.
## Rules come from data/hints/<mission>.json, first matching condition wins.
## It holds the top-left corner of the screen (Subtitles.TOP_GROUP): the notes across the top keep
## clear of it, and it steps aside while the night is paused under a page (a document, the pause
## menu, the ending card: playtest 13/10, it was drawn over the paper).
## At a console it shrinks to its headline (how many of its steps are done, the next one) in the top-right
## corner, smaller: the console's own screens fill the frame there, and the full line in the
## top-left covered the Board's title and the radio's frequency card (PLAYTEST_02 item 18).

## Its width (the text wraps inside it), kept for the corner whatever the screen.
const WIDTH := 620.0
## At a console: at most this share of the screen's width, from the top-right corner.
const FOCUS_SHARE := 0.4
const FOCUS_FONT := 17
const FONT := 20
const MARGIN := Vector2(30, 28)
const FOCUS_MARGIN := Vector2(26, 12)

## The boxes in front of a rule's steps: still to do, done. Glyphs of the objective's own font (IBM
## Plex Sans has no ☐/☑: they came from the system's fallback, ~1 px of tick at 1280×720; its ✓ reads
## as a "V" at 20 px); the en space makes the empty box exactly as wide as the ticked one.
const STEP_TODO := "[\u2002]"
const STEP_DONE := "[x]"
## A rule whose steps were all just ticked stays this long before the next one: its last box is
## ticked by the very thing that ends it (inspection 14/10: it was never seen ticked).
const HOLD_DONE_MS := 3000

var _rules: Array = []
var _line: Label
var _rule_index: int = -1
var _held_index: int = -1
var _held_until_ms: int = 0
var _compact: bool = false   # laid out for a console in focus
var _fade: Tween
const FADE_S := 0.25
const FADE_DELAY_S := 0.3   # leaving a console: after the camera has mostly glided back
var _forced: bool = false   # dev: --objective=on shows it whatever the player's setting (captures)


func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS   # to hide while the tree is paused
	var path := "res://data/hints/%s.json" % Sim.sim.mission_id
	if FileAccess.file_exists(path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_rules = data.get("objectives", [])
	_forced = OS.get_cmdline_user_args().has("--objective=on")
	_line = Label.new()
	_line.position = MARGIN
	_line.custom_minimum_size = Vector2(WIDTH, 0)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_override("font", UiTheme.sans())
	_line.add_theme_font_size_override("font_size", FONT)
	_line.add_theme_color_override("font_color", Color(0.86, 0.87, 0.82, 0.85))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_line.add_theme_constant_override("outline_size", 6)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.visible = false
	_line.add_to_group(Subtitles.TOP_GROUP)
	add_child(_line)
	# A page can open after this frame's _process (the document reader comes from a tween's end):
	# looked at again just before drawing, so the line is never drawn over the page's first frame.
	RenderingServer.frame_pre_draw.connect(_update)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_update):
		RenderingServer.frame_pre_draw.disconnect(_update)


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	var show: bool = (_forced or bool(Settings.get_value("game/objective"))) and Sim.sim != null and not Sim.sim.ended \
		and not _rules.is_empty() and not get_tree().paused
	_line.visible = show
	if show:
		var compact := _console_in_focus()
		if compact != _compact:
			_compact = compact
			_line.add_theme_font_size_override("font_size", FOCUS_FONT if compact else FONT)
			_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if compact else HORIZONTAL_ALIGNMENT_LEFT
			_line.text = ""   # laid out again below
			# It fades in at its new corner (no snap from one corner to the other; leaving a console,
			# the camera is still gliding back over the screens for a moment).
			_line.modulate.a = 0.0
			if _fade:
				_fade.kill()
			_fade = _line.create_tween()
			_fade.tween_property(_line, "modulate:a", 1.0, FADE_S).set_delay(FADE_DELAY_S if not compact else 0.0)
		var text := current()
		if text != _line.text:
			_line.text = text
			_line.reset_size()   # as tall as its lines now: a shorter objective frees the band below it
		if compact:
			var screen := _line.get_viewport_rect().size
			var width := minf(WIDTH, screen.x * FOCUS_SHARE)
			if _line.custom_minimum_size.x != width:
				_line.custom_minimum_size = Vector2(width, 0)
				_line.reset_size()
			_line.position = Vector2(screen.x - width - FOCUS_MARGIN.x, FOCUS_MARGIN.y)
		elif _line.position != MARGIN or _line.custom_minimum_size.x != WIDTH:
			_line.position = MARGIN
			_line.custom_minimum_size = Vector2(WIDTH, 0)
			_line.reset_size()


## The operator is at a console (focus mode): the screens are the picture.
func _console_in_focus() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.get("console") != null


## The line for the mission's present state ("" when no rule matches). A rule may list its steps
## ("steps": [{"text", "done"}]), one per line under it, each ticked once its "done" condition holds
## (playtest 13/10: one sentence with three errands in it never said which were already done). When
## a rule ends with all its steps ticked, it stays HOLD_DONE_MS, all ticked, before the next one.
func current() -> String:
	var index := -1
	for i in _rules.size():
		if Condition.evaluate((_rules[i] as Dictionary).get("when", {}), Sim.sim):
			index = i
			break
	if index != _rule_index:
		if _rule_index >= 0 and _all_done(_rules[_rule_index]):
			_held_index = _rule_index
			_held_until_ms = Time.get_ticks_msec() + HOLD_DONE_MS
		_rule_index = index
	if _held_index >= 0 and _held_index != index and Time.get_ticks_msec() < _held_until_ms:
		return _text_of(_rules[_held_index])
	_held_index = -1
	return _text_of(_rules[index]) if index >= 0 else ""


## The rule's line, with its steps under it; at a console only its headline and how many steps
## are done, then the next one ("Siga a linha K (1/3) — As estantes do Arquivo").
func _text_of(rule: Dictionary) -> String:
	var head := InputHints.format(line(str(rule["text"])))
	var steps: Array = rule.get("steps", [])
	if _compact:
		if steps.is_empty():
			return "▸ " + head
		var done := 0
		var next := ""
		for step in steps:
			if _done(step):
				done += 1
			elif next == "":
				next = InputHints.format(line(str(step["text"])))
		var line := "▸ %s (%d/%d)" % [head.trim_suffix(":"), done, steps.size()]
		return line + (" — " + next if next != "" else "")
	var text := "▸ " + head
	if Nudges.hint_level() < 2:   # (the step-by-step checklist only with full hints: it walked the player through)
		return text
	for step in steps:
		text += "\n      %s  %s" % [STEP_DONE if _done(step) else STEP_TODO, InputHints.format(line(str(step["text"])))]
	return text


## An objective's words: with full hints, and on night one (it teaches the game: how to answer the
## radio falls inside the first minutes), the plain instruction ("<key>.full") where there is one; with
## subtle hints, the line that only points (R3b review: "full" had lost what the playtests had added).
static func line(key: String) -> String:
	var full := key + ".full"
	var plain := Nudges.hint_level() >= 2 or (Nudges.hint_level() >= 1 and Sim.sim != null and Sim.sim.mission_id == "m01")
	if plain and TranslationServer.translate(full) != full:
		return TranslationServer.translate(full)
	return TranslationServer.translate(key)


func _done(step: Dictionary) -> bool:
	return step.has("done") and Condition.evaluate(step["done"], Sim.sim)


func _all_done(rule: Dictionary) -> bool:
	var steps: Array = rule.get("steps", [])
	if steps.is_empty():
		return false
	for step in steps:
		if not _done(step):
			return false
	return true
