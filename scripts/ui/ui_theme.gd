class_name UiTheme
extends RefCounted
## Fonts and themes (ART_BIBLE §8). CRT screens: VT323 in phosphor green on black.
## Subtitles and menus: IBM Plex Sans. Stencils: Barlow Condensed.

const PHOSPHOR := Color(0.45, 1.0, 0.62)
const PHOSPHOR_DIM := Color(0.2, 0.55, 0.32)
const AMBER := Color(1.0, 0.70, 0.28)
const ALERT := Color(1.0, 0.32, 0.22)
const PAPER := Color(0.86, 0.83, 0.74)

static var _mono: Font
static var _sans: Font
static var _stencil: Font
static var _screen_theme: Theme


static func mono() -> Font:
	if _mono == null:
		_mono = load("res://assets/fonts/VT323-Regular.ttf")
	return _mono


static func sans() -> Font:
	if _sans == null:
		_sans = load("res://assets/fonts/IBMPlexSans.ttf")
	return _sans


static func stencil() -> Font:
	if _stencil == null:
		_stencil = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	return _stencil


## Theme for Control trees inside CRT SubViewports (640×480).
static func screen_theme() -> Theme:
	if _screen_theme:
		return _screen_theme
	var t := Theme.new()
	t.default_font = mono()
	t.default_font_size = 30
	for type in ["Label", "Button", "RichTextLabel", "LineEdit"]:
		t.set_color("font_color", type, PHOSPHOR)
	t.set_color("default_color", "RichTextLabel", PHOSPHOR)
	t.set_color("font_hover_color", "Button", Color.BLACK)
	t.set_color("font_pressed_color", "Button", Color.BLACK)
	t.set_color("font_focus_color", "Button", PHOSPHOR)
	t.set_color("font_disabled_color", "Button", PHOSPHOR_DIM)
	t.set_stylebox("normal", "Button", _box(Color(0, 0, 0, 0), PHOSPHOR_DIM))
	t.set_stylebox("hover", "Button", _box(PHOSPHOR, PHOSPHOR))
	t.set_stylebox("pressed", "Button", _box(PHOSPHOR_DIM, PHOSPHOR))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), PHOSPHOR))
	t.set_stylebox("disabled", "Button", _box(Color(0, 0, 0, 0), Color(0.1, 0.25, 0.15)))
	# Scroll bars in phosphor too (a list longer than its screen shows that it scrolls).
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.03, 0.1, 0.05)
	track.content_margin_left = 5
	track.content_margin_right = 5
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("scroll_focus", type, track)
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grab := StyleBoxFlat.new()
			grab.bg_color = PHOSPHOR_DIM if state == "grabber" else PHOSPHOR
			grab.content_margin_left = 5
			grab.content_margin_right = 5
			t.set_stylebox(state, type, grab)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color.BLACK
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)
	_screen_theme = t
	return t


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(2)
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 2
	b.content_margin_bottom = 2
	return b


## A black full-size root for a screen viewport, themed.
static func screen_root(viewport: SubViewport) -> Control:
	var root := Panel.new()
	root.theme = screen_theme()
	root.size = Vector2(viewport.size)
	viewport.add_child(root)
	return root


static func label(text: String, size: int = 30, color: Color = PHOSPHOR) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
