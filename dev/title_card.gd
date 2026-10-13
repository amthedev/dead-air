extends Control
## Dev: trailer cards (captured to PNG with dev/capture.tscn). Without arguments the end card
## ("DEAD AIR"); --line="..." for an intertitle, --sub="..." for the small line under it.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var line := ""
	var sub := "RK-7 · DIA 3 · 04:12"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--line="):
			line = arg.trim_prefix("--line=")
		elif arg.begins_with("--sub="):
			sub = arg.trim_prefix("--sub=")
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var title := Label.new()
	title.text = "DEAD AIR" if line == "" else line
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.stencil())
	title.add_theme_font_size_override("font_size", 170 if line == "" else 64)
	title.add_theme_color_override("font_color", Color(0.85, 0.83, 0.76))
	box.add_child(title)
	if sub != "":
		var small := Label.new()
		small.text = sub
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		small.add_theme_font_override("font", UiTheme.mono())
		small.add_theme_font_size_override("font_size", 44 if line == "" else 30)
		small.add_theme_color_override("font_color", UiTheme.PHOSPHOR_DIM)
		box.add_child(small)
	box.position = Vector2(-box.size.x * 0.5, -box.size.y * 0.5)
	await get_tree().process_frame
	box.position = (get_viewport_rect().size - box.size) * 0.5
