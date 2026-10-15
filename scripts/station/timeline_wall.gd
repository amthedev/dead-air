class_name TimelineWall
extends Console
## The timeline wall (CHAPTER_03 §2.2): a strip of butcher paper on the radio room's south wall with
## two strings across it, TONIGHT and DOES NOT FIT TONIGHT. Every clip of the street is pinned on as
## a printout (CAM-04 frames are printed from the camera's own picture; radio and relay entries are
## typed slips). ← → move a clip along its string, ↕ moves it to the other string; CHECK asks the
## Simulation whether the montage holds (it costs two minutes). Paper: readable without power.
##
## The persistent world (data/locks.json "timeline_wall"): the cork board is on the wall every night.
## Before night three it is bare (trying it says so) and its strip light is off; on night three the
## paper goes up; from night four it is a record, read-only, of what was pinned (flag
## "timeline.pinned", written by Station.world_record at the end of night three).

const THREAD := "aurora"
const BOARD_SIZE := Vector2(2.2, 1.29)
const BOARD_RES := Vector2i(2048, 1200)
const BOARD_HEIGHT := 1.5
const WALL_Z := -0.448
const INK := Color(0.12, 0.11, 0.1)
const INK_SOFT := Color(0.22, 0.2, 0.18)
const STAMP_RED := Color(0.7, 0.12, 0.1)
## A card's words are read from the focus view, ~0.54 screen px per board px at 1280×720: a 30 px
## caption (~16 px on screen) and a 26 px stamp (they were 18–20 px of the narrow pixel font,
## ~9 px on screen: playtest 15/10). A card's caption is its own short line ("sig.<id>.card",
## without the "CAM-04:" the printout already shows), else the signal's short text.
const CARD := Vector2(262, 400)
const CARD_STEP := 282.0
const ROWS := {"tonight": 150.0, "other": 648.0}   # top of each row of cards
const CAPTION_FONT := 30
const STAMP_FONT := 26
## How long a card just pinned on stands out when the operator is at the wall to see it.
const FRESH_S := 3.0
const PRINT_SIZE := Vector2i(320, 240)
const CORK_T := 0.01        # the cork's thickness on the wall (the paper lies just over it)
## The focus view stands this far from the paper: the board fills the frame's width (at 1.45 m it
## took 72% of it, and the cards' words read ~9 px at 1280×720).
const FOCUS_DISTANCE := 1.2
## Leaning in (a click on the paper): the smallest print on it, a typed slip's source and the
## deductions under CHECK (24 px), stands Console.ZOOM_TEXT_PX tall at 720p (stamps read ~14 px).
const ZOOM_FONT := 24.0

var _mode: String = Locks.LOCKED   # the lock's state tonight: bare cork, live montage, or filed record
var _record: Dictionary = {}       # filed: {"cards": [clip info], "checked", "errors"}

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
## Cards pinned on since the operator last stood at the wall: each stands out (a red frame that
## fades) for FRESH_S of the time spent there, so a new one is seen where it went.
var _known: Dictionary = {}        # clip id -> true, every card the wall has shown
var _fresh: Dictionary = {}        # clip id -> seconds of highlight left
var _styles: Dictionary = {}       # clip id -> its card's StyleBoxFlat (this build)
var _primed: bool = false
var _focus_ms: int = 0             # when the operator last came to the wall (while cards are fresh)          # the first build (a new night, a loaded save) marks nothing new


func _build() -> void:
	var b := StationBuilder
	_mode = Sim.sim.locks.state("timeline_wall")
	if _mode == Locks.DONE:
		var kept: Variant = Sim.sim.world.flag("timeline.pinned")
		_record = kept if kept is Dictionary else {}
	add_blocker(Vector3(BOARD_SIZE.x - 0.1, 1.2, 0.1), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.05))
	add_interactable("console.timeline", Vector3(BOARD_SIZE.x, 1.1, 0.3), Vector3(0, BOARD_HEIGHT, WALL_Z + 0.15))
	# A cork board on battens, screwed to the wall; the butcher paper over it from night three; a
	# striplight over it, switched on once there is something to read.
	var batten := b.paint(Color(0.36, 0.26, 0.16), 0.6)
	for y in [BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.02, BOARD_HEIGHT - BOARD_SIZE.y * 0.5 - 0.02]:
		b.box(self, Vector3(BOARD_SIZE.x + 0.1, 0.04, 0.025), Vector3(0, y, WALL_Z + 0.0125), batten).set_meta("qa_attach", self)
	b.box(self, Vector3(BOARD_SIZE.x, BOARD_SIZE.y, CORK_T), Vector3(0, BOARD_HEIGHT, WALL_Z + CORK_T * 0.5), _cork()).set_meta("qa_attach", self)
	var lit := _mode != Locks.LOCKED
	if lit:
		_board = ScreenSurface.new(BOARD_SIZE, BOARD_RES)
		_board.paper = true
		_board.position = Vector3(0, BOARD_HEIGHT, WALL_Z + CORK_T + 0.002)
		add_child(_board)
		screens.append(_board)
	var tube := b.box(self, Vector3(1.2, 0.05, 0.07), Vector3(0, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.2, WALL_Z + 0.12),
		b.emissive(Color(1.0, 0.95, 0.85), 3.0) if lit else b.paint(Color(0.78, 0.77, 0.72), 0.35))
	tube.set_meta("qa_attach", self)
	var spot := SpotLight3D.new()
	spot.visible = lit
	spot.light_color = Color(1.0, 0.93, 0.8)
	spot.light_energy = 2.6
	spot.spot_range = 2.2
	spot.spot_angle = 62.0
	spot.shadow_enabled = true
	add_child(spot)
	spot.position = Vector3(0, BOARD_HEIGHT + BOARD_SIZE.y * 0.5 + 0.18, WALL_Z + 0.45)
	spot.look_at_from_position(spot.position, Vector3(0, BOARD_HEIGHT - 0.15, WALL_Z), Vector3.UP)
	focus.transform = Transform3D(Basis(), Vector3(0, BOARD_HEIGHT, WALL_Z + FOCUS_DISTANCE)).looking_at(Vector3(0, BOARD_HEIGHT, WALL_Z), Vector3.UP)
	if not lit:
		return
	_build_ui()
	if _mode == Locks.OPEN or (_record.get("cards", []) as Array).any(func(c: Variant) -> bool: return bool((c as Dictionary).get("photo", false))):
		_build_printer()
	focus_entered.connect(_board.live)
	focus_exited.connect(func() -> void: _board.bake.call_deferred())


## Old cork: speckled brown, matt, a little uneven.
static func _cork() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.09
	noise.seed = 49
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.27, 0.17, 0.09))
	ramp.set_color(1, Color(0.66, 0.5, 0.33))
	ramp.add_point(0.55, Color(0.5, 0.35, 0.21))
	tex.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.96
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(2.2, 2.2, 2.2)
	return mat


## Bare cork before night three: trying it says so (and does not take the view). Filed, from night
## four: it says so, then it can be read.
func _on_used(player: Node) -> void:
	if _mode != Locks.OPEN:
		var station := get_tree().get_first_node_in_group("station") as Station
		if station:
			station.try_lock("timeline_wall", to_global(Vector3(0, BOARD_HEIGHT, WALL_Z + 0.02)))
		if _mode == Locks.LOCKED:
			return
	super(player)


## What the wall leaves for the nights after tonight: the clips pinned on it, by string, with what
## each card shows ({} when nothing was pinned). Filed nights pass their record on unchanged.
static func record(sim: Simulation) -> Dictionary:
	if not sim.timeline.has_thread(THREAD):
		var kept: Variant = sim.world.flag("timeline.pinned")
		return kept if kept is Dictionary else {}
	var rows: Dictionary = sim.timeline.arrangement[THREAD]
	var cards: Array = []
	for row in ROWS:
		for id in rows[row]:
			cards.append(_clip_info(sim, str(id), str(row)))
	if cards.is_empty():
		return {}
	var last: Dictionary = sim.timeline.last_result.get(THREAD, {})
	return {"cards": cards, "checked": not last.is_empty(), "errors": int(last.get("errors", -1))}


## One card: its clip, string, and what it shows (a printed CAM-04 frame or a typed slip, the stamp).
static func _clip_info(sim: Simulation, id: String, row: String) -> Dictionary:
	var def := sim.signals.definition(id)
	return {"id": id, "row": row, "photo": str(def.get("source", "")) == "cam04",
		"src": str(sim.signals.sources.get(def.get("source", ""), {}).get("label_key", "")),
		"stamp": _stamp_text(sim, id)}


func _build_ui() -> void:
	_root = Control.new()
	_root.size = Vector2(BOARD_RES)
	_board.viewport.add_child(_root)
	var paper := ColorRect.new()   # butcher paper, a little yellowed
	paper.color = Color(0.83, 0.79, 0.68)
	paper.size = Vector2(BOARD_RES)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(paper)
	var catcher := Control.new()   # a click on bare paper leans in on it (or back out)
	catcher.size = Vector2(BOARD_RES)
	_root.add_child(catcher)
	_catch(catcher)
	var title := _ink(_root, tr("timeline.title"), 40, INK, Vector2(44, 20))
	title.add_theme_font_override("font", UiTheme.stencil())
	# The rule on the title's line, after it: the cards get the height.
	var rule := _ink(_root, tr("timeline.rule"), 26, STAMP_RED, Vector2(0, 31))
	rule.position.x = 44.0 + title.get_minimum_size().x + 48.0
	for row in ROWS:
		_ink(_root, tr("timeline.%s" % row), 28, INK_SOFT, Vector2(46, float(ROWS[row]) - 68.0)).add_theme_font_override("font", UiTheme.stencil())
	_strings = Control.new()
	_strings.size = Vector2(BOARD_RES)
	_strings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strings.draw.connect(_draw_strings)
	_root.add_child(_strings)
	_cards = Control.new()
	_cards.size = Vector2(BOARD_RES)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (its cards and buttons still take their clicks)
	_root.add_child(_cards)
	_empty = _ink(_root, tr("timeline.empty") if _mode == Locks.OPEN else "", 28, INK_SOFT, Vector2(60, 300))
	_result = _ink(_root, "", 30, STAMP_RED, Vector2(46, 1058))
	_deduced = _ink(_root, "", 24, INK, Vector2(46, 1096))
	_deduced.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deduced.size = Vector2(1540, 100)
	if _mode == Locks.OPEN:
		var check := _stamp(tr("timeline.check"), 30)
		check.position = Vector2(1640, 1060)
		check.pressed.connect(_check)
		_root.add_child(check)
	else:   # filed: a rubber stamp across the corner, and nothing to press
		var filed := _ink(_root, tr("locks.timeline_wall.stamp"), 64, STAMP_RED, Vector2(1580, 30))
		filed.add_theme_font_override("font", UiTheme.stencil())
		filed.rotation = deg_to_rad(-6.0)
		filed.modulate.a = 0.8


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
	if _mode == Locks.LOCKED:
		return
	var sim := Sim.sim
	var cards: Array = []
	var last: Dictionary = {}
	if _mode == Locks.DONE:
		cards = _record.get("cards", [])
	elif sim.timeline.has_thread(THREAD):
		var rows: Dictionary = sim.timeline.arrangement[THREAD]
		for row in ROWS:
			for id in rows[row]:
				cards.append(_clip_info(sim, str(id), str(row)))
		last = sim.timeline.last_result.get(THREAD, {})
	else:
		return
	for c in cards:
		var sid := str(c["id"])
		if bool(c["photo"]) and _print_vp and not _prints.has(sid) and not _queue.has(sid):
			_queue.append(sid)
	_print_next()
	_age_fresh(_delta)
	var sig := "%s|%s|%s|%s" % [cards, _prints.size(), last, sim.signals.discovered_ids().size()]
	if sig == _signature:
		return
	_signature = sig
	_rebuild(cards)
	if not focused:
		_board.bake.call_deferred()


func _rebuild(cards: Array) -> void:
	for c in _cards.get_children():
		c.queue_free()
	_pins.clear()
	_styles.clear()
	for c in cards:
		var cid := str(c["id"])
		if not _known.has(cid) and _primed:
			_fresh[cid] = FRESH_S
		_known[cid] = true
	_primed = true
	var counts := {"tonight": 0, "other": 0}
	for c in cards:
		counts[str(c["row"])] = int(counts[str(c["row"])]) + 1
	var placed := {"tonight": 0, "other": 0}
	for c in cards:
		var row := str(c["row"])
		# Eight clips on one string would run off the paper: the cards of that string shrink a little,
		# never overlapping (overlapped, a card hid its neighbour's stamp and → button).
		var k := minf(1.0, (BOARD_RES.x - 80.0) / (float(counts[row]) * CARD_STEP))
		var i := int(placed[row])
		_card(c, Vector2(40.0 + i * CARD_STEP * k - CARD.x * (1.0 - k) * 0.5, float(ROWS[row])), k)
		placed[row] = i + 1
	_empty.visible = cards.is_empty()
	_strings.queue_redraw()
	if _mode == Locks.DONE and bool(_record.get("checked", false)):   # the last check, as it was stamped
		var errors := int(_record.get("errors", -1))
		_result.text = tr("timeline.holds") if errors == 0 else tr("timeline.errors") % errors


func _card(info: Dictionary, pos: Vector2, k: float = 1.0) -> void:
	var id := str(info["id"])
	var photo := bool(info["photo"])
	var card := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.94, 0.9)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(3, 5)
	card.add_theme_stylebox_override("panel", style)
	_styles[id] = style
	_paint_fresh(id)
	card.position = pos
	card.size = CARD
	card.pivot_offset = Vector2(CARD.x * 0.5, 0)
	card.scale = Vector2(k, k)
	card.rotation = deg_to_rad(float(absi(hash(id)) % 5) - 2.0)
	_cards.add_child(card)
	_catch(card)
	_pins.append(pos + Vector2(CARD.x * 0.5, 2))
	# The picture: the printed frame, or a typed slip for radio and relay entries.
	if photo:
		if _prints.get(id) != null:
			var img := TextureRect.new()
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # before the size: else the picture's own size wins
			img.stretch_mode = TextureRect.STRETCH_SCALE
			img.texture = _prints[id]
			img.position = Vector2(21, 12)
			img.size = Vector2(220, 165)
			var m := ShaderMaterial.new()
			m.shader = _print_shader
			img.material = m
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(img)
		else:
			var wait := ColorRect.new()
			wait.color = Color(0.3, 0.29, 0.27)
			wait.position = Vector2(21, 12)
			wait.size = Vector2(220, 165)
			wait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(wait)
	else:   # a typed slip: where it came from, in the picture's place; what it says goes below
		var slip := _ink(card, tr(str(info["src"])), 24, INK_SOFT, Vector2(16, 16))
		slip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the size, so the text wraps to it
		slip.custom_minimum_size = Vector2(230, 0)
		slip.size = Vector2(230, 160)
		slip.clip_text = true
	var head := _ink(card, id, 36, INK, Vector2(12, 176))
	head.add_theme_font_override("font", UiTheme.stencil())
	_ink(card, str(info["stamp"]), STAMP_FONT, STAMP_RED, Vector2(76, 184))
	var text := _ink(card, card_caption(id), CAPTION_FONT, INK, Vector2(12, 220))
	text.add_theme_font_override("font", UiTheme.sans())
	text.add_theme_constant_override("line_spacing", -4)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.clip_text = true
	text.size = Vector2(240, 128)
	if _mode != Locks.OPEN:
		return   # filed: pinned where it was left, nothing to move
	for spec in [["←", -1, false, 12.0], ["↕", 0, true, 99.0], ["→", 1, false, 186.0]]:   # glyphs the mono font has
		var btn := _stamp(spec[0], 26)
		btn.add_theme_font_override("font", load("res://assets/fonts/IBMPlexMono-SemiBold.ttf"))
		btn.position = Vector2(spec[3], 350)
		btn.custom_minimum_size = Vector2(64, 42)
		var step: int = spec[1]
		var swap: bool = spec[2]
		btn.pressed.connect(func() -> void:
			Sim.intent({"type": "timeline.move", "thread": THREAD, "clip": id, "step": step, "swap": swap})
			AudioDirector.play_sfx("button", -12.0, 1.3 if swap else 1.0))
		card.add_child(btn)


## What the HUD keeps off at the wall: tonight's string, where a new card comes in (a note there
## sat on the very card it announced), and, for a while after a check, its result (a subtitle hid
## "Does not hold" and the call that came in during the check: inspection 15/10).
const RESULT_READ_S := 15.0
var _result_at_ms: int = -1000000
func hud_keep_clear() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not focused or _board == null:
		return out
	var right := 40.0
	for c in _cards.get_children():
		var card := c as Control
		if card and not card.is_queued_for_deletion() and card.position.y < ROWS["other"] - 10.0:
			right = maxf(right, card.position.x + CARD.x * (1.0 + card.scale.x) * 0.5)
	if right > 40.0:
		out.append(_board_rect_on_hud(Rect2(40, ROWS["tonight"] - 10.0, right - 40.0, CARD.y + 20.0)))
	if Time.get_ticks_msec() - _result_at_ms < RESULT_READ_S * 1000.0:
		out.append(_board_rect_on_hud(Rect2(40, _result.position.y - 6.0, BOARD_RES.x - 80.0, BOARD_RES.y - _result.position.y)))
	return out


## A rect of the paper (board pixels) on the HUD.
func _board_rect_on_hud(r: Rect2) -> Rect2:
	return screen_rect_on_hud(_board, r)


## The highlight runs only while the operator is at the wall (a card that came in while he was at
## the radio stands out when he comes back); the board is live then, so the fade is drawn.
func _age_fresh(delta: float) -> void:
	if _fresh.is_empty() or not focused:
		_focus_ms = Time.get_ticks_msec()
		return
	if Time.get_ticks_msec() - _focus_ms < Player.FOCUS_TIME * 1000.0:
		return   # the view is still gliding to the wall: the time starts once it is there
	for id in _fresh.keys():
		_fresh[id] = float(_fresh[id]) - delta
		if float(_fresh[id]) <= 0.0:
			_fresh.erase(id)
		_paint_fresh(str(id))


func _paint_fresh(id: String) -> void:
	var style := _styles.get(id) as StyleBoxFlat
	if style == null:
		return
	var k := clampf(float(_fresh.get(id, 0.0)) / FRESH_S, 0.0, 1.0)
	k = minf(1.0, k * 2.0)   # full for the first half, then fades
	style.set_border_width_all(roundi(8.0 * ceilf(k)))
	style.border_color = Color(STAMP_RED, k)


## The words under a card's picture: its own card line if the data has one, else its short text.
static func card_caption(id: String) -> String:
	var key := "sig.%s.card" % id
	var own := TranslationServer.translate(key)
	return own if own != key else TranslationServer.translate("sig.%s.short" % id)


## What the clip's own stamp says (day and time), as it was printed.
static func _stamp_text(sim: Simulation, id: String) -> String:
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
	zoom_follow(_board, Vector2(BOARD_RES.x * 0.5, _result.position.y), ZOOM_FONT)   # where the answer is written
	if result.get("holds", false):
		_result.text = tr("timeline.holds")
		AudioDirector.play_sfx("beep", -6.0, 1.3)
	else:
		_result.text = tr("timeline.errors") % int(result.get("errors", 0))
		AudioDirector.play_sfx("button", -10.0, 0.7)
	var lines: Array[String] = []
	if str(result.get("call", "")) != "":   # the tapes ran over a call: the radio is still ringing
		lines.append(tr("timeline.call_%s" % result["call"]))
	for id in result.get("deductions", []):
		lines.append(tr("timeline.deduced") % tr("sig.%s.short" % id))
	_deduced.text = "\n".join(lines)
	_result_at_ms = Time.get_ticks_msec()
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

## A press on `control` that no button took: lean in on that spot of the paper, or back out.
func _catch(control: Control) -> void:
	control.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			paper_click(_board, control.get_global_transform() * press.position, ZOOM_FONT))


func controls_hint() -> String:
	return zoom_hint()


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
