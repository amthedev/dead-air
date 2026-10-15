class_name RecorderConsole
extends Console
## Load chart recorder (CHAPTER_02 §2.1), in the radio room beside the main radio. Three pens draw
## the current of the station's feeders over the last 40 minutes: A (station), B (city link) and a
## third pen that is on no drawing. The third pen jumps every 40 s, with the CAM-03 refresh.
## It hangs on feeder A itself ("recorder" load): when A or the breaker drops, the chart has a gap.
##
## Watching it records K2 (RecorderWatch): on seeing one of the third pen's jumps with the phantom
## load on the paper (or, if the next one is late, on reading the jumps already drawn). Until then the
## paper says what it waits for: the third lane asks "PEN 3: ???", and at the recorder a line reads
## WATCHING PEN 3 with ticks filling and the seconds to the next jump; the pen's tip springs up with
## each jump and the cabinet clicks (playtest 13/10: a silent minute of staring). With feeder B open
## it says the third pen goes on and points to CAM-03 (the experiment itself is K8, on the cameras).

const WINDOW := 2400.0         # game seconds shown across the chart
const PULSE_PERIOD := RecorderWatch.PULSE_PERIOD
const PULSE_WIDTH := RecorderWatch.PULSE_WIDTH
const SEEN_NOTE := 4.0         # real seconds "JUMP RECORDED" stays on the paper
## Once K2 is seen, the ticks stay full this long before the line turns to "recorded" (and the
## NEW SIGNAL note comes with that line, not before it).
const FULL_TICKS := 0.25
const SCREEN_POS := Vector3(0, 1.12, -0.12)
## The persistent world (data/locks.json "recorder"): it stands in its corner every night. On night
## one it sleeps under a dust sheet, its plug on the floor short of the wall socket; from night two
## it is uncovered (the sheet folded on the floor beside it) and plugged in.
const CABINET := Rect2(-0.26, -0.2, 0.52, 0.432)   # its footprint (x, z), 1.12 m tall
const TV_BOX := AABB(Vector3(-0.202, 1.12, -0.348), Vector3(0.4, 0.412, 0.35))
const SOCKET := Vector3(-0.46, 0.32, -0.345)       # the wall socket's face, left of the cabinet
const WALL_FACE := -0.36                            # the radio room's north wall, behind it (z)
var covered: bool = false

var _chart: StripChart
var _status: Label
var _watcher := RecorderWatch.new()
var _focus_age: float = 0.0    # real seconds in focus: watching starts once the camera has settled
var _was_jumping: bool = false
var _announcing: String = ""   # K2 seen (how), not yet on the paper and announced
var _announce_left: float = 0.0


func _build() -> void:
	power_load = "recorder"
	# A monitor on a narrow electrical cabinet (both CC0, Poly Haven), like the power room's.
	var cabinet := Kit.scene("utility_box_01").instantiate() as Node3D
	add_child(cabinet)
	align_model(cabinet, -0.2, 0.0)
	var screen := add_tv(SCREEN_POS)
	add_blocker(Vector3(0.55, 1.55, 0.45), Vector3(0, 0.77, 0.0))
	# The whole device answers the crosshair, not only its screen (PLAYTEST 02 item 25): the monitor
	# on top and the cabinet below it, from 0.5 m up (clear of the floor) to over the screen. It
	# stands alone in the radio room's corner, so nothing neighbours it.
	add_interactable("console.recorder", Vector3(0.62, 1.1, 0.5), Vector3(0, 1.0, 0.1))
	covered = Sim.sim.locks.state("recorder") == Locks.LOCKED
	_build_mains(not covered)
	if covered:
		interactable.prompt_key = "locks.prompt.recorder"
		_build_sheet()
	else:
		_build_folded_sheet()
	focus.transform = Transform3D(Basis(), screen.position + Vector3(0, 0.03, 0.42)).looking_at(screen.position, Vector3.UP)
	var root := UiTheme.screen_root(screens[0].viewport)
	var title := UiTheme.label(tr("recorder.title"), 24, UiTheme.PHOSPHOR_DIM)
	title.position = Vector2(14, 6)
	root.add_child(title)
	_chart = StripChart.new()
	_chart.position = Vector2(10, 40)
	_chart.size = Vector2(620, 390)
	root.add_child(_chart)
	_status = UiTheme.label("", 20, UiTheme.PHOSPHOR_DIM)
	_status.position = Vector2(14, 440)
	root.add_child(_status)
	add_reading_zoom(screen, ZOOM_FONT)   # nothing on it is a button: any press leans in, and back


## Leaning in: the paper's hour marks (14 px, ~9.6 px on the screen from the focus view: audit
## 15/10) stand Console.ZOOM_TEXT_PX tall at 720p; the whole tube still fits the frame.
const ZOOM_FONT := 14.0




func _on_used(player: Node) -> void:
	if covered:   # night one: under its sheet, unplugged; it says so and the view stays
		var station := get_tree().get_first_node_in_group("station") as Station
		if station:
			station.try_lock("recorder", to_global(TV_BOX.get_center()))
		return
	super(player)


func _refresh(delta: float) -> void:
	if covered:
		return
	var sim := Sim.sim
	var p := sim.power
	_chart.now = p.clock_time
	_chart.history = p.history
	_chart.live = {"A": p.feeder_load("A"), "B": p.feeder_load("B"), "K": p.feeder_load("K")}
	_chart.recording = p.is_powered("recorder")
	_status.text = "%s  ·  %s" % [MissionClock.format(sim.clock.time_s), tr("recorder.scale")]
	_focus_age = _focus_age + delta if focused else 0.0
	var watching := focused and _focus_age >= Player.FOCUS_TIME and _chart.recording
	var jumping := RecorderWatch.pulsing(p.clock_time) and p.feeder_load("K") > 0
	if jumping and not _was_jumping and focused and _chart.recording:   # the pen's relay, in the cabinet
		AudioDirector.play_at("click", to_global(SCREEN_POS), self, -16.0, 1.6)
	_was_jumping = jumping
	var pending := RecorderWatch.pending(sim)
	# Waits on the screens are real seconds (PowerConsole.real), and so is the watch.
	var progress := _watcher.progress(sim, sim.clock.scale)   # before the step: a jump seen now fills it
	if _announcing == "":
		var seen := _watcher.step(sim, watching, delta)
		if seen != "":   # the ticks fill, then the line says it, then the note
			_announcing = seen
			_announce_left = FULL_TICKS + StripChart.SWAP_BLANK
	if _announcing != "":
		progress = 1.0
		_announce_left -= delta
		if _announce_left <= StripChart.SWAP_BLANK and _chart.seen_left <= 0.0:
			_chart.seen = _announcing
			_chart.seen_left = SEEN_NOTE + StripChart.SWAP_BLANK
		if _announce_left <= 0.0:
			Sim.intent({"type": "signal.observe", "id": RecorderWatch.SIGNAL})
			_announcing = ""
	else:
		_chart.seen_left = maxf(0.0, _chart.seen_left - delta)
	# What the third lane says: its plain label before the phantom load, a question while it waits to
	# be seen, what was seen once K2 is in.
	if sim.signals.is_discovered(RecorderWatch.SIGNAL):
		_chart.k_label = tr("recorder.lane_k_known")
	elif pending:
		_chart.k_label = tr("recorder.lane_k_unknown")
	else:
		_chart.k_label = ""
	if _chart.seen_left > 0.0:
		_chart.row = "seen"
	elif (watching and pending) or _announcing != "":
		_chart.row = "watch"
	elif watching and sim.signals.is_defined("K8") and sim.is_available("K8") and not sim.signals.is_discovered("K8"):
		_chart.row = "b_open"
	else:
		_chart.row = ""
	_chart.progress = progress
	_chart.next_jump_s = ceili(PowerConsole.real(RecorderWatch.to_next_jump(p.clock_time)))
	_chart.jumping = jumping
	_chart.tick(delta)
	_chart.queue_redraw()


## Its mains lead: out of the cabinet's left side, down to the floor and along it to the wall socket,
## plugged in, or lying a hand short of it with its plug on the floor.
func _build_mains(plugged: bool) -> void:
	var b := StationBuilder
	var rubber := b.paint(Color(0.05, 0.05, 0.05), 0.6)
	var r := 0.0045
	var plate := b.box(self, Vector3(0.07, 0.11, 0.012), SOCKET + Vector3(0, 0, -0.006), b.paint(Color(0.72, 0.71, 0.66), 0.5))
	plate.set_meta("qa_attach", self)
	for dy in [0.025, -0.025]:   # its two outlets
		b.box(self, Vector3(0.03, 0.03, 0.002), SOCKET + Vector3(0, dy, 0.001), b.paint(Color(0.2, 0.2, 0.19), 0.6)).set_meta("qa_attach", self)
	var path: Array[Vector3] = [Vector3(CABINET.position.x - 0.002, 0.14, -0.02), Vector3(CABINET.position.x - 0.03, 0.06, -0.03),
		Vector3(CABINET.position.x - 0.06, r, -0.06), Vector3(SOCKET.x + 0.05, r, -0.2)]
	if plugged:
		path.append_array([Vector3(SOCKET.x, r, SOCKET.z + 0.04), Vector3(SOCKET.x, 0.12, SOCKET.z + 0.03), SOCKET + Vector3(0, -0.025, 0.035)])
	else:
		path.append(Vector3(SOCKET.x + 0.02, r, SOCKET.z + 0.12))
	for i in path.size() - 1:
		_cable_piece(path[i], path[i + 1], r, rubber)
	var plug := b.box(self, Vector3(0.026, 0.026, 0.04), Vector3.ZERO, b.paint(Color(0.1, 0.1, 0.1), 0.55))
	plug.set_meta("qa_attach", self)
	var end := path[path.size() - 1]
	var dir := (end - path[path.size() - 2]).normalized()
	plug.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.BACK)
	plug.position = end + dir * 0.02
	if not plugged:
		plug.position.y = 0.013   # on its side on the floor
		plug.rotation_degrees.z = 90.0


func _cable_piece(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b) + radius   # the pieces overlap at their joints
	mesh.radial_segments = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.set_meta("qa_attach", self)
	add_child(mi)
	mi.position = (a + b) * 0.5
	var dir := (b - a).normalized()
	mi.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD) * Basis(Vector3.RIGHT, deg_to_rad(90.0))


## The tarp: the canvas of the CC0 car cover (Poly Haven "covered_car": its colour, weave normal
## and roughness), both faces drawn. The cloth's UVs land on TARP_UV, a plain stretch of one panel.
const TARP_UV := Rect2(0.272, 0.252, 0.205, 0.205)
static var _tarp_mat: StandardMaterial3D


static func _canvas() -> StandardMaterial3D:
	if _tarp_mat == null:
		var car := Kit.scene("covered_car").instantiate() as Node3D
		var mi := car.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var src := mi.get_active_material(0) as StandardMaterial3D
		_tarp_mat = src.duplicate() as StandardMaterial3D
		_tarp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		car.free()
	return _tarp_mat


## A dust sheet thrown over the monitor: flat on its top, falling down its sides with soft folds,
## settling on the cabinet's top round it and spilling over the cabinet's edges. A square of cloth
## laid from the monitor's top: each point walks out over the edge, down, out over the cabinet top
## and down again, as far as the cloth reaches.
func _build_sheet() -> void:
	const N := 56
	const SIZE := 1.5
	var tv := TV_BOX.grow(0.012)
	var top := tv.end.y
	var centre := Vector2(tv.get_center().x, tv.get_center().z)
	var lo := Vector2(tv.position.x, tv.position.z)
	var hi := Vector2(tv.end.x, tv.end.z)
	var cab_y := CABINET_TOP + 0.004
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[Vector3] = []
	for j in N + 1:
		for i in N + 1:
			var q := centre + Vector2((float(i) / N - 0.5) * SIZE, (float(j) / N - 0.5) * SIZE)
			var p := _drape_point(q, lo, hi, top, cab_y)
			p.z = maxf(p.z, WALL_FACE + 0.003)   # behind the monitor the cloth hangs against the wall, not into it
			grid.append(p)
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for k in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				var uv := Vector2(float(k % (N + 1)) / N, floorf(float(k) / (N + 1)) / N)
				st.set_uv(TARP_UV.position + uv * TARP_UV.size)
				st.add_vertex(grid[k])
	st.generate_normals()
	st.generate_tangents()
	var sheet := MeshInstance3D.new()
	sheet.name = "DustSheet"
	sheet.mesh = st.commit()
	sheet.material_override = _canvas()
	sheet.set_meta("qa_attach", self)
	add_child(sheet)


const CABINET_TOP := 1.12
const HANG_MAX := 0.42   # below the cabinet's top the cloth stops (its hem)


func _drape_point(q: Vector2, lo: Vector2, hi: Vector2, top: float, cab_y: float) -> Vector3:
	var on_top := q.clamp(lo, hi)
	var out := q - on_top
	var d := out.length()
	if d < 1e-5:   # on the monitor's top: lying flat, with a few soft creases
		return Vector3(q.x, top + 0.0025 * (1.0 + sin(q.x * 37.0 + q.y * 11.0) * sin(q.y * 29.0 - q.x * 7.0)), q.y)
	var dir := out / d
	# soft folds round the hem: a ripple across the hanging cloth, growing as it falls
	var along := atan2(dir.y, dir.x) * 0.35 + (q.x + q.y) * 0.6
	var fold := 0.011 * sin(along * 23.0) + 0.006 * sin(along * 51.0 + 1.3)
	# 1: over the monitor's edge (a 2 cm roll) and down its side, bellying out a little
	var h1 := top - cab_y
	var s1 := minf(d, h1)
	var belly := 0.008 + 0.02 * (s1 / h1)
	var roll := 0.02 * (1.0 - cos(minf(s1 / 0.03, 1.0) * PI * 0.5))
	var foot := on_top + dir * (belly + roll + fold * (s1 / h1))
	if d <= h1:
		return Vector3(foot.x, top - s1 + 0.004 * (1.0 - minf(s1 / 0.02, 1.0)), foot.y)
	# 2: out over the cabinet's top (where the cabinet is under it), lying on it
	var r := d - h1
	var room := _to_edge(foot, dir)
	var s2 := clampf(minf(r, room), 0.0, 10.0)
	var lie := foot + dir * s2
	if r <= room:
		return Vector3(lie.x, cab_y, lie.y)
	# 3: over the cabinet's edge (or straight down behind the monitor) and down to its hem
	var s3 := minf(r - s2, HANG_MAX)
	var edge := lie + dir * (0.006 + 0.012 * minf(s3 / 0.1, 1.0) + fold * minf(s3 / 0.15, 1.0))
	return Vector3(edge.x, cab_y - s3, edge.y)


## How far from `p` along `dir` the cabinet's top runs out (0 when `p` is already past it).
func _to_edge(p: Vector2, dir: Vector2) -> float:
	var lo := CABINET.position
	var hi := CABINET.end
	if p.x < lo.x or p.x > hi.x or p.y < lo.y or p.y > hi.y:
		return 0.0
	var tx := ((hi.x if dir.x > 0.0 else lo.x) - p.x) / dir.x if absf(dir.x) > 1e-5 else INF
	var tz := ((hi.y if dir.y > 0.0 else lo.y) - p.y) / dir.y if absf(dir.y) > 1e-5 else INF
	return maxf(minf(tx, tz), 0.0)


## From night two: the sheet folded on the floor at the cabinet's right, against the wall (its
## layers a little askew, as folded by hand).
func _build_folded_sheet() -> void:
	var canvas := _canvas()
	for k in 3:
		var size := Vector3(0.36 - 0.01 * k, 0.016, 0.27 - 0.008 * k)
		var layer := MeshInstance3D.new()
		layer.mesh = uv_box(size, TARP_UV, 1.5)
		layer.material_override = canvas
		layer.position = Vector3(0.48 + 0.006 * k, 0.008 + 0.016 * k, -0.2 + 0.004 * k)
		layer.rotation_degrees.y = 7.0 - 2.5 * k
		layer.set_meta("qa_attach", self)
		add_child(layer)


## A box whose every face samples `rect` of a texture atlas at `per_m` metres per rect (so a
## material made for one model's atlas can dress another shape without its seams showing).
static func uv_box(size: Vector3, rect: Rect2, per_m: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# each face: its normal, its two in-plane axes (and their half sizes)
	for f in [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
			[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:   # u × v = −n: clockwise seen from outside
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu := absf(u.dot(h))
		var hv := absf(v.dot(h))
		var c := n * absf(n.dot(h))
		var corners := [c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var span := Vector2(minf(2.0 * hu / per_m, 1.0), minf(2.0 * hv / per_m, 1.0)) * rect.size
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(rect.position + (uvs[k] as Vector2) * span)
			st.add_vertex(corners[k])
	st.generate_tangents()
	return st.commit()


## True while the third pen is in one of its 40-second jumps (shared with the CAM-03 refresh).
static func pulsing(t: float) -> bool:
	return RecorderWatch.pulsing(t)


## The paper: three lanes, time running right to left, minute ticks and hh:mm marks.
class StripChart:
	extends Control

	const LANES := ["A", "B", "K"]
	const INK := {"A": Color(0.45, 1.0, 0.62), "B": Color(1.0, 0.7, 0.28), "K": Color(0.82, 0.86, 1.0)}
	const FULL_SCALE := 12.0
	const JUMP_UNITS := 4.0        # how far the third pen jumps over its level
	## The lanes' share of the paper's height (the third one is taller: its label and the watch line
	## sit in a band of their own above its trace, KEY_BAND), and the hh:mm marks' strip below them.
	const LANE_SHARE := [0.29, 0.29, 0.42]
	const KEY_BAND := {"A": 0.0, "B": 0.0, "K": 62.0}
	const HOURS_BAND := 16.0
	## Where the pens write, in from the paper's right edge: their tips whole on the paper, clear of
	## the screen's curved corner (inspection 14/10: half the tip was cut off there).
	const PEN_MARGIN := 24.0
	## Text on the paper, in the CRT's 640×480: big enough to read at 1280×720 from the chair
	## (the old 18 px lane labels were a blur there).
	const LABEL_SIZE := 22
	const WATCH_SIZE := 24
	const BACKING := Color(0.02, 0.06, 0.04, 0.9)   # behind text, so no trace runs through it
	## A line that changes is dark this long before the new words (the old ones would linger as a
	## ghost under the screen's temporal smoothing).
	const SWAP_BLANK := 0.15
	## The pen tips' spring: quick and with a little overshoot, like a light arm with some mass.
	const NIB_OMEGA := 26.0
	const NIB_DAMPING := 0.6

	var now: float = 0.0
	var history: Array = []
	var live: Dictionary = {}
	var recording: bool = true
	var k_label: String = ""      # the third lane's label ("" = its plain one)
	## The line under it: "" (nothing), "watch" (watching for K2), "b_open" (feeder B open), "seen".
	var row: String = ""
	var progress: float = 0.0     # of the watch, 0 to 1 (ticks), full when K2 is recorded
	var next_jump_s: int = 0      # real seconds to the third pen's next jump
	var jumping: bool = false
	var seen: String = ""         # how K2 was seen (RecorderWatch.BY_JUMP / BY_TRACE)
	var seen_left: float = 0.0    # the "recorded" line stays this long
	var _slot_value: Dictionary = {}
	var _slot_blank: Dictionary = {}
	var _nib_y: Dictionary = {}
	var _nib_v: Dictionary = {}

	## Real time for what moves on its own: the pen tips and the blanks between two lines.
	func tick(delta: float) -> void:
		for slot in _slot_blank:
			_slot_blank[slot] = maxf(0.0, float(_slot_blank[slot]) - delta)
		for i in 3:
			var lane: String = LANES[i]
			var target := _nib_target(lane)
			if not _nib_y.has(lane):
				_nib_y[lane] = target
				_nib_v[lane] = 0.0
			var left := minf(delta, 0.1)
			while left > 0.0:   # small steps: the spring stays stable at any frame rate
				var dt := minf(left, 1.0 / 240.0)
				left -= dt
				var y := float(_nib_y[lane])
				var v := float(_nib_v[lane])
				v += (NIB_OMEGA * NIB_OMEGA * (target - y) - 2.0 * NIB_DAMPING * NIB_OMEGA * v) * dt
				_nib_y[lane] = y + v * dt
				_nib_v[lane] = v

	## Shown pen-tip height of a lane (paper px), for checks.
	func nib_y(lane: String) -> float:
		return float(_nib_y.get(lane, 0.0))

	func _draw() -> void:
		var grid := Color(0.2, 0.55, 0.32, 0.25)
		var lanes_bottom := size.y - HOURS_BAND
		for i in 3:
			var lane: String = LANES[i]
			var band := lane_band(i)
			draw_rect(Rect2(Vector2(0, band.x + 2), Vector2(size.x, band.y - 4)), Color(0.02, 0.06, 0.04, 0.6))
			for u in [0.25, 0.5, 0.75]:
				var y := _y(lane, u * FULL_SCALE)
				draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)
		# Minute ticks across the lanes; hh:mm every 10 minutes in the strip below them, clear of
		# every trace (inspection 14/10: their backing hid the third pen's 1 U line).
		var font := UiTheme.mono()
		var minute := floorf(now / 60.0) * 60.0
		while minute > now - WINDOW:
			var x := _x(minute)
			var ten := int(minute / 60.0) % 10 == 0
			draw_line(Vector2(x, 0), Vector2(x, lanes_bottom), grid if not ten else Color(0.2, 0.55, 0.32, 0.5), 1.0)
			if ten:
				draw_string(font, Vector2(x + 3, size.y - 2), MissionClock.format(roundf(_clock_of(minute))),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiTheme.PHOSPHOR_DIM)
			minute -= 60.0
		for i in 3:
			_trace(LANES[i])
		if recording:
			for i in 3:
				_nib(LANES[i])
		for i in 3:
			var lane: String = LANES[i]
			var label := tr("recorder.lane_%s" % lane.to_lower())
			var ink: Color = INK[lane].darkened(0.25)
			if lane == "K" and k_label != "":   # the question on the paper, then its answer: full ink
				label = k_label
				ink = INK[lane]
			if lane != "K" or _show("k_label", label):
				_text(font, Vector2(6, lane_band(i).x + 24), label, LABEL_SIZE, ink)
		_watch_line(font, lane_band(2).x)

	## A lane's top and height on the paper.
	func lane_band(i: int) -> Vector2:
		var lanes_h := size.y - HOURS_BAND
		var top := 0.0
		for k in i:
			top += float(LANE_SHARE[k]) * lanes_h
		return Vector2(top, float(LANE_SHARE[i]) * lanes_h)

	## The pen's tip where it writes; the third one springs up with each jump.
	func _nib(lane: String) -> void:
		var tip := Vector2(_x(now) + 1.0, nib_y(lane))
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(14, -6), tip + Vector2(14, 6)]), INK[lane])

	func _nib_target(lane: String) -> float:
		var u := float(live.get(lane, 0))
		if lane == "K" and u > 0.0 and RecorderWatch.pulsing(now):
			u += JUMP_UNITS
		return _y(lane, u)

	## Under the third lane's label: WATCHING PEN 3 ▌ [ticks] NEXT JUMP IN 14 s (JUMP! during one);
	## JUMP RECORDED (or TRACE RECORDED) for a moment once K2 is in; with B open, what that shows.
	func _watch_line(font: Font, top: float) -> void:
		var pos := Vector2(6, top + 52)
		var text := ""
		match row:
			"seen":
				text = tr("recorder.seen_trace" if seen == RecorderWatch.BY_TRACE else "recorder.seen")
			"watch":
				text = tr("recorder.watching")
			"b_open":
				text = tr("recorder.b_open")
		if not _show("row", row + text) or text == "":
			return
		var ink: Color = INK["K"]
		if row == "seen":
			_text(font, pos, text, WATCH_SIZE, UiTheme.PHOSPHOR)
			return
		var x := _text(font, pos, text, WATCH_SIZE, ink) + 6.0
		if row != "watch":
			return
		# A cursor blinks after the words (the words themselves stay still and readable).
		if int(Time.get_ticks_msec() / 500) % 2 == 0:
			draw_rect(Rect2(Vector2(x, pos.y - 16.0), Vector2(8, 17)), ink)
		x += 20.0
		const TICKS := 8
		var lit := int(floorf(progress * TICKS + 0.001))
		draw_rect(Rect2(Vector2(x - 3.0, pos.y - 19.0), Vector2(TICKS * 12.0 + 3.0, 23.0)), BACKING)
		for k in TICKS:
			var box := Rect2(Vector2(x + k * 12.0, pos.y - 15.0), Vector2(9, 15))
			if k < lit:
				draw_rect(box, ink)
			else:
				draw_rect(box, ink.darkened(0.45), false, 1.0)
		x += TICKS * 12.0 + 12.0
		var counting := "jump" if jumping else "count"
		if not _show("right", counting):
			return
		if jumping:
			_text(font, Vector2(x, pos.y), tr("recorder.jump"), WATCH_SIZE, UiTheme.AMBER)
		else:
			_text(font, Vector2(x, pos.y), tr("recorder.next_jump") % next_jump_s, WATCH_SIZE, ink)

	## Text over a dark backing; returns where it ends.
	func _text(font: Font, pos: Vector2, text: String, font_size: int, color: Color) -> float:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var asc := font.get_ascent(font_size)
		draw_rect(Rect2(pos + Vector2(-3, -asc - 1), Vector2(w + 6, asc + font.get_descent(font_size) + 2)), BACKING)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		return pos.x + w

	## False for SWAP_BLANK after a slot's words change from one thing to another (not from nothing).
	func _show(slot: String, value: String) -> bool:
		var was := str(_slot_value.get(slot, ""))
		if was != value:
			_slot_value[slot] = value
			if was != "" and value != "":
				_slot_blank[slot] = SWAP_BLANK
		return float(_slot_blank.get(slot, 0.0)) <= 0.0

	## Clock time of a recorder timestamp (the recorder counts from the mission start).
	func _clock_of(t: float) -> float:
		return Sim.sim.clock.time_s - (now - t) if Sim.sim else t

	func _x(t: float) -> float:
		var pen_x := size.x - PEN_MARGIN
		return pen_x - (now - t) / WINDOW * pen_x

	## Height of `units` in a lane: from 6 px over its bottom up to 6 px under its top, or under its
	## key band (the third lane's label and watch line keep clear of every trace of it).
	func _y(lane: String, units: float) -> float:
		var band := lane_band(LANES.find(lane))
		var low := band.x + band.y - 6.0
		var high := band.x + 6.0 + float(KEY_BAND[lane])
		return low - clampf(units / FULL_SCALE, 0.0, 1.0) * (low - high)

	func _trace(lane: String) -> void:
		var points := PackedVector2Array()
		var last_t := -INF
		var held := 0.0   # the level the pen held since the last sample
		var segments: Array[PackedVector2Array] = []
		var samples: Array = history.duplicate()
		if recording:
			samples.append({"t": now, lane: live.get(lane, 0)})
		for row_data in samples:
			var t := float(row_data["t"])
			if t < now - WINDOW:
				continue
			if t - last_t > 45.0 and not points.is_empty():   # the recorder was dark: a gap
				segments.append(points)
				points = PackedVector2Array()
			# K's jumps while the pen held its last level: spikes off that level, before the step.
			if lane == "K" and held > 0.0 and not points.is_empty():
				_pulses(points[points.size() - 1].y, last_t, t, held)
			var u := float(row_data.get(lane, 0))
			if not points.is_empty():
				points.append(Vector2(_x(t), points[points.size() - 1].y))   # pen holds, then steps
			points.append(Vector2(_x(t), _y(lane, u)))
			held = u
			last_t = t
		segments.append(points)
		for seg in segments:
			if seg.size() >= 2:
				draw_polyline(seg, INK[lane], 2.0, true)

	## K's jumps every 40 s between two samples, drawn as narrow spikes over the level it held. The
	## one under way is drawn only as high as the pen's tip has got (the ink never ahead of the pen).
	func _pulses(base_y: float, from_t: float, to_t: float, u: float) -> void:
		var t := ceilf(from_t / PULSE_PERIOD) * PULSE_PERIOD
		var full := _y("K", u + JUMP_UNITS)
		while t < to_t:
			var x := _x(t)
			var peak := full
			if now - t < PULSE_WIDTH and _nib_y.has("K"):
				peak = clampf(nib_y("K"), full, base_y)
			draw_line(Vector2(x, base_y), Vector2(x + 1.5, peak), INK["K"], 1.5, true)
			draw_line(Vector2(x + 1.5, peak), Vector2(x + 3.0, base_y), INK["K"], 1.5, true)
			t += PULSE_PERIOD
