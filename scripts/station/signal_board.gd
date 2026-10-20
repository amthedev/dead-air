class_name SignalBoard
extends Console
## The Signal Board (MISSION_01 §5, TECH_DESIGN §5) as an investigation wall (Allan: "aquele
## negócio que tem uma tela poderia colocar uma parede de papéis"): a cork board on the radio room
## wall under a clamp lamp. Every discovered signal is an index card pinned to it; a conflict is a
## sticky note with red and blue yarn to the cards that disagree, and an "analyse" stamp; the
## selected card's full file (source, relay chain, times, claims, metadata) is the typed sheet on the
## right. Paper needs no power: the board stays readable when the "board" load is cut.

const BOARD_SIZE := Vector2(2.0, 1.15)
const BOARD_RES := Vector2i(2048, 1178)
const BOARD_HEIGHT := 1.52          # centre of the cork above the floor
const WALL_Z := -0.448              # the radio room wall's inner face (x = 3.9), in console space
const INK := Color(0.12, 0.11, 0.1)
const INK_SOFT := Color(0.2, 0.19, 0.17)
const STAMP_RED := Color(0.7, 0.12, 0.1)
const YARN := [Color(0.78, 0.1, 0.08), Color(0.12, 0.22, 0.55), Color(0.15, 0.45, 0.2)]
const CARD := Vector2(236, 132)
const GRID_ORIGIN := Vector2(44, 128)
const GRID_STEP := Vector2(266, 162)
const GRID_COLS := 5
const NOTES_AT := Vector2(44, 812)    # conflict notes, along the bottom of the cork
const NOTE_W := 430.0
## Leaning in (a click on the paper): the smallest print on the board, the conflict notes' 19 px,
## stands Console.ZOOM_TEXT_PX tall at 720p (it read ~8.5 px from the focus view: audit 15/10).
const ZOOM_FONT := 19.0
const SHEET_AT := Vector2(1424, 104)   # the typed sheet (the selected card's file)

var _board: ScreenSurface
var _root: Control
var _cards: Control
var _yarn: Control
var _detail: RichTextLabel
var _conflicts: Control
var _header: Label
var _inspect: Button
var _relay_log: Button
var _empty: Control
var _pins: Control
var _hint: Label
var _selected: String = ""
var _signature: String = ""
var _card_at: Dictionary = {}       # signal id -> card centre (viewport px)
var _note_at: Array[Vector2] = []    # conflict note pin points
var _links: Array = []               # [note index, signal id, colour index]
## Each conflict's last analysis (playtest 13/10: ANALYZE pressed four times in a second, it seemed to
## do nothing): fact -> {"kind": "deduced"|"noted"|"open", "text", "at", "inference", "sig"}. While
## the cards on the conflict are the same ("sig"), its note shows the verdict instead of the stamp
## and pressing it shows the analysis again without a new intent.
var _results: Dictionary = {}
var _reading: String = ""            # the conflict whose analysis the sheet shows ("" = the card's file)
var _read_for: float = 0.0           # s the selected card's file has been in front of the player
var _read_id: String = ""            # ...and which card that was
var _fresh: String = ""              # a verdict just typed: its stamp thumps once


func _build() -> void:
	var b := StationBuilder
	add_blocker(Vector3(1.75, 1.2, 0.12), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.06))
	add_interactable("console.board", Vector3(1.7, 1.05, 0.3), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.15))
	# Cork in a varnished pine frame, screwed to the wall.
	var frame_mat := b.paint(Color(0.42, 0.29, 0.17), 0.55, 0.0)
	var face_z := WALL_Z + 0.022
	b.box(self, Vector3(BOARD_SIZE.x + 0.02, BOARD_SIZE.y + 0.02, 0.02), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.01), b.paint(Color(0.45, 0.33, 0.2), 0.95)).set_meta("qa_attach", self)
	for spec in [[Vector3(BOARD_SIZE.x + 0.12, 0.05, 0.035), Vector3(0, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.025, 0)],
			[Vector3(BOARD_SIZE.x + 0.12, 0.05, 0.035), Vector3(0, BOARD_HEIGHT - BOARD_SIZE.y * 0.5 - 0.025, 0)],
			[Vector3(0.05, BOARD_SIZE.y, 0.035), Vector3(BOARD_SIZE.x * 0.5 + 0.025, BOARD_HEIGHT, 0)],
			[Vector3(0.05, BOARD_SIZE.y, 0.035), Vector3(-BOARD_SIZE.x * 0.5 - 0.025, BOARD_HEIGHT, 0)]]:
		var piece := b.box(self, spec[0], spec[1] + Vector3(0, 0, WALL_Z + 0.0175), frame_mat)
		piece.set_meta("qa_attach", self)
	# The papers (an interactive picture printed on the cork plane).
	_board = ScreenSurface.new(BOARD_SIZE, BOARD_RES)
	_board.paper = true
	_board.position = Vector3(0, BOARD_HEIGHT, face_z)
	add_child(_board)
	screens.append(_board)
	# Clamp lamp on the frame's top edge, bent over the papers.
	var lamp := Kit.scene("desk_lamp_arm_01").instantiate() as Node3D
	add_child(lamp)
	# Scaled down and turned along the wall (its arm is 0.6 m long), base on the frame's top rail.
	lamp.scale = Vector3.ONE * 0.6
	lamp.rotation_degrees = Vector3(0, 90, 0)
	lamp.position = Vector3(0.7, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.05 + 0.088 * 0.6, WALL_Z + 0.1)
	for mi in lamp.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa_attach", self)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.86, 0.66)
	spot.light_energy = 4.0
	spot.spot_range = 1.7      # the board only (a longer reach cast a coarse shadow on the floor)
	spot.spot_angle = 55.0
	spot.spot_attenuation = 0.6
	spot.shadow_enabled = true
	add_child(spot)
	spot.position = Vector3(0.45, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.3, WALL_Z + 0.6)
	spot.look_at_from_position(spot.position, Vector3(-0.1, BOARD_HEIGHT - 0.1, WALL_Z), Vector3.UP)
	focus.transform = Transform3D(Basis(), Vector3(0, BOARD_HEIGHT, face_z + 1.3)).looking_at(Vector3(0, BOARD_HEIGHT, face_z), Vector3.UP)
	_build_ui()
	focus_entered.connect(_board.live)
	focus_exited.connect(func() -> void: _board.bake.call_deferred())


# ---------------------------------------------------------------- the paper layout

func _build_ui() -> void:
	_root = Control.new()
	_root.size = Vector2(BOARD_RES)
	_board.viewport.add_child(_root)
	var cork := TextureRect.new()
	cork.texture = _cork_texture()
	cork.size = Vector2(BOARD_RES)
	cork.stretch_mode = TextureRect.STRETCH_SCALE
	cork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(cork)
	# Under everything that answers a click: a click on bare cork or paper leans in (or back out).
	var catcher := Control.new()
	catcher.size = Vector2(BOARD_RES)
	_root.add_child(catcher)
	_catch(catcher)
	# Title strip, taped on.
	var title := _paper(Vector2(40, 26), Vector2(700, 66), Color(0.93, 0.9, 0.8), -0.6)
	_header = _ink_label(title, "", 28, INK, Vector2(70, 13))   # clear of the tape on its corners
	_tape(title, Vector2(-30, 4), 18.0)
	_tape(title, Vector2(662, 6), -12.0)
	# Yarn behind the cards (their writing stays readable), the cards, conflict notes, the pins over
	# all of it, and the dossier.
	_yarn = Control.new()
	_yarn.size = Vector2(BOARD_RES)
	_yarn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_yarn.draw.connect(_draw_yarn)
	_root.add_child(_yarn)
	_cards = Control.new()
	_cards.size = Vector2(BOARD_RES)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (its cards and buttons still take their clicks)
	_root.add_child(_cards)
	_empty = _paper(Vector2(60, 230), Vector2(760, 118), Color(0.96, 0.94, 0.86), -1.2, _cards)   # an index card
	var empty_text := _ink_label(_empty, tr("board.empty"), 24, INK, Vector2(28, 12), 704.0)   # (wrapped on the card: it ran off it; R1/R2; three lines in English, R3)
	empty_text.size.y = 94.0
	empty_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_conflicts = Control.new()
	_conflicts.size = Vector2(BOARD_RES)
	_conflicts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_conflicts)
	var sheet := _paper(SHEET_AT, Vector2(590, 1040), Color(0.95, 0.94, 0.9), 0.5)
	_clip(sheet, Vector2(245, -26))
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.position = Vector2(30, 44)
	_detail.size = Vector2(530, 860)
	_detail.add_theme_font_override("normal_font", load("res://assets/fonts/IBMPlexMono-Regular.ttf"))
	_detail.add_theme_font_override("bold_font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
	_detail.add_theme_font_size_override("normal_font_size", 21)
	_detail.add_theme_font_size_override("bold_font_size", 25)
	_detail.add_theme_color_override("default_color", INK)
	_detail.scroll_active = true
	sheet.add_child(_detail)
	_catch(_detail)
	_inspect = _stamp_button(tr("board.open_meta"), 24)
	_inspect.position = Vector2(30, 950)
	_inspect.pressed.connect(func() -> void:
		zoom_follow(_board, SHEET_AT + Vector2(295, 300), ZOOM_FONT)
		Sim.intent({"type": "signal.inspect", "id": _selected})
		AudioDirector.play_sfx("blip", -10.0)
		_signature = "")
	sheet.add_child(_inspect)
	# The relay log printout, pinned at the top when there is one to read.
	_relay_log = _stamp_button(tr("board.relay_log"), 22)
	_relay_log.add_theme_color_override("font_color", INK)
	var slip := StyleBoxFlat.new()
	slip.bg_color = Color(0.86, 0.9, 0.84)
	slip.set_content_margin_all(12)
	slip.shadow_color = Color(0, 0, 0, 0.35)
	slip.shadow_size = 6
	slip.shadow_offset = Vector2(3, 4)
	for state in ["normal", "hover", "pressed", "focus"]:
		_relay_log.add_theme_stylebox_override(state, slip)
	_relay_log.position = Vector2(1500, 24)
	_relay_log.rotation = deg_to_rad(1.5)
	_relay_log.pressed.connect(func() -> void:
		Sim.intent({"type": "signal.observe", "id": "S13"})
		_selected = "S13"
		_reading = ""
		AudioDirector.play_sfx("blip", -10.0))
	_root.add_child(_relay_log)
	_pins = Control.new()
	_pins.size = Vector2(BOARD_RES)
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pins.draw.connect(_draw_pins)
	_root.add_child(_pins)
	_hint = _ink_label(sheet, tr("board.pick"), 21, INK_SOFT, Vector2(30, 60))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the width: a label grows to its line otherwise
	_hint.custom_minimum_size = Vector2(530, 0)
	_hint.size = Vector2(530, 0)


## Cork: two noise layers (granules and darker blotches) in warm browns.
func _cork_texture() -> Texture2D:
	var img := Image.create(BOARD_RES.x / 2, BOARD_RES.y / 2, false, Image.FORMAT_RGB8)
	var fine := FastNoiseLite.new()
	fine.noise_type = FastNoiseLite.TYPE_CELLULAR
	fine.frequency = 0.09
	fine.seed = 7
	var blot := FastNoiseLite.new()
	blot.frequency = 0.012
	blot.seed = 3
	for y in img.get_height():
		for x in img.get_width():
			var g := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var b := blot.get_noise_2d(x, y) * 0.5 + 0.5
			var v := 0.78 + 0.22 * g - 0.16 * b
			img.set_pixel(x, y, Color(0.74 * v, 0.55 * v, 0.36 * v))
	return ImageTexture.create_from_image(img)


func _paper(pos: Vector2, size: Vector2, color: Color, tilt_deg: float, parent: Control = null) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.shadow_color = Color(0, 0, 0, 0.38)
	style.shadow_size = 7
	style.shadow_offset = Vector2(3, 5)
	style.anti_aliasing = true
	p.add_theme_stylebox_override("panel", style)
	p.position = pos
	p.size = size
	p.pivot_offset = size * 0.5
	p.rotation = deg_to_rad(tilt_deg)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else _root).add_child(p)
	return p


## `width` > 0: the text wraps at that width (set before the text and before it is in the tree: set
## after, the label had already grown to the whole line's width and stayed there).
func _ink_label(parent: Control, text: String, size: int, color: Color, pos: Vector2, width: float = 0.0) -> Label:
	var l := Label.new()
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
		l.size = Vector2(width, 0)
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## A strip of yellowed masking tape.
func _tape(on: Control, pos: Vector2, tilt_deg: float) -> void:
	var t := ColorRect.new()
	t.color = Color(0.92, 0.86, 0.62, 0.78)
	t.position = pos
	t.size = Vector2(74, 26)
	t.rotation = deg_to_rad(tilt_deg)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(t)


## A black binder clip on the top edge of a sheet.
func _clip(on: Control, pos: Vector2) -> void:
	var c := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.09)
	style.set_corner_radius_all(4)
	c.add_theme_stylebox_override("panel", style)
	c.position = pos
	c.size = Vector2(100, 46)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(c)


## A red rubber-stamp button: outlined capitals, no fill.
func _stamp_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", UiTheme.stencil())
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, STAMP_RED if c != "font_hover_color" else Color(0.45, 0.05, 0.04))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = STAMP_RED
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(3)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(STAMP_RED, 0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", normal)
	return b


## A press on `control` that no button took: lean in on that spot of the board, or back out.
func _catch(control: Control) -> void:
	control.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			paper_click(_board, control.get_global_transform() * press.position, ZOOM_FONT))


func controls_hint() -> String:
	return zoom_hint()


# ---------------------------------------------------------------- refresh

func _refresh(delta: float) -> void:
	_note_reading(delta)
	var sim := Sim.sim
	_header.text = "%s   %s %d" % [tr("board.title"), tr("cam.day"), int(sim.mission_data().get("day", 3))]
	_relay_log.visible = sim.world.is_flag("cam03.anomaly_logged") and not sim.signals.is_discovered("S13")
	var ids := sim.signals.discovered_ids()
	var sig := "%s|%s|%d|%d|%s|%s" % [",".join(ids), _selected, sim.signals.to_dict()["inspected"].size(),
		sim.signals.conflicts().size(), _relay_log.visible, _reading]
	if sig == _signature:
		return
	_signature = sig
	if _selected == "" and not ids.is_empty():
		_selected = ids[ids.size() - 1]
	if _reading != "" and _conflict_sig(sim, _reading) == "":
		_reading = ""   # that conflict is gone from the board
	_rebuild_cards(ids)
	_rebuild_conflicts(sim)
	if _reading != "":
		_detail.text = _analysis_text(sim, _reading)
	else:
		_detail.text = _detail_text(sim, _selected) if _selected != "" else ""
	_hint.visible = _selected == "" and _reading == ""
	_inspect.visible = _reading == "" and _selected != "" and not sim.signals.is_inspected(_selected)
	_yarn.queue_redraw()
	_pins.queue_redraw()
	if not focused:
		_board.bake.call_deferred()


## A card's file read at the board in focus for READ_SECONDS tells the Simulation (flag "read.<id>"):
## what it claims is then something the player has seen, not just something on file (night 1: the
## chained yard gate, which CAM-02 cannot show, offers its radio warning only after this).
const READ_SECONDS := 1.5


func _note_reading(delta: float) -> void:
	var sim := Sim.sim
	if not focused or _reading != "" or _selected == "" or _selected != _read_id \
			or sim.world.is_flag("read.%s" % _selected):
		_read_for = 0.0
		_read_id = _selected
		return
	_read_for += delta
	if _read_for >= READ_SECONDS:
		_read_for = 0.0
		Sim.intent({"type": "signal.read", "id": _selected})


func _rebuild_cards(ids: Array) -> void:
	for c in _cards.get_children():
		if c != _empty:
			c.queue_free()
	_card_at.clear()
	_empty.visible = ids.is_empty()
	for i in ids.size():
		var sid: String = ids[i]
		var cell := Vector2(i % GRID_COLS, i / GRID_COLS)
		var jitter := Vector2(float(absi(hash(sid + "x")) % 17) - 8.0, float(absi(hash(sid + "y")) % 13) - 6.0)
		var pos := GRID_ORIGIN + cell * GRID_STEP + jitter
		var card := Button.new()
		card.position = pos
		card.size = CARD
		card.pivot_offset = CARD * 0.5
		card.rotation = deg_to_rad(float(absi(hash(sid)) % 7) - 3.0)
		card.clip_text = true
		card.clip_contents = true   # (nothing written on a card runs off its edge)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.96, 0.94, 0.86) if sid != _selected else Color(0.99, 0.93, 0.62)
		style.shadow_color = Color(0, 0, 0, 0.4)
		style.shadow_size = 6
		style.shadow_offset = Vector2(3, 5)
		style.border_color = Color(0.8, 0.3, 0.25, 0.7)
		style.border_width_top = 3   # the red rule of an index card
		var hover := style.duplicate() as StyleBoxFlat
		hover.bg_color = style.bg_color.lightened(0.25)
		for state in ["normal", "focus", "disabled"]:
			card.add_theme_stylebox_override(state, style)
		card.add_theme_stylebox_override("hover", hover)
		card.add_theme_stylebox_override("pressed", hover)
		card.pressed.connect(func() -> void:
			_selected = sid
			_reading = ""
			_signature = ""
			zoom_follow(_board, pos + CARD * 0.5, ZOOM_FONT)
			AudioDirector.play_sfx("button", -12.0))
		_cards.add_child(card)
		var head := _ink_label(card, sid, 30, INK, Vector2(14, 12))
		head.add_theme_font_override("font", UiTheme.stencil())
		var body := Label.new()
		body.text = tr("sig.%s.short" % sid)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (before the width: a label grows to its line otherwise, and ran off the card)
		body.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		body.position = Vector2(12, 48)
		body.custom_minimum_size = Vector2(CARD.x - 22, 0)
		body.size = Vector2(CARD.x - 22, CARD.y - 52)
		body.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-Regular.ttf"))
		body.add_theme_font_size_override("font_size", 18)   # (three whole lines on the card, not two cut short)
		body.add_theme_constant_override("line_spacing", -2)
		body.add_theme_color_override("font_color", INK_SOFT)
		body.clip_text = true
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(body)
		_card_at[sid] = pos + Vector2(CARD.x * 0.5, 10)


## "A3", "A3 e R1", "A3, R1 e R2".
func _and(ids: Array) -> String:
	if ids.size() <= 1:
		return "".join(ids)
	return ", ".join(ids.slice(0, ids.size() - 1)) + " " + tr("board.and") + " " + str(ids[-1])


func _rebuild_conflicts(sim: Simulation) -> void:
	for c in _conflicts.get_children():
		c.queue_free()
	_note_at.clear()
	_links.clear()
	var list := sim.signals.conflicts()
	if list.is_empty():   # a yellow note saying so, pinned where the conflicts would go
		var calm := _paper(NOTES_AT + Vector2(0, 30), Vector2(760, 84), Color(0.98, 0.86, 0.36), 0.8, _conflicts)
		_ink_label(calm, tr("board.no_conflict"), 22, INK, Vector2(24, 26))
		return
	for n in list.size():
		var c: Dictionary = list[n]
		var fact: String = c["fact"]
		var note := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.98, 0.86, 0.36)
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 6
		style.shadow_offset = Vector2(3, 4)
		style.set_content_margin_all(12)
		style.content_margin_top = 22
		note.add_theme_stylebox_override("panel", style)
		note.position = NOTES_AT + Vector2((n % 3) * (NOTE_W + 22), (n / 3) * 182) + Vector2(0, float(absi(hash(fact)) % 9))
		note.custom_minimum_size = Vector2(NOTE_W, 150)
		note.size = Vector2(NOTE_W, 150)
		note.pivot_offset = Vector2(NOTE_W * 0.5, 75)
		note.rotation = deg_to_rad(float(absi(hash(fact)) % 5) - 2.0)
		_catch(note)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.add_child(col)
		var parts: Array[String] = []
		var colour := 0
		for value in c["values"]:
			var who: Array = c["values"][value]
			parts.append(tr("board.says") % [_and(who), tr("val.%s" % value)])
			for sid in c["values"][value]:
				_links.append([n, str(sid), colour % YARN.size()])
			colour += 1
		var text := Label.new()
		text.text = "%s\n%s\n%s" % [tr("board.conflict"), tr("fact.%s" % fact), "\n".join(parts)]   # (what does not match, then one line per version)
		text.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
		text.add_theme_font_size_override("font_size", 17)
		text.add_theme_color_override("font_color", INK)
		text.custom_minimum_size = Vector2(NOTE_W - 24, 0)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(text)
		# The ANALYZE stamp, or once analysed (and nothing new on it since) the verdict, which shows
		# the analysis on the sheet again.
		var done: Dictionary = _results.get(fact, {})
		var current := not done.is_empty() and str(done["sig"]) == JSON.stringify(c["values"])
		var stamp := _stamp_button(_verdict(done) if current else tr("board.analyze"), 20)
		stamp.pressed.connect(func() -> void: _analyze(fact))
		# In a plain holder, not straight in the column: a container's layout puts its children's
		# scale back to 1, and the stamp coming down is a scale.
		var holder := Control.new()
		holder.custom_minimum_size = stamp.get_combined_minimum_size()
		holder.size_flags_horizontal = Control.SIZE_SHRINK_END
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(stamp)
		col.add_child(holder)
		_conflicts.add_child(note)
		if current and fact == _fresh:   # just typed: the stamp comes down on the note
			_fresh = ""
			stamp.pivot_offset = holder.custom_minimum_size * 0.5
			var thump := stamp.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			thump.tween_property(stamp, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 1.2)
			thump.parallel().tween_property(stamp, "modulate:a", 1.0, 0.08).from(0.0).set_trans(Tween.TRANS_LINEAR)
		_note_at.append(note.position + Vector2(NOTE_W * 0.5, 12))


## Red and blue yarn from each conflict note to the cards on either side of it, with pins.
func _draw_yarn() -> void:
	for link in _links:
		var from: Vector2 = _note_at[link[0]] if link[0] < _note_at.size() else Vector2.ZERO
		if not _card_at.has(link[1]):
			continue
		var to: Vector2 = _card_at[link[1]]
		var colour: Color = YARN[link[2]]
		var sag := (from + to) * 0.5 + Vector2(0, 26)
		var points := PackedVector2Array()
		for k in 17:
			var t := k / 16.0
			points.append(from.lerp(sag, t).lerp(sag.lerp(to, t), t))
		_yarn.draw_polyline(points, Color(0, 0, 0, 0.3), 4.0, true)
		_yarn.draw_polyline(points, colour, 2.6, true)



## The red pins, over cards and notes.
func _draw_pins() -> void:
	var pins: Array = _card_at.values()
	pins.append_array(_note_at)
	for pin in pins:
		_pins.draw_circle(pin + Vector2(2, 3), 8.0, Color(0, 0, 0, 0.35))
		_pins.draw_circle(pin, 8.0, Color(0.72, 0.08, 0.07))
		_pins.draw_circle(pin + Vector2(-2.5, -2.5), 2.6, Color(1, 0.75, 0.7))


## Every press answers on the board: the note's stamp turns into the verdict and the sheet shows the
## analysis (the deduction, the chapter's note on the conflict, or what is missing to settle it).
## Pressed again with the same cards on the conflict, it shows the same answer without a new intent.
func _analyze(fact: String) -> void:
	var sim := Sim.sim
	var done: Dictionary = _results.get(fact, {})
	if done.is_empty() or str(done["sig"]) != _conflict_sig(sim, fact):
		var result := Sim.intent({"type": "signal.analyze", "fact": fact})
		if not bool(result.get("ok", false)):
			return
		var inference := str(result.get("inference", ""))
		var hint := str(result.get("hint", ""))   # mission.json "analysis_hints"
		var kind := "deduced" if inference != "" else ("noted" if hint != "" else "open")
		var text := tr("board.inconclusive")
		if inference != "":   # under "NEW CARD: K3", the card's line and its note
			text = tr("sig.%s.short" % inference)
			if tr("sig.%s.note" % inference) != "sig.%s.note" % inference:
				text += "\n" + tr("sig.%s.note" % inference)
			_selected = inference
		elif hint != "":
			text = tr(hint)
		_results[fact] = {"kind": kind, "text": text, "at": sim.clock.time_s, "inference": inference,
			"sig": _conflict_sig(sim, fact)}   # after the intent: a deduction's own card is on it now
		_fresh = fact
		if inference != "":
			AudioDirector.play_sfx("beep", -6.0, 1.3)
		else:
			AudioDirector.play_sfx("button", -8.0, 0.7)
	else:
		AudioDirector.play_sfx("button", -12.0)
	_reading = fact
	_signature = ""
	zoom_follow(_board, SHEET_AT + Vector2(295, 300), ZOOM_FONT)   # the answer is typed on the sheet


## What the cards on a conflict are ("" = no such conflict on the board now).
func _conflict_sig(sim: Simulation, fact: String) -> String:
	for c in sim.signals.conflicts():
		if c["fact"] == fact:
			return JSON.stringify(c["values"])
	return ""


func _verdict(done: Dictionary) -> String:
	match str(done["kind"]):
		"deduced":
			return tr("board.verdict.deduced") % str(done["inference"])
		"noted":
			return tr("board.verdict.noted")
	return tr("board.verdict.open")


## The analysis of a conflict on the typed sheet: when it was made, the two sides with their cards
## and how many independent sources back each, and the answer.
func _analysis_text(sim: Simulation, fact: String) -> String:
	var done: Dictionary = _results.get(fact, {})
	var out: Array[String] = []
	out.append("[b]%s · %s[/b]" % [tr("board.analysis"), MissionClock.format(float(done.get("at", sim.clock.time_s)))])
	out.append("%s: %s\n" % [tr("board.conflict"), tr("fact.%s" % fact)])
	for c in sim.signals.conflicts():
		if c["fact"] != fact:
			continue
		for value in c["values"]:
			var sources := _sources(sim, fact, value)
			out.append("• [b]%s[/b]  [color=#5b5649](%s)[/color]" % [tr("val.%s" % value),
				tr("board.sources_one") if sources == 1 else tr("board.sources_many") % sources])
			for sid in c["values"][value]:
				out.append("[indent]%s  %s[/indent]" % [sid, tr("sig.%s.short" % sid)])
	if not done.is_empty():
		var head := tr("board.result.%s" % done["kind"])
		if str(done["kind"]) == "deduced":
			head = head % str(done["inference"])
		out.append("\n[color=#a3201a][b]%s[/b][/color]" % head)
		out.append(StoryText.fill(str(done["text"])))
	return "\n".join(out)


## Independent sources behind one side of a conflict: a deduction drawn on this board is not a
## source of its own (it comes from the cards it was drawn from).
## (SignalGraph.independent_support, leaving out the board's own deductions.)
func _sources(sim: Simulation, fact: String, value: Variant) -> int:
	var group: Array = sim.signals.claims_for(fact).get(value, [])
	var count := 0
	for sid in group:
		if str(sim.signals.definition(str(sid)).get("source", "")) == "analysis":
			continue
		var dependent := false
		for dep in sim.signals.revealed_dependencies(str(sid)):
			dependent = dependent or group.has(dep)
		count += 0 if dependent else 1
	return count


func _detail_text(sim: Simulation, id: String) -> String:
	var def := sim.signals.definition(id)
	var src: Dictionary = sim.signals.sources.get(def["source"], {})
	var out: Array[String] = []
	out.append("[b]%s[/b]  %s\n" % [id, tr("sig.%s.short" % id)])
	out.append("%s: %s" % [tr("board.source"), tr(str(src.get("label_key", "")))])
	out.append("%s: %s → RK-7" % [tr("board.chain"), " → ".join(src.get("chain", []))])
	out.append("%s: %s" % [tr("board.observed"), _time_text(str(def.get("observed_at", "live")), sim)])
	if def.has("received_at"):
		out.append("%s: %s" % [tr("board.received"), def["received_at"]])
	out.append("\n[b]%s:[/b]" % tr("board.claims"))
	for claim in def.get("claims", []):
		var support := sim.signals.independent_support(claim["fact"], claim["value"])
		var count := tr("board.sources_one") if support == 1 else tr("board.sources_many") % support
		out.append("  • %s: %s  [color=#5b5649](%s)[/color]" % [tr("fact.%s" % claim["fact"]), tr("val.%s" % claim["value"]), count])
	if not def.get("claims", []).is_empty():   # what the count means: "two against one" rests on it
		out.append("[color=#5b5649]› %s[/color]" % tr("board.support_note"))
	var note_key := "sig.%s.note" % id
	if def.get("claims", []).is_empty() or def["source"] == "analysis" or tr(note_key) != note_key:
		out.append("  • %s" % StoryText.fill(tr(note_key)))
	if sim.signals.is_inspected(id):
		var deps := sim.signals.revealed_dependencies(id)
		out.append("\n%s: %s" % [tr("board.depends"), ", ".join(deps) if not deps.is_empty() else tr("board.none")])
		for meta in def.get("meta", []):
			out.append("[color=#a3201a]› %s[/color]" % tr("meta.%s" % meta))
	return "\n".join(out)


func _time_text(observed: String, sim: Simulation) -> String:
	if observed == "live":
		return "%s (%s)" % [tr("board.live"), MissionClock.format(sim.clock.time_s)]
	return observed
