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
