class_name OperatorManual
extends VBoxContainer
## The Operator's Manual, from the pause menu: one page per topic (controls, signals, the radio
## and Mara, power, cameras/robot/tapes, chapter 2). Text keys manual.<page>.title/.body; action
## tokens like {interact} show the player's own bindings.

signal closed

const PAGES := ["controls", "signals", "radio", "power", "tools", "chapter2"]

var _text: RichTextLabel
var _page_buttons: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var title := Label.new()
	title.text = tr("manual.title")
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 38)
	add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	row.add_child(list)
	for page in PAGES:
		var id: String = page
		var b := Button.new()
		b.text = tr("manual.%s.title" % id)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(330, 48)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void: show_page(id))
		list.add_child(b)
		_page_buttons.append(b)
	var back := Button.new()
	back.text = tr("manual.close")
	back.custom_minimum_size = Vector2(330, 48)
	back.pressed.connect(func() -> void: closed.emit())
	list.add_child(back)
	var paper := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.055, 0.92)
	style.set_content_margin_all(26)
	paper.add_theme_stylebox_override("panel", style)
	paper.custom_minimum_size = Vector2(760, 520)
	row.add_child(paper)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = false
	_text.scroll_active = true
	_text.custom_minimum_size = Vector2(708, 468)
	_text.add_theme_font_size_override("normal_font_size", 24)
	_text.add_theme_font_size_override("bold_font_size", 30)
	paper.add_child(_text)
	show_page(PAGES[0])
	visibility_changed.connect(func() -> void:
		if visible and not _page_buttons.is_empty():
			_page_buttons[0].grab_focus())


func show_page(id: String) -> void:
	for k in PAGES.size():
		_page_buttons[k].set_pressed_no_signal(PAGES[k] == id)
	var body := Tutorial.format(tr("manual.%s.body" % id)).replace("\n", "\n\n")
	_text.text = "[b]%s[/b]\n\n%s" % [tr("manual.%s.title" % id), body]
