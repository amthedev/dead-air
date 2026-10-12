extends Control
## Dev: trailer end card (captured to PNG with dev/capture.tscn).

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	var title := Label.new()
	title.text = "DEAD AIR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 170)
	title.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "RK-7 · DIA 3 · 04:12"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", UiTheme.mono())
	sub.add_theme_font_size_override("font_size", 44)
	sub.add_theme_color_override("font_color", UiTheme.PHOSPHOR_DIM)
	box.add_child(sub)
	box.position = Vector2(-box.size.x * 0.5, -box.size.y * 0.5)
	await get_tree().process_frame
	box.position = (get_viewport_rect().size - box.size) * 0.5
