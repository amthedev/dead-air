class_name MenuTheme
extends RefCounted
## Screen-space menus (pause, main menu, ending): IBM Plex Sans, muted paper-on-black.

static var _theme: Theme


static func build() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = UiTheme.sans()
	t.default_font_size = 26
	var ink := Color(0.88, 0.87, 0.82)
	for type in ["Label", "Button", "CheckButton", "OptionButton"]:
		t.set_color("font_color", type, ink)
	t.set_color("font_hover_color", "Button", Color.BLACK)
	t.set_color("font_focus_color", "Button", ink)
	t.set_color("font_pressed_color", "Button", Color.BLACK)
	t.set_stylebox("normal", "Button", _box(Color(0, 0, 0, 0.0), Color(0.45, 0.45, 0.42)))
	t.set_stylebox("hover", "Button", _box(ink, ink))
	t.set_stylebox("pressed", "Button", _box(Color(0.6, 0.6, 0.56), ink))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), UiTheme.AMBER))
	_theme = t
	return t


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(2)
	b.set_content_margin_all(10)
	return b


const INK := Color(0.86, 0.84, 0.78)
const DIM := Color(0.5, 0.5, 0.47)


## The title screen's kind of choice (also the ending card's): plain stencil words that light up
## under the pointer, an amber mark beside them and a click of static.
static func entry_button(text: String, size: int = 30) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.flat = true
	b.custom_minimum_size = Vector2(520, size + 20)
	b.add_theme_font_override("font", UiTheme.stencil())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(INK, 0.72))
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_pressed_color", UiTheme.AMBER)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 28
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	var mark := ColorRect.new()
	mark.color = UiTheme.AMBER
	mark.size = Vector2(4, size)
	mark.position = Vector2(4, 10)
	mark.visible = false
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mark)
	var lit := func(on: bool) -> void:
		mark.visible = on
		if on:
			AudioDirector.play_sfx("click", -24.0, randf_range(1.2, 1.5))
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(lit.bind(true))
	b.focus_exited.connect(lit.bind(false))
	b.pressed.connect(func() -> void: AudioDirector.play_sfx("relay", -14.0))
	return b

