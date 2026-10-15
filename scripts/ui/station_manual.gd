class_name StationManual
extends Control
## The station manual, as a book (Allan: "a manual, some book on the start screen the player can
## read, without giving everything away"). It explains the equipment, never the story: controls,
## receiver, cameras, signal board, power, robot, archive, intercom and feeders. Opened from the
## main menu and the pause menu; ← → turn the pages, Esc closes. Text keys book.<page>.title/.body;
## {action} tokens show the player's own bindings.

signal closed

const PAGES := ["controls", "receiver", "cameras", "board", "power", "robot", "archive", "intercom", "timeline"]
const INK := Color(0.13, 0.12, 0.1)
const PAPER_H := 760.0
const BODY_H := 520.0
const CHROME_H := 290.0   # the paper's margins, heading, title, rule and button row around the body

var page: int = 0
var _title: Label
var _body: RichTextLabel
var _paper: PanelContainer
var _number: Label
var _prev: Button
var _next: Button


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
	style.border_width_left = 14   # the spine
	style.set_content_margin_all(48)
	style.content_margin_left = 64
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 24
	paper.add_theme_stylebox_override("panel", style)
	paper.custom_minimum_size = Vector2(1000, 760)
	_paper = paper
	center.add_child(paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	paper.add_child(box)
	var head := Label.new()
	head.text = tr("book.cover")
	head.add_theme_font_override("font", UiTheme.stencil())
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.4, 0.37, 0.31))
	box.add_child(head)
	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.stencil())
	_title.add_theme_font_size_override("font_size", 44)
	_title.add_theme_color_override("font_color", INK)
	box.add_child(_title)
	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.4, 0.33)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.scroll_active = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.custom_minimum_size = Vector2(880, 520)
	_body.add_theme_font_override("normal_font", UiTheme.sans())
	_body.add_theme_font_size_override("normal_font_size", 22)
	_body.add_theme_color_override("default_color", INK)
	_body.add_theme_constant_override("line_separation", 6)
	box.add_child(_body)
	var cue := ScrollCue.new(_body, ScrollCue.COLOR, 18, UiTheme.PAPER)   # over its last line, bottom right
	cue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	cue.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_body.add_child(cue)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	_prev = _button("◄  " + tr("book.prev"), func() -> void: turn(-1))
	row.add_child(_prev)
	_number = Label.new()
	_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.add_theme_font_override("font", UiTheme.mono())
	_number.add_theme_font_size_override("font_size", 20)
	_number.add_theme_color_override("font_color", Color(0.4, 0.37, 0.31))
	row.add_child(_number)
	_next = _button(tr("book.next") + "  ►", func() -> void: turn(1))
	row.add_child(_next)
	row.add_child(_button(tr("book.close"), func() -> void: closed.emit()))
	show_page(0)
	visibility_changed.connect(_fit)
	_fit()


## The page inside the screen: at 720p the 760 px paper put its page number and buttons off it
## (inspection 15/10); the body is shorter and scrolls instead.
func _fit() -> void:
	var room := get_viewport_rect().size.y - 24.0
	_paper.custom_minimum_size.y = minf(PAPER_H, room)
	_body.custom_minimum_size.y = minf(BODY_H, room - CHROME_H)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_override("font", UiTheme.sans())
	b.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK if state != "font_hover_color" else Color(0.55, 0.25, 0.12))
	b.pressed.connect(func() -> void:
		AudioDirector.play_sfx("chair", -16.0, 1.8)   # a page turning
		action.call())
	return b


func turn(step: int) -> void:
	show_page(clampi(page + step, 0, PAGES.size() - 1))


func show_page(i: int) -> void:
	page = i
	var id: String = PAGES[i]
	_title.text = tr("book.%s.title" % id)
	_body.text = InputHints.format(tr("book.%s.body" % id)).replace("\n", "\n\n")
	_number.text = tr("book.page") % [i + 1, PAGES.size()]
	_prev.disabled = i == 0
	_next.disabled = i == PAGES.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		turn(1)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		turn(-1)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("focus_exit"):
		closed.emit()
	else:
		return
	get_viewport().set_input_as_handled()
