class_name ScrollCue
extends Label
## "↓ more below" under a page that scrolls, while there is more of it below the fold (audit 15/10:
## at 720p the first clipboard had half its words under the fold, and the only sign was the thin
## scroll bar). It watches a ScrollContainer, or a RichTextLabel that scrolls itself.

const COLOR := Color(0.55, 0.16, 0.12)

var _target: Control


## `backing`: drawn over the page's last line (inside it), on a band of the page's own colour.
func _init(target: Control, color: Color = COLOR, font_size: int = 18, backing: Color = Color(0, 0, 0, 0)) -> void:
	_target = target
	if backing.a > 0.0:
		var band := StyleBoxFlat.new()
		band.bg_color = backing
		band.content_margin_left = 10
		band.content_margin_right = 4
		add_theme_stylebox_override("normal", band)
	text = TranslationServer.translate("ui.more_below")
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_override("font", UiTheme.mono())
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", color)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0   # the space is kept (the page does not jump when it goes)


func _process(_delta: float) -> void:
	modulate.a = 1.0 if more_below(_target) else 0.0


## Whether a page has more below what shows (a few pixels of slack at the very end).
static func more_below(target: Control) -> bool:
	if not is_instance_valid(target):
		return false
	var bar: ScrollBar = null
	if target is ScrollContainer:
		bar = (target as ScrollContainer).get_v_scroll_bar()
	elif target is RichTextLabel:
		bar = (target as RichTextLabel).get_v_scroll_bar()
	if bar == null:
		return false
	return bar.max_value - bar.page > 4.0 and bar.value < bar.max_value - bar.page - 4.0
