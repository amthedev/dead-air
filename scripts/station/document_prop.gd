class_name DocumentProp
extends Console
## A paper document on a desk (works log, shift notes). Using it opens a reading overlay; reading
## a document that is a signal (S11) records it.

var signal_id: String
var title_key: String
var body_key: String
var _reader: CanvasLayer


func _init(p_signal_id: String = "", p_title_key: String = "", p_body_key: String = "") -> void:
	signal_id = p_signal_id
	title_key = p_title_key
	body_key = p_body_key


func _build() -> void:
	# A clipboard with a sheet on it (CC0 clipboard + a paper sheet), lying on its desk.
	var y := 0.005
	var board := Kit.place(self, "clipboard", Vector3(0, y, 0), 0.0, 1.0, "console_part")
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.27)
	sheet.mesh = quad
	sheet.material_override = StationBuilder.paint(UiTheme.PAPER, 0.95)
	sheet.rotation_degrees.x = -90.0
	sheet.position = Vector3(0, y + 0.012, 0.02)
	add_child(sheet)
	add_interactable("console.read", Vector3(0.4, 0.3, 0.45), Vector3(0, y + 0.1, 0))


func _on_used(_player: Node) -> void:
	if _reader:
		return
	if signal_id != "":
		Sim.intent({"type": "signal.observe", "id": signal_id})
	AudioDirector.play_sfx("chair", -12.0, 1.6)
	_reader = DocumentReader.new(tr(title_key), tr(body_key))
	get_tree().root.add_child(_reader)
	_reader.tree_exited.connect(func() -> void: _reader = null)


class DocumentReader:
	extends CanvasLayer
	## Full-screen paper. Closes with interact / focus_exit / pause.

	var _title: String
	var _body: String

	func _init(title: String, body: String) -> void:
		_title = title
		_body = body
		layer = 20

	func _ready() -> void:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
		process_mode = Node.PROCESS_MODE_ALWAYS
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.75)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
		var paper := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = UiTheme.PAPER
		style.set_content_margin_all(48)
		paper.add_theme_stylebox_override("panel", style)
		paper.set_anchors_preset(Control.PRESET_CENTER)
		paper.custom_minimum_size = Vector2(780, 0)
		paper.position = Vector2(-390, -360)
		add_child(paper)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 18)
		paper.add_child(box)
		var title := Label.new()
		title.text = _title
		title.add_theme_font_override("font", UiTheme.stencil())
		title.add_theme_font_size_override("font_size", 40)
		title.add_theme_color_override("font_color", Color(0.15, 0.14, 0.12))
		box.add_child(title)
		var body := Label.new()
		body.text = _body
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(684, 0)
		body.add_theme_font_override("font", UiTheme.mono())
		body.add_theme_font_size_override("font_size", 28)
		body.add_theme_color_override("font_color", Color(0.12, 0.12, 0.11))
		box.add_child(body)
		var hint := Label.new()
		hint.text = tr("ui.close_hint")
		hint.add_theme_font_override("font", UiTheme.sans())
		hint.add_theme_font_size_override("font_size", 18)
		hint.add_theme_color_override("font_color", Color(0.3, 0.3, 0.28))
		box.add_child(hint)

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("interact") or event.is_action_pressed("focus_exit") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			queue_free()
