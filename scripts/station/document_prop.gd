class_name DocumentProp
extends Console
## A paper document on a desk (works log, shift notes). Using it opens a reading overlay; reading
## a document that is a signal (S11) records it.

var signal_id: String
var title_key: String
var body_key: String
var _reader: CanvasLayer
var _held: Node3D
var _lifting: bool = false


func _init(p_signal_id: String = "", p_title_key: String = "", p_body_key: String = "") -> void:
	signal_id = p_signal_id
	title_key = p_title_key
	body_key = p_body_key


func _build() -> void:
	# A clipboard with a sheet on it (CC0 clipboard + a paper sheet), lying on its desk.
	var y := 0.005
	_held = Node3D.new()   # the clipboard and its sheet move together when picked up
	add_child(_held)
	var board := Kit.place(_held, "clipboard", Vector3(0, y, 0), 0.0, 1.0, "console_part")
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.2, 0.27)
	sheet.mesh = quad
	sheet.material_override = StationBuilder.paint(UiTheme.PAPER, 0.95)
	sheet.rotation_degrees.x = -90.0
	sheet.position = Vector3(0, y + 0.012, 0.02)
	_held.add_child(sheet)
	add_interactable("console.read", Vector3(0.4, 0.3, 0.45), Vector3(0, y + 0.1, 0))


func _on_used(_player: Node) -> void:
	if _reader or _lifting:
		return
	if signal_id != "":
		Sim.intent({"type": "signal.observe", "id": signal_id})
	AudioDirector.play_sfx("chair", -12.0, 1.6)
	# Pick it up: the clipboard lifts and tilts towards the reader, then the page fills the view;
	# closing puts it back down.
	var lift := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(_held, "position", Vector3(0, 0.16, 0.08), 0.28)
	lift.parallel().tween_property(_held, "rotation_degrees:x", 55.0, 0.28)
	_lifting = true
	await lift.finished
	_lifting = false
	_reader = DocumentReader.new(StoryText.line(title_key), StoryText.line(body_key))
	get_tree().root.add_child(_reader)
	_reader.tree_exited.connect(func() -> void:
		_reader = null
		if is_inside_tree():
			var put := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			put.tween_property(_held, "position", Vector3.ZERO, 0.35)
			put.parallel().tween_property(_held, "rotation_degrees:x", 0.0, 0.35)
			AudioDirector.play_sfx("thunk", -18.0, 1.8))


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
		var center := CenterContainer.new()   # centred whatever the screen and the text's length
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)
		var paper := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = UiTheme.PAPER
		style.set_content_margin_all(48)
		paper.add_theme_stylebox_override("panel", style)
		paper.custom_minimum_size = Vector2(780, 0)
		center.add_child(paper)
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
		# A long page scrolls inside the paper (wheel, drag or the stick) instead of running off the screen.
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(700, 0)
		scroll.add_child(body)
		box.add_child(scroll)
		_scroll = scroll
		_fit_page.call_deferred()
		box.add_child(ScrollCue.new(scroll))   # while more of the page is below the fold
		var hint := Label.new()
		hint.text = tr("ui.close_hint")
		hint.add_theme_font_override("font", UiTheme.sans())
		hint.add_theme_font_size_override("font_size", 18)
		hint.add_theme_color_override("font_color", Color(0.3, 0.3, 0.28))
		box.add_child(hint)

	var _scroll: ScrollContainer

	## The page as tall as its text once laid out, but never taller than the screen allows.
	func _fit_page() -> void:
		var body := _scroll.get_child(0) as Control
		var room := get_viewport().get_visible_rect().size.y - 300.0
		_scroll.custom_minimum_size.y = minf(room, body.get_combined_minimum_size().y)

	func _process(delta: float) -> void:
		var stick := Input.get_axis("look_up", "look_down") + Input.get_axis("move_forward", "move_back")
		if _scroll and absf(stick) > 0.2:
			_scroll.scroll_vertical += int(stick * 900.0 * delta)

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("interact") or event.is_action_pressed("focus_exit") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			get_tree().paused = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			queue_free()
