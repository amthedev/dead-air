class_name MapTable
extends Console
## The map table (MISSION_01 §3, TECH_DESIGN §8): the OFFICIAL map (S05, revised 2048: walkway
## closed, yard gate open, tunnel dry) printed on paper and spread on a steel desk under a lamp
## (Allan: equipment should not all be panels). The camera positions are printed on it; the routes
## with Hellem's walking times are in the margin, and the one being discussed is gone over in red
## grease pencil; her last reported position is a red pin — not a GPS dot.

const DESK := Vector3(0.7, 1.0, 0.85)    # the CC0 steel desk, narrowed to fit the radio room
const TOP_Y := 0.79                      # its top
const MAP_SIZE := Vector2(1.1, 0.712)
const MAP_RES := Vector2i(1632, 1056)

var _view: MapView
var _map: ScreenSurface
var _baked_sig: String = ""


func _build() -> void:
	power_load = ""   # paper: readable without power (the lamp is on the station lights)
	var desk := Kit.place(self, "metal_office_desk", Vector3.ZERO, 0.0)
	desk.scale = DESK
	add_blocker(Vector3(1.42, 0.8, 0.82), Vector3(0, 0.4, 0.0))
	add_interactable("console.map", Vector3(1.3, 0.3, 0.8), Vector3(0, 0.95, 0.0))
	# The map, flat on the desk and a little askew; north (its top) towards the radio desk (−Z).
	_map = ScreenSurface.new(MAP_SIZE, MAP_RES)
	_map.paper = true
	_map.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-2.0)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0)), Vector3(0.02, TOP_Y + 0.0025, -0.03))
	add_child(_map)
	screens.append(_map)
	# Desk things: a lamp bent over the map, notepads, a mug, a ruler and a grease pencil.
	# Clamp lamp gripping the desk's left edge, clear of the map (its clamp is at the model's
	# origin with the jaw's spine 4 cm behind; the shade hangs 0.16–0.3 m out towards the model's
	# −Z), turned so the shade leans in over the map and lights its middle.
	var lamp := Kit.scene("desk_lamp_arm_01").instantiate() as Node3D
	add_child(lamp)
	var edge_x := -DESK.x * 2.0 * 0.5
	var clamp := Vector3(edge_x + 0.035, TOP_Y, -0.16)
	var aim := Vector3(0.05, TOP_Y, -0.02)            # the middle of the map
	var to_map := (aim - clamp) * Vector3(1, 0, 1)
	lamp.position = clamp
	lamp.rotation.y = atan2(-to_map.x, -to_map.z)     # model −Z towards the map
	for mi in lamp.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa_attach", desk)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.85, 0.62)
	spot.light_energy = 3.2
	spot.spot_range = 1.2      # the desk only: a longer reach put a coarse shadow on the floor
	spot.spot_angle = 42.0
	spot.shadow_enabled = true
	add_child(spot)
	spot.position = clamp + lamp.basis * Vector3(-0.026, 0.69, -0.17)   # inside the shade
	spot.look_at_from_position(spot.position, aim, Vector3.UP)
	var b := StationBuilder
	var mug := b.cylinder(self, 0.04, 0.09, Vector3(0.6, TOP_Y + 0.045, -0.28), Vector3.ZERO, b.paint(Color(0.82, 0.83, 0.78), 0.35, 0.1))
	mug.set_meta("qa_attach", desk)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.043
	rim.mesh = ring
	rim.material_override = b.paint(Color(0.1, 0.16, 0.3), 0.4, 0.2)
	rim.position = Vector3(0.6, TOP_Y + 0.09, -0.28)
	rim.set_meta("qa_attach", desk)
	add_child(rim)
	var coffee := b.cylinder(self, 0.036, 0.002, Vector3(0.6, TOP_Y + 0.0815, -0.28), Vector3.ZERO, b.paint(Color(0.12, 0.07, 0.04), 0.15))
	coffee.set_meta("qa_attach", desk)
	var ruler := b.box(self, Vector3(0.3, 0.003, 0.032), Vector3(0.38, TOP_Y + 0.0045, 0.3), b.paint(Color(0.78, 0.7, 0.45), 0.6))
	ruler.rotation_degrees.y = 18.0
	ruler.set_meta("qa_attach", desk)
	var pencil := b.cylinder(self, 0.005, 0.15, Vector3(-0.38, TOP_Y + 0.008, 0.28), Vector3(0, 0, 90), b.paint(Color(0.7, 0.1, 0.08), 0.5))
	pencil.rotation_degrees.y = -25.0
	pencil.set_meta("qa_attach", desk)
	focus.transform = Transform3D(Basis(), Vector3(0.02, TOP_Y + 0.72, 0.5)).looking_at(Vector3(0.02, TOP_Y, -0.05), Vector3.UP)
	var root := Control.new()
	root.size = Vector2(MAP_RES)
	_map.viewport.add_child(root)
	_view = MapView.new()
	_view.size = Vector2(MAP_RES)
	_view.scale_to = Vector2(MAP_RES) / Vector2(1088, 704)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_view)
	focus_entered.connect(_map.live)
	focus_exited.connect(func() -> void: _map.bake.call_deferred())


func on_focus_entered() -> void:
	super.on_focus_entered()
	if Sim.sim.is_available("S05") and not Sim.sim.signals.is_discovered("S05"):
		Sim.intent({"type": "signal.observe", "id": "S05"})


func _refresh(_delta: float) -> void:
	_view.queue_redraw()
	# Out of focus the paper is a baked (mipmapped) picture: redo it when what is drawn changes.
	if not focused:
		var sig := "%s|%s|%s" % [_view.selected, MapView.mara_point(Sim.sim), Sim.sim.world.is_flag("mara.contacted")]
		if sig != _baked_sig:
			_baked_sig = sig
			_map.bake.call_deferred()


class MapView:
	extends Control
	## Draws the printed area map. Coordinates are map units (0..1088 × 0..704), scaled to the
	## paper's resolution by `scale_to`.

	const ROUTES := ["deck", "walkway", "tunnel", "long"]
	const PATHS := {
		"deck": [Vector2(765, 360), Vector2(380, 360), Vector2(250, 410)],
		"walkway": [Vector2(765, 345), Vector2(720, 330), Vector2(380, 330), Vector2(250, 410)],
		"tunnel": [Vector2(780, 380), Vector2(780, 560), Vector2(270, 560)],
		"long": [Vector2(800, 330), Vector2(880, 260), Vector2(880, 200), Vector2(800, 120), Vector2(300, 120), Vector2(250, 300)],
	}
	var selected: String = ""
	var scale_to: Vector2 = Vector2.ONE

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = event.position / scale_to
			if pos.x < 466 and pos.y > 82 and pos.y < 82 + 28 * ROUTES.size():
				var i := int((pos.y - 82) / 28.0)
				var r: String = ROUTES[clampi(i, 0, ROUTES.size() - 1)]
				selected = "" if selected == r else r
				AudioDirector.play_sfx("button", -12.0)
				queue_redraw()

	const C := Color(0.13, 0.17, 0.28)        # printed ink (dark blue-black)
	const DIM := Color(0.38, 0.39, 0.4)       # light print
	const AMBER := Color(0.74, 0.12, 0.09)    # the operator's red grease pencil
	const PAPER := Color(0.9, 0.88, 0.8)

	func _draw() -> void:
		var sim := Sim.sim
		var font: Font = load("res://assets/fonts/IBMPlexMono-Regular.ttf")
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_set_transform(Vector2.ZERO, 0.0, scale_to)
		# Folds: the map was kept folded in three and in half.
		for x in [363.0, 726.0]:
			draw_line(Vector2(x, 0), Vector2(x, 704), Color(0, 0, 0, 0.07), 3.0)
			draw_line(Vector2(x + 2, 0), Vector2(x + 2, 704), Color(1, 1, 1, 0.12), 1.5)
		draw_line(Vector2(0, 352), Vector2(1088, 352), Color(0, 0, 0, 0.07), 3.0)
		draw_rect(Rect2(8, 8, 1072, 688), C, false, 2.0)
		draw_string(font, Vector2(20, 34), tr("map.title"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C)
		# Canal (vertical band) and banks.
		draw_rect(Rect2(500, 50, 90, 640), Color(0.66, 0.76, 0.82))
		draw_line(Vector2(500, 50), Vector2(500, 690), C, 2.0)
		draw_line(Vector2(590, 50), Vector2(590, 690), C, 2.0)
		draw_string(font, Vector2(470, 690), tr("map.canal"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, DIM)
		# Rail bridge (north), road deck and walkway (middle), tunnel (dashed, south).
		draw_line(Vector2(300, 120), Vector2(800, 120), C, 4.0)
		draw_string(font, Vector2(610, 108), tr("map.rail_bridge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_line(Vector2(380, 360), Vector2(720, 360), C, 6.0)
		_knockout(font, Vector2(385, 392), tr("map.deck"), 22, C)   # west of the canal: east of it, CAM-01
		draw_line(Vector2(380, 330), Vector2(720, 330), AMBER, 2.0)
		_knockout(font, Vector2(385, 318), tr("map.walkway_closed"), 20, AMBER)   # east of the canal the yard road crossed it
		_dashed(Vector2(240, 560), Vector2(780, 560), C)
		draw_string(font, Vector2(600, 590), tr("map.tunnel_dry"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)
		# East bank: bridgehead, yard, street. West bank: Linha Norte, RK-7.
		draw_rect(Rect2(730, 330, 70, 50), C, false, 2.0)
		draw_string(font, Vector2(812, 380), tr("map.bridgehead"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_rect(Rect2(760, 130, 250, 130), C, false, 2.0)
		draw_string(font, Vector2(772, 160), tr("map.yard"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_string(font, Vector2(772, 250), tr("map.yard_gate_open"), HORIZONTAL_ALIGNMENT_LEFT, 232, 18, AMBER)   # inside the yard's box
		draw_line(Vector2(800, 330), Vector2(860, 260), C, 2.0)
		draw_rect(Rect2(150, 300, 200, 110), C, false, 2.0)
		draw_string(font, Vector2(160, 398), tr("map.linha_norte"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)   # low in its box: the opened route card covers its top
		draw_rect(Rect2(150, 520, 120, 80), C, false, 2.0)
		draw_string(font, Vector2(160, 552), "RK-7", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C)
		draw_line(Vector2(250, 410), Vector2(210, 520), DIM, 2.0)
		draw_line(Vector2(300, 120), Vector2(250, 300), C, 2.0)
		# Cameras.
		for cam in [["CAM-01", Vector2(760, 395), Vector2(-26, 32)], ["CAM-02", Vector2(990, 275), Vector2(12, 8)], ["CAM-03", Vector2(330, 425), Vector2(12, 8)]]:
			draw_circle(cam[1], 7.0, C)
			draw_string(font, cam[1] + cam[2], cam[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C)
		# Route times (Hellem on foot, from the route data), on an index card taped over the map's
		# west corner; the route being discussed is gone over in red pencil (drawn just above).
		if selected != "":   # gone over in red pencil: under the index card taped on top, not across its text
			var pts: Array = PATHS[selected]
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], Color(AMBER, 0.85), 6.0)
		var lines := 7 if selected != "" else 4
		var card := Rect2(14, 46, 452, 136 + lines * 24)
		draw_rect(Rect2(card.position + Vector2(3, 4), card.size), Color(0, 0, 0, 0.18))
		draw_rect(card, Color(0.97, 0.95, 0.88))
		draw_line(card.position + Vector2(0, 40), card.position + Vector2(card.size.x, 40), Color(0.8, 0.3, 0.25, 0.6), 2.0)
		for k in [Vector2(-10, -8), Vector2(card.size.x - 50, -8)]:
			draw_rect(Rect2(card.position + k, Vector2(60, 20)), Color(0.92, 0.86, 0.62, 0.8))
		var y := 74.0
		draw_string(font, Vector2(26, y), tr("map.routes"), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, DIM)
		var to_eco := sim.seconds_to_eco() / 60.0
		for r in ROUTES:
			y += 28.0
			var color := AMBER if r == selected else C
			# Leaving now: the route as it would take tonight, and when she would be in (red past the Eco).
			var minutes := sim.mara.route_minutes(r, sim) if sim.mara.has_routes() else float(_route_minutes(sim, r))
			var late := minutes > to_eco
			draw_string(font, Vector2(26, y), "%s %s" % ["▶" if r == selected else "·", tr("map.r.%s" % r)], HORIZONTAL_ALIGNMENT_LEFT, 230, 20, color)
			draw_string(font, Vector2(250, y), "%d min" % int(round(minutes)), HORIZONTAL_ALIGNMENT_RIGHT, 100, 20, color)
			draw_string(font, Vector2(362, y), "→ %s" % MissionClock.format(sim.clock.time_s + minutes * 60.0), HORIZONTAL_ALIGNMENT_LEFT, 100, 20, Color(0.8, 0.2, 0.15) if late else DIM)
		y += 28.0
		draw_string(font, Vector2(26, y), tr("map.eco") % [MissionClock.format(sim.clock.time_s + to_eco * 60.0), int(ceil(to_eco))], HORIZONTAL_ALIGNMENT_LEFT, 430, 19, Color(0.8, 0.2, 0.15))
		if selected != "":
			draw_multiline_string(font, Vector2(26, y + 30), tr("map.req.%s" % selected), HORIZONTAL_ALIGNMENT_LEFT, 430, 18, -1, AMBER)
		else:
			draw_multiline_string(font, Vector2(26, y + 30), tr("map.click_hint"), HORIZONTAL_ALIGNMENT_LEFT, 430, 18, -1, DIM)
		# Mara's last reported position.
		if sim.world.is_flag("mara.contacted"):
			var p := mara_point(sim)
			draw_circle(p + Vector2(3, 4), 10.0, Color(0, 0, 0, 0.3))
			draw_circle(p, 10.0, AMBER)
			draw_circle(p + Vector2(-3, -3), 3.0, Color(1, 0.75, 0.7))
			draw_string(font, Vector2(maxf(p.x + 16.0, 806.0), p.y - 10.0), tr("map.mara_last"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)   # right of the bridgehead box's edge
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## A label printed over the canal: the water is knocked out behind it, as on a printed map, so the
	## banks do not run through the letters.
	func _knockout(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
		var box := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_rect(Rect2(at + Vector2(-4, -font.get_ascent(font_size) - 1), box + Vector2(8, 2)), PAPER)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func _dashed(a: Vector2, b: Vector2, color: Color) -> void:
		var n := int(a.distance_to(b) / 20.0)
		for i in n:
			if i % 2 == 0:
				draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), color, 2.0)

	var _minutes: Dictionary = {}

	func _route_minutes(sim: Simulation, route: String) -> int:
		if _minutes.is_empty():
			var routes: Dictionary = MissionData.load_mission(sim.mission_id).routes["routes"]
			for r in routes:
				var total := 0.0
				for seg in routes[r]["segments"]:
					total += float(seg.get("minutes", 0.0))
				_minutes[r] = int(round(total))
		return int(_minutes.get(route, 0))

	static func mara_point(sim: Simulation) -> Vector2:
		if sim.mara.state != MaraAgent.EN_ROUTE:
			return Vector2(765, 355) if sim.mara.state != MaraAgent.ARRIVED else Vector2(210, 560)
		match sim.mara.route_id:
			"walkway":
				return Vector2(720 - 340.0 * minf(1.0, sim.mara.segment_index / 2.0), 330)
			"deck", "after_collapse":
				return Vector2(720 - 340.0 * minf(1.0, sim.mara.segment_index / 2.0), 360)
			"tunnel":
				return Vector2(780 - 520.0 * minf(1.0, sim.mara.segment_index / 1.5), 560)
			"long":
				var pts := [Vector2(800, 330), Vector2(880, 200), Vector2(700, 120), Vector2(300, 120), Vector2(250, 300)]
				return pts[mini(sim.mara.segment_index, pts.size() - 1)]
		return Vector2(765, 355)
