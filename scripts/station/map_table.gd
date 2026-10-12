class_name MapTable
extends Console
## The vector map table (MISSION_01 §3, TECH_DESIGN §8). It shows the OFFICIAL map (S05, revised
## 2048: walkway closed, yard gate open, tunnel dry), the camera positions, the routes with
## Mara's walking times, and her last reported position — not a GPS dot.

var _view: MapView


func _build() -> void:
	power_load = "board"
	var b := StationBuilder
	var steel := b.paint(Color(0.28, 0.32, 0.3), 0.6, 0.3)
	b.box(self, Vector3(1.5, 0.85, 1.0), Vector3(0, 0.425, 0), steel)
	add_blocker(Vector3(1.5, 0.95, 1.0), Vector3(0, 0.475, 0))
	add_interactable("console.map", Vector3(1.5, 0.4, 1.0), Vector3(0, 1.0, 0))
	var t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-70.0)), Vector3(0, 0.98, 0.02))
	add_screen(Vector2(1.36, 0.88), t, Vector2i(1088, 704))
	var frame := b.box(self, Vector3(1.46, 0.98, 0.06), Vector3.ZERO, steel)
	frame.transform = t.translated_local(Vector3(0, 0, -0.035))
	focus.transform = Transform3D(Basis(), Vector3(0, 1.72, 0.78)).looking_at(Vector3(0, 0.95, -0.05), Vector3.UP)
	var root := UiTheme.screen_root(screens[0].viewport)
	_view = MapView.new()
	_view.size = Vector2(1088, 704)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_view)


func on_focus_entered() -> void:
	super.on_focus_entered()
	if Sim.sim.is_available("S05"):
		Sim.intent({"type": "signal.observe", "id": "S05"})


func _refresh(_delta: float) -> void:
	_view.queue_redraw()


class MapView:
	extends Control
	## Draws the area map in phosphor vectors. Coordinates are map units (0..1088 × 0..704).

	const ROUTES := ["deck", "walkway", "tunnel", "long"]
	const PATHS := {
		"deck": [Vector2(765, 360), Vector2(380, 360), Vector2(250, 410)],
		"walkway": [Vector2(765, 345), Vector2(720, 330), Vector2(380, 330), Vector2(250, 410)],
		"tunnel": [Vector2(780, 380), Vector2(780, 560), Vector2(270, 560)],
		"long": [Vector2(800, 330), Vector2(880, 260), Vector2(880, 200), Vector2(800, 120), Vector2(300, 120), Vector2(250, 300)],
	}
	var selected: String = ""

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = event.position
			if pos.x < 460 and pos.y > 78 and pos.y < 78 + 30 * ROUTES.size():
				var i := int((pos.y - 78) / 30.0)
				var r: String = ROUTES[clampi(i, 0, ROUTES.size() - 1)]
				selected = "" if selected == r else r
				AudioDirector.play_sfx("button", -12.0)
				queue_redraw()

	const C := UiTheme.PHOSPHOR
	const DIM := UiTheme.PHOSPHOR_DIM
	const AMBER := UiTheme.AMBER

	func _draw() -> void:
		var sim := Sim.sim
		var font := UiTheme.mono()
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		draw_string(font, Vector2(20, 34), tr("map.title"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, DIM)
		# Canal (vertical band) and banks.
		draw_rect(Rect2(500, 50, 90, 640), Color(0.05, 0.12, 0.08))
		draw_line(Vector2(500, 50), Vector2(500, 690), C, 2.0)
		draw_line(Vector2(590, 50), Vector2(590, 690), C, 2.0)
		draw_string(font, Vector2(470, 690), tr("map.canal"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, DIM)
		# Rail bridge (north), road deck and walkway (middle), tunnel (dashed, south).
		draw_line(Vector2(300, 120), Vector2(800, 120), C, 4.0)
		draw_string(font, Vector2(610, 108), tr("map.rail_bridge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_line(Vector2(380, 360), Vector2(720, 360), C, 6.0)
		draw_string(font, Vector2(600, 392), tr("map.deck"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_line(Vector2(380, 330), Vector2(720, 330), AMBER, 2.0)
		draw_string(font, Vector2(600, 322), tr("map.walkway_closed"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)
		_dashed(Vector2(240, 560), Vector2(780, 560), C)
		draw_string(font, Vector2(600, 590), tr("map.tunnel_dry"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)
		# East bank: bridgehead, yard, street. West bank: Linha Norte, RK-7.
		draw_rect(Rect2(730, 330, 70, 50), C, false, 2.0)
		draw_string(font, Vector2(812, 362), tr("map.bridgehead"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_rect(Rect2(760, 130, 250, 130), C, false, 2.0)
		draw_string(font, Vector2(772, 160), tr("map.yard"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_string(font, Vector2(772, 250), tr("map.yard_gate_open"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)
		draw_line(Vector2(800, 330), Vector2(860, 260), C, 2.0)
		draw_rect(Rect2(150, 300, 200, 110), C, false, 2.0)
		draw_string(font, Vector2(160, 330), tr("map.linha_norte"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C)
		draw_rect(Rect2(150, 520, 120, 80), C, false, 2.0)
		draw_string(font, Vector2(160, 552), "RK-7", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C)
		draw_line(Vector2(250, 410), Vector2(210, 520), DIM, 2.0)
		draw_line(Vector2(300, 120), Vector2(250, 300), C, 2.0)
		# Cameras.
		for cam in [["CAM-01", Vector2(760, 395)], ["CAM-02", Vector2(990, 275)], ["CAM-03", Vector2(330, 425)]]:
			draw_circle(cam[1], 7.0, C)
			draw_string(font, cam[1] + Vector2(12, 8), cam[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C)
		# Route times (Mara on foot, from the route data).
		var y := 70.0
		draw_string(font, Vector2(20, y), tr("map.routes"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, DIM)
		for r in ROUTES:
			y += 30.0
			var color := AMBER if r == selected else C
			draw_string(font, Vector2(20, y), "%s %s ~%d min" % ["▶" if r == selected else "·", tr("route.%s" % r), _route_minutes(sim, r)], HORIZONTAL_ALIGNMENT_LEFT, 440, 21, color)
		if selected != "":
			var pts: Array = PATHS[selected]
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], AMBER, 5.0)
			draw_multiline_string(font, Vector2(20, y + 34), tr("map.req.%s" % selected), HORIZONTAL_ALIGNMENT_LEFT, 440, 19, -1, AMBER)
		else:
			draw_string(font, Vector2(20, y + 34), tr("map.click_hint"), HORIZONTAL_ALIGNMENT_LEFT, 440, 19, DIM)
		# Mara's last reported position.
		if sim.world.is_flag("mara.contacted"):
			var p := _mara_point(sim)
			var blink := fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.4
			if blink:
				draw_circle(p, 9.0, AMBER)
			draw_string(font, p + Vector2(14, -10), tr("map.mara_last"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER)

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

	func _mara_point(sim: Simulation) -> Vector2:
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
