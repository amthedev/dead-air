class_name SensorPanel
extends Console
## Bridge sensors (MISSION_01 §5) on a two-pen strip chart recorder on a wall shelf (Allan: the
## equipment should not all be screens). The paper creeps left under the pens: red draws VS-N1,
## the vibration on pier P2 (noise while the tunnel pump runs), blue draws SG-N2 on the walkway
## (2 U, 4 min warm-up); the printer stamps each reading in the margin, and the two little meters
## show the same values. Two seconds of watching record what is readable. The model's own
## nameplate is covered with the station's plate; the printed-out chart trails off the shelf.

const MODEL := preload("res://assets/models/station/chart_recorder.glb")
const SHELF_Y := 1.02
const WALL_Z := -0.118                # the radio room's east wall face (x = 3.9), console space
const PAPER_RES := Vector2i(1155, 648)

var _chart: ChartPaper
var _read_timer: float = 0.0
var _dials: Array[Gauge] = []
var _paper: ScreenSurface


func _build() -> void:
	power_load = "board"
	var b := StationBuilder
	# A steel shelf on two brackets, screwed to the wall.
	var steel := b.paint(Color(0.3, 0.32, 0.33), 0.5, 0.6)
	b.box(self, Vector3(0.66, 0.03, 0.6), Vector3(0, SHELF_Y - 0.015, WALL_Z + 0.3), steel, true).set_meta("qa_attach", self)
	for x in [-0.27, 0.27]:
		var arm := b.box(self, Vector3(0.025, 0.24, 0.025), Vector3(x, SHELF_Y - 0.15, WALL_Z + 0.0125), steel)
		arm.set_meta("qa_attach", self)
		var brace := b.box(self, Vector3(0.025, 0.025, 0.42), Vector3(x, SHELF_Y - 0.15, WALL_Z + 0.2), steel)
		brace.rotation_degrees.x = -32.0
		brace.position = Vector3(x, SHELF_Y - 0.13, WALL_Z + 0.18)
		brace.set_meta("qa_attach", self)
	var model := instance_model(MODEL)
	align_model(model, WALL_Z + 0.03, SHELF_Y)
	add_interactable("console.sensors", Vector3(0.55, 0.55, 0.35), Vector3(0, SHELF_Y + 0.28, 0.35))
	# The live chart sits on the paper in the window; the meters get live needles.
	var screen := add_fitted_screen(model, "paper", PAPER_RES, false, false, true)
	_paper = screen
	_dials.append(add_fitted_gauge(model, "meter_1", Gauge.Style.VU))
	_dials.append(add_fitted_gauge(model, "meter_2", Gauge.Style.VU))
	_nameplate(model)
	_paper_trail(model)
	focus.transform = Transform3D(Basis(), screen.position + screen.transform.basis.z * 0.42 + Vector3(0, -0.04, 0)).looking_at(screen.position + Vector3(0, -0.05, 0), Vector3.UP)
	_chart = ChartPaper.new()
	_chart.size = Vector2(PAPER_RES)
	screen.viewport.add_child(_chart)


## The station's plate over the maker's name: "RK-7 · REGISTRADOR R3".
func _nameplate(model: Node3D) -> void:
	var xf := fit_transform(model, "nameplate")
	var fit := fit_data(source_of(model), "nameplate")
	var size := Vector2(float(fit["size"][0]), float(fit["size"][1]))
	var plate := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(size.x * 1.04, size.y * 1.35, 0.0015)
	plate.mesh = quad
	plate.material_override = StationBuilder.paint(Color(0.16, 0.17, 0.17), 0.45, 0.7)
	plate.transform = xf.translated_local(Vector3(0, 0, 0.0008))
	add_child(plate)
	var text := Label3D.new()
	text.text = tr("sensors.plate")
	text.font = load("res://assets/fonts/IBMPlexMono-SemiBold.ttf")
	text.font_size = 48
	text.pixel_size = size.y * 0.62 / 48.0
	text.modulate = Color(0.86, 0.84, 0.76)
	text.outline_size = 0
	text.transform = xf.translated_local(Vector3(0, 0, 0.0018))
	add_child(text)


## The printed chart coming out of the slot, over the shelf's edge and down towards the floor.
func _paper_trail(model: Node3D) -> void:
	var plate := fit_transform(model, "nameplate")
	var slot := plate.origin + Vector3(0.09, -0.03, 0.012)
	var front := WALL_Z + 0.6
	var points: Array[Vector3] = [slot, slot + Vector3(0, -0.035, 0.012)]
	points.append(Vector3(slot.x, SHELF_Y + 0.004, slot.z + 0.05))
	points.append(Vector3(slot.x, SHELF_Y + 0.004, front - 0.02))
	points.append(Vector3(slot.x + 0.01, SHELF_Y - 0.03, front + 0.03))
	for i in 5:
		var t := (i + 1) / 5.0
		points.append(Vector3(slot.x + 0.02 * t, SHELF_Y - 0.03 - 0.62 * t, front + 0.03 + 0.06 * sin(t * PI)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.105
	var along := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var c := points[i + 1]
		var u0 := along
		along += a.distance_to(c)
		for tri in [[Vector3(-half, 0, 0), u0, 0.0], [Vector3(half, 0, 0), u0, 1.0], [Vector3(half, 0, 0), along, 1.0],
				[Vector3(-half, 0, 0), u0, 0.0], [Vector3(half, 0, 0), along, 1.0], [Vector3(-half, 0, 0), along, 0.0]]:
			var base: Vector3 = a if float(tri[1]) == u0 else c
			st.set_uv(Vector2(float(tri[2]), float(tri[1]) / 0.25))
			st.add_vertex(base + tri[0])
	st.generate_normals()
	var strip := MeshInstance3D.new()
	strip.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ChartPaper.trail_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	strip.material_override = mat
	strip.set_meta("qa_attach", self)
	add_child(strip)


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var t := Time.get_ticks_msec() / 1000.0
	var pump := sim.power.is_powered("pump")
	var link := not sim.eco_active and sim.power.is_powered("board")
	# Channel 1: VS-N1 in mm/s (0..6 across the band; limit 2.5).
	var vs := 0.0
	var vs_note := ""
	if not link:
		vs_note = tr("sensors.no_link")
	elif pump:
		vs = 3.0 + randf_range(-2.6, 2.6)
		vs_note = tr("sensors.noise")
	else:
		vs = 4.1 + sin(t * 1.7) * 0.15 + sin(t * 9.0) * 0.35
		vs_note = "%.1f mm/s  %s" % [4.1 + sin(t * 1.7) * 0.15, tr("sensors.over_limit")]
	# Channel 2: SG-N2 in % of the limit.
	var sg := 0.0
	var sg_note := ""
	if not sim.power.is_powered("sg_n2"):
		sg_note = tr("sensors.sg_off")
	elif not sim.power.is_ready("sg_n2"):
		var left := int(sim.power.warmup_left("sg_n2"))
		sg_note = "%s %d:%02d" % [tr("sensors.warming"), left / 60, left % 60]
	elif link:
		sg = 12.0 + sin(t) * 1.0 + sin(t * 7.0) * 0.4
		sg_note = "%d%% %s" % [int(12 + sin(t)), tr("sensors.sg_normal")]
	_chart.feed(delta, vs, vs_note, sg, sg_note, link)
	_dials[0].value = clampf(vs / 6.0, 0.0, 1.0) if link else 0.0
	_dials[0].jitter = 0.08 if pump and link else 0.01
	_dials[1].value = clampf(sg / 100.0 * 4.0, 0.0, 1.0)
	for d in _dials:
		d.lit = sim.power.is_powered("board")
	_paper.set_paper_glow(0.55 if sim.power.is_powered("board") else 0.0)   # the chart lamp
	# Two seconds of attention record whatever is readable.
	_read_timer = _read_timer + delta if focused else 0.0
	if _read_timer > 2.0:
		for id in ["S03", "S04"]:
			if not sim.signals.is_discovered(id) and sim.is_available(id):
				Sim.intent({"type": "signal.observe", "id": id})


class ChartPaper:
	extends Control
	## The paper behind the recorder's window: grid, the two pen traces creeping left, the limit
	## line, the stamped readings, and the drum's shading at the right edge.

	const PAPER := Rect2(58, 26, 1010, 598)
	const PEN_X := 960.0
	const SPEED := 22.0            # paper px per second
	const BANDS := [Vector2(70, 290), Vector2(360, 590)]   # channel top/bottom y
	const RED := Color(0.78, 0.13, 0.11)
	const BLUE := Color(0.13, 0.25, 0.6)
	const GRID := Color(0.55, 0.66, 0.78, 0.55)
	const INK := Color(0.15, 0.15, 0.16)

	var _trace: Array = [[], []]     # per channel: [x offset from the pen, y]
	var _stamps: Array = []          # [x offset, y, text, colour]
	var _stamp_timer: float = 1.0
	var _row: int = 0
	var _last: Array[String] = ["", ""]
	var _shift: float = 0.0          # grid phase

	func feed(delta: float, vs: float, vs_note: String, sg: float, sg_note: String, link: bool) -> void:
		var dx := SPEED * delta
		_shift = fmod(_shift + dx, 20.0)
		for ch in 2:
			var list: Array = _trace[ch]
			for p in list:
				p[0] += dx
			while not list.is_empty() and list[0][0] > PEN_X - PAPER.position.x:
				list.pop_front()
			var band: Vector2 = BANDS[ch]
			var v := clampf(vs / 6.0, 0.0, 1.0) if ch == 0 else clampf(sg / 100.0 * 4.0, 0.0, 1.0)
			list.append([0.0, lerpf(band.y, band.x, v)])
		for s in _stamps:
			s[0] += dx
		while not _stamps.is_empty() and _stamps[0][0] > PEN_X:
			_stamps.pop_front()
		# The printer stamps a reading when it changes, or every 20 s; the two lines of each band
		# alternate so stamps never print over each other.
		_stamp_timer -= delta
		var changed := vs_note.get_slice(" ", 0) != _last[0].get_slice(" ", 0) or sg_note.get_slice(" ", 0) != _last[1].get_slice(" ", 0)
		if _stamp_timer <= 0.0 or changed:
			_stamp_timer = 20.0
			_row = 1 - _row
			_last = [vs_note, sg_note]
			if vs_note != "":
				_stamps.append([0.0, BANDS[0].x + 4.0 + _row * 26.0, vs_note, RED if link else INK])
			if sg_note != "":
				_stamps.append([0.0, BANDS[1].x + 4.0 + _row * 26.0, sg_note, BLUE])
		queue_redraw()

	func _draw() -> void:
		var font: Font = load("res://assets/fonts/IBMPlexMono-Regular.ttf")
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03))
		draw_rect(PAPER, Color(0.95, 0.95, 0.92))
		# Grid: fine every 20 px, bold every 100, sliding with the paper.
		var x := PAPER.position.x + _shift
		var i := 0
		while x < PAPER.end.x:
			draw_line(Vector2(x, PAPER.position.y), Vector2(x, PAPER.end.y), GRID, 1.0)
			x += 20.0
			i += 1
		for band in BANDS:
			for k in 11:
				var y: float = lerpf(band.y, band.x, k / 10.0)
				draw_line(Vector2(PAPER.position.x, y), Vector2(PAPER.end.x, y), GRID, 2.0 if k % 5 == 0 else 1.0)
		# Limit on channel 1 (2.5 mm/s of 6) and the channel names in the margin.
		var limit: float = lerpf(BANDS[0].y, BANDS[0].x, 2.5 / 6.0)
		var dash := PAPER.position.x
		while dash < PAPER.end.x:
			draw_line(Vector2(dash, limit), Vector2(dash + 14.0, limit), RED, 2.0)
			dash += 24.0
		draw_string(font, Vector2(PAPER.position.x + 8, limit - 8), "2,5", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, RED)
		draw_string(font, Vector2(PAPER.position.x + 8, BANDS[0].y + 26), "VS-N1  mm/s", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, RED)
		draw_string(font, Vector2(PAPER.position.x + 8, BANDS[1].y + 26), "SG-N2  %", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, BLUE)
		# Pen traces.
		for ch in 2:
			var list: Array = _trace[ch]
			if list.size() < 2:
				continue
			var pts := PackedVector2Array()
			for p in list:
				pts.append(Vector2(PEN_X - float(p[0]), float(p[1])))
			draw_polyline(pts, RED if ch == 0 else BLUE, 2.6, true)
		# Stamped readings.
		for s in _stamps:
			draw_string(font, Vector2(PEN_X - float(s[0]) - 470.0, float(s[1]) + 22.0), str(s[2]), HORIZONTAL_ALIGNMENT_LEFT, 460, 18, s[3])
		# Pens on their carriage.
		for ch in 2:
			var list: Array = _trace[ch]
			var y: float = list[list.size() - 1][1] if not list.is_empty() else BANDS[ch].y
			draw_rect(Rect2(PEN_X - 3, y - 16, 10, 22), RED if ch == 0 else BLUE)
		draw_line(Vector2(PEN_X + 2, PAPER.position.y), Vector2(PEN_X + 2, PAPER.end.y), Color(0.2, 0.2, 0.2, 0.5), 3.0)
		# The drum: the paper turns away from the glass at the right edge.
		for k in 30:
			var w := 4.0
			var a := pow(k / 30.0, 2.0) * 0.55
			draw_rect(Rect2(PAPER.end.x - 120 + k * w, PAPER.position.y, w, PAPER.size.y), Color(0, 0, 0, a))

	## A static piece of printed chart for the paper trailing out of the slot.
	static func trail_texture() -> Texture2D:
		var img := Image.create(128, 512, true, Image.FORMAT_RGB8)
		img.fill(Color(0.95, 0.95, 0.92))
		for y in 512:
			for x in 128:
				if x % 12 == 0 or y % 12 == 0:
					img.set_pixel(x, y, Color(0.72, 0.8, 0.88))
		var px := 40.0
		for y in 512:
			px = clampf(px + randf_range(-3.0, 3.0), 20.0, 70.0)
			img.set_pixel(int(px), y, Color(0.78, 0.13, 0.11))
			img.set_pixel(int(px) + 1, y, Color(0.78, 0.13, 0.11))
			var bx := 100 + int(sin(y * 0.15) * 4.0)
			img.set_pixel(bx, y, Color(0.13, 0.25, 0.6))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
