class_name TimelineWall
extends Console
## The timeline wall (CHAPTER_03 §2.2): a strip of butcher paper on the radio room's south wall with
## two strings across it, TONIGHT and DOES NOT FIT TONIGHT. Every clip of the street is pinned on as
## a printout (CAM-04 frames are printed from the camera's own picture; radio and relay entries are
## typed slips). ← → move a clip along its string, ↕ moves it to the other string; CHECK asks the
## Simulation whether the montage holds (it costs two minutes). Paper: readable without power.

const THREAD := "aurora"
const BOARD_SIZE := Vector2(2.2, 1.29)
const BOARD_RES := Vector2i(2048, 1200)
const BOARD_HEIGHT := 1.5
const WALL_Z := -0.448
const INK := Color(0.12, 0.11, 0.1)
const INK_SOFT := Color(0.22, 0.2, 0.18)
const STAMP_RED := Color(0.7, 0.12, 0.1)
const CARD := Vector2(262, 350)
const CARD_STEP := 282.0
const ROWS := {"tonight": 200.0, "other": 650.0}   # top of each row of cards
const PRINT_SIZE := Vector2i(320, 240)

var _board: ScreenSurface
var _root: Control
var _cards: Control
var _strings: Control
var _result: Label
var _deduced: Label
var _empty: Label
var _signature: String = ""
var _pins: Array[Vector2] = []
## Printouts of CAM-04 frames, rendered once each from a private copy of the street.
var _print_vp: SubViewport
var _print_set: AuroraStreet
var _prints: Dictionary = {}       # clip id -> Texture2D
var _queue: Array[String] = []
var _printing: bool = false
var _print_shader: Shader


func _build() -> void:
	var b := StationBuilder
	add_blocker(Vector3(BOARD_SIZE.x - 0.1, 1.2, 0.1), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.05))
	add_interactable("console.timeline", Vector3(BOARD_SIZE.x, 1.1, 0.3), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.15))
	# Butcher paper on battens, screwed to the wall; a striplight over it.
	var batten := b.paint(Color(0.36, 0.26, 0.16), 0.6)
	for y in [BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.02, BOARD_HEIGHT - BOARD_SIZE.y * 0.5 - 0.02]:
		b.box(self, Vector3(BOARD_SIZE.x + 0.1, 0.04, 0.025), Vector3(0, y, WALL_Z + 0.0125), batten).set_meta("qa_attach", self)
	_board = ScreenSurface.new(BOARD_SIZE, BOARD_RES)
	_board.paper = true
	_board.position = Vector3(0, BOARD_HEIGHT, WALL_Z + 0.012)
	add_child(_board)
	screens.append(_board)
	var tube := b.box(self, Vector3(1.2, 0.05, 0.07), Vector3(0, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.2, WALL_Z + 0.12), b.emissive(Color(1.0, 0.95, 0.85), 3.0))
	tube.set_meta("qa_attach", self)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.93, 0.8)
	spot.light_energy = 2.6
	spot.spot_range = 2.2
	spot.spot_angle = 62.0
	spot.shadow_enabled = true
	add_child(spot)
	spot.position = Vector3(0, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.18, WALL_Z + 0.45)
	spot.look_at_from_position(spot.position, Vector3(0, BOARD_HEIGHT - 0.15, WALL_Z), Vector3.UP)
	focus.transform = Transform3D(Basis(), Vector3(0, BOARD_HEIGHT, WALL_Z + 1.45)).looking_at(Vector3(0, BOARD_HEIGHT, WALL_Z), Vector3.UP)
	_build_ui()
	_build_printer()
	focus_entered.connect(_board.live)
	focus_exited.connect(func() -> void: _board.bake.call_deferred())


func _build_ui() -> void:
	_root = Control.new()
	_root.size = Vector2(BOARD_RES)
	_board.viewport.add_child(_root)
	var paper := ColorRect.new()   # butcher paper, a little yellowed
	paper.color = Color(0.83, 0.79, 0.68)
	paper.size = Vector2(BOARD_RES)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(paper)
	var title := _ink(_root, tr("timeline.title"), 40, INK, Vector2(44, 26))
	title.add_theme_font_override("font", UiTheme.stencil())
	_ink(_root, tr("timeline.rule"), 26, STAMP_RED, Vector2(46, 82))
	for row in ROWS:
		_ink(_root, tr("timeline.%s" % row), 28, INK_SOFT, Vector2(46, float(ROWS[row]) - 66.0)).add_theme_font_override("font", UiTheme.stencil())
	_strings = Control.new()
	_strings.size = Vector2(BOARD_RES)
	_strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strings.draw.connect(_draw_strings)
	_root.add_child(_strings)
	_cards = Control.new()
	_cards.size = Vector2(BOARD_RES)
	_root.add_child(_cards)
	_empty = _ink(_root, tr("timeline.empty"), 28, INK_SOFT, Vector2(60, 330))
	_result = _ink(_root, "", 30, STAMP_RED, Vector2(46, 1052))
	_deduced = _ink(_root, "", 24, INK, Vector2(46, 1100))
	_deduced.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deduced.size = Vector2(1500, 90)
	var check := _stamp(tr("timeline.check"), 30)
	check.position = Vector2(1640, 1060)
	check.pressed.connect(_check)
	_root.add_child(check)


## A private copy of the street in its own world, posed and rendered once per CAM-04 frame.
func _build_printer() -> void:
	_print_vp = SubViewport.new()
	_print_vp.size = PRINT_SIZE
	_print_vp.own_world_3d = true
	_print_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_print_vp)
	_print_set = AuroraStreet.new()
	_print_vp.add_child(_print_set)
	_print_shader = Shader.new()
	_print_shader.code = """shader_type canvas_item;
// A thermal printout of a CCTV frame: grey, contrasty, a little uneven.
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	g = clamp((g - 0.03) * 2.4, 0.0, 1.0);
	g = mix(g, g * (0.88 + 0.12 * hash(floor(UV * vec2(320.0, 240.0)))), 0.6);
	g *= 0.92 + 0.08 * step(0.5, fract(UV.y * 120.0));
	COLOR = vec4(mix(vec3(0.12, 0.11, 0.1), vec3(0.9, 0.88, 0.82), g), 1.0);
}"""


# ---------------------------------------------------------------- refresh

func _refresh(_delta: float) -> void:
	var sim := Sim.sim
	if not sim.timeline.has_thread(THREAD):
		return
	var rows: Dictionary = sim.timeline.arrangement[THREAD]
	for id in (rows["tonight"] as Array) + (rows["other"] as Array):
		var sid := str(id)
		if _is_photo(sim, sid) and not _prints.has(sid) and not _queue.has(sid):
			_queue.append(sid)
	_print_next()
	var last: Dictionary = sim.timeline.last_result.get(THREAD, {})
	var sig := "%s|%s|%s|%s" % [rows, _prints.size(), last, sim.signals.discovered_ids().size()]
	if sig == _signature:
		return
	_signature = sig
	_rebuild(sim, rows)
	if not focused:
		_board.bake.call_deferred()


func _is_photo(sim: Simulation, id: String) -> bool:
	return str(sim.signals.definition(id).get("source", "")) == "cam04"


func _rebuild(sim: Simulation, rows: Dictionary) -> void:
	for c in _cards.get_children():
		c.queue_free()
	_pins.clear()
	var total := 0
	for row in ROWS:
		var list: Array = rows[row]
		for i in list.size():
			_card(sim, str(list[i]), row, Vector2(40.0 + i * CARD_STEP, float(ROWS[row])))
			total += 1
	_empty.visible = total == 0
	_strings.queue_redraw()


func _card(sim: Simulation, id: String, row: String, pos: Vector2) -> void:
	var card := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.94, 0.9)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(3, 5)
	card.add_theme_stylebox_override("panel", style)
	card.position = pos
	card.size = CARD
	card.pivot_offset = Vector2(CARD.x * 0.5, 0)
	card.rotation = deg_to_rad(float(absi(hash(id)) % 5) - 2.0)
	_cards.add_child(card)
	_pins.append(pos + Vector2(CARD.x * 0.5, 2))
	var def := sim.signals.definition(id)
	# The picture: the printed frame, or a typed slip for radio and relay entries.
	if _is_photo(sim, id):
		if _prints.get(id) != null:
			var img := TextureRect.new()
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # before the size: else the picture's own size wins
			img.stretch_mode = TextureRect.STRETCH_SCALE
			img.texture = _prints[id]
			img.position = Vector2(11, 12)
			img.size = Vector2(240, 180)
			var m := ShaderMaterial.new()
			m.shader = _print_shader
			img.material = m
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(img)
		else:
			var wait := ColorRect.new()
			wait.color = Color(0.3, 0.29, 0.27)
			wait.position = Vector2(11, 12)
			wait.size = Vector2(240, 180)
			wait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(wait)
	else:
		var slip := _ink(card, "%s\n%s" % [tr(str(sim.signals.sources.get(def.get("source", ""), {}).get("label_key", ""))), tr("sig.%s.short" % id)],
			19, INK_SOFT, Vector2(14, 16))
		slip.add_theme_font_override("font", UiTheme.mono())
		slip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the size, so the text wraps to it
		slip.custom_minimum_size = Vector2(234, 0)
		slip.size = Vector2(234, 176)
	var head := _ink(card, id, 30, INK, Vector2(12, 196))
	head.add_theme_font_override("font", UiTheme.stencil())
	var stamp := _ink(card, _stamp_text(sim, id), 20, STAMP_RED, Vector2(84, 202))
	stamp.add_theme_font_override("font", UiTheme.mono())
	var text := _ink(card, tr("sig.%s.short" % id) if _is_photo(sim, id) else "", 18, INK_SOFT, Vector2(12, 236))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.clip_text = true
	text.size = Vector2(240, 62)
	text.add_theme_font_override("font", UiTheme.mono())
	for spec in [["←", -1, false, 12.0], ["↕", 0, true, 101.0], ["→", 1, false, 190.0]]:   # glyphs the mono font has
		var btn := _stamp(spec[0], 24)
		btn.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
		btn.position = Vector2(spec[3], 302)
		btn.custom_minimum_size = Vector2(60, 38)
		var step: int = spec[1]
		var swap: bool = spec[2]
		btn.pressed.connect(func() -> void:
			Sim.intent({"type": "timeline.move", "thread": THREAD, "clip": id, "step": step, "swap": swap})
			AudioDirector.play_sfx("button", -12.0, 1.3 if swap else 1.0))
		card.add_child(btn)


## What the clip's own stamp says (day and time), as it was printed.
func _stamp_text(sim: Simulation, id: String) -> String:
	var observed := str(sim.signals.definition(id).get("observed_at", "live"))
	if observed == "live":
		return "D%d %s" % [int(sim.mission_data().get("day", 5)), MissionClock.format(sim.signals.discovered_at(id), true)]
	return observed


func _draw_strings() -> void:
	for row in ROWS:
		var y := float(ROWS[row]) + 2.0
		var points := PackedVector2Array()
		for k in 33:
			var x := 28.0 + k * (BOARD_RES.x - 56.0) / 32.0
			points.append(Vector2(x, y + 7.0 * sin(k / 32.0 * PI)))
		_strings.draw_polyline(points, Color(0, 0, 0, 0.25), 4.0, true)
		_strings.draw_polyline(points, Color(0.55, 0.12, 0.1), 2.4, true)
	for pin in _pins:
		_strings.draw_circle(pin + Vector2(2, 3), 8.0, Color(0, 0, 0, 0.35))
		_strings.draw_circle(pin, 8.0, Color(0.15, 0.25, 0.55))
		_strings.draw_circle(pin + Vector2(-2.5, -2.5), 2.6, Color(0.75, 0.82, 1.0))


func _check() -> void:
	var result := Sim.intent({"type": "timeline.check", "thread": THREAD})
	if not result.get("ok", false):
		return
	if result.get("holds", false):
		_result.text = tr("timeline.holds")
		AudioDirector.play_sfx("beep", -6.0, 1.3)
	else:
		_result.text = tr("timeline.errors") % int(result.get("errors", 0))
		AudioDirector.play_sfx("button", -10.0, 0.7)
	var lines: Array[String] = []
	for id in result.get("deductions", []):
		lines.append(tr("timeline.deduced") % tr("sig.%s.short" % id))
	_deduced.text = "\n".join(lines)
	_signature = ""


# ---------------------------------------------------------------- the printer

## Prints the next frame in the queue: pose the private street, render it twice (the fire and the
## figures settle), copy the picture. Headless runs have no picture: the card keeps its grey box.
func _print_next() -> void:
	if _printing or _queue.is_empty() or not is_inside_tree():
		return
	_printing = true
	var id: String = _queue.pop_front()
	_print_set.pose_frame(id)
	for k in 2:
		_print_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var img := _print_vp.get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if img and not img.is_empty():
		_prints[id] = ImageTexture.create_from_image(img)
	else:
		_prints[id] = null
	_printing = false
	_signature = ""


# ---------------------------------------------------------------- paper helpers

func _ink(parent: Control, text: String, size: int, color: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _stamp(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiTheme.stencil())
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, STAMP_RED if c != "font_hover_color" else Color(0.45, 0.05, 0.04))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = STAMP_RED
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(3)
	normal.set_content_margin_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(STAMP_RED, 0.12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", normal)
	return b
