class_name LineKSet
extends Node3D
## Chapter 4 (CHAPTER_04): the Line K gallery under the city, built from the same graph the
## Simulation reasons about (mission.json "k_network"), so the tunnels the robot drives are the ones
## the link is computed along. Lives inside the TunnelSet, in its x/z metres, `level` below its floor:
## a ramp from Sala K's south wall, straight concrete tunnels meeting at junction cells, the K cable
## along the wall, a flooded stretch, the K cells, the collapse that ends the plan's route, the
## Aurora metro grate, and lab 49/K. The repeaters the robot drops are placed here too.

const RADIO := preload("res://assets/models/articulated/radio_console.scn")
## Meshy (realistic): the K cells' battery bank, the dropped repeater, the lab's carousel projector
## (its tray turns slide by slide), the master tape, the Aurora grate and the collapse.
const K_CELLS := preload("res://assets/models/station/k_cells.glb")
const REPEATER := preload("res://assets/models/robot/repeater.glb")
const PROJECTOR := preload("res://assets/models/articulated/projector.scn")
const MASTER_TAPE := preload("res://assets/models/props/master_tape.glb")
const GRATE := preload("res://assets/models/tunnel/metro_grate.glb")
const COLLAPSE := preload("res://assets/models/tunnel/collapse.glb")
const BREAKER := preload("res://assets/models/articulated/lab_breaker.scn")
const H := 2.6        # floor to ceiling
const WALL := 0.2
const LAB_SIZE := Vector2(10.0, 8.0)   # x, z (the room opens north onto the gallery)

var data: Dictionary = {}
var level: float = -3.0
var width: float = 2.4
var _nodes: Dictionary = {}     # id -> Vector2
var _edges: Array = []          # [{a, b, w}]
var _ramp: Array = []
var _water: Dictionary = {}     # {a: Vector2, b: Vector2} the flooded stretch
var _repeaters: Array[Node3D] = []
var _repeater_sig: String = ""
var _slides: Label3D
var _slide_name: Label3D   # the line of a slide that carries the operator's name, large (PLAYTEST 03 n4 #5)
var _slide_y: float = 0.0
## The screen's centre above the lab floor: low enough to sit in the middle of the robot's picture
## from the room (its camera is ~0.5 m up; at 1.75 m the slide was at the top of the feed, under the
## telemetry).
const SCREEN_Y := 1.45
var _screen: MeshInstance3D
var _projector_light: SpotLight3D
var _tape: Node3D
var _tape_left: float = -1.0   # seconds the tape stays on the desk once taken (−1: not yet known)
## The arm puts repeaters down beside the robot and picks them up again (RobotBody.place / pick):
## a new one shows only when the jaws let go of it, where they did; one picked up stays until they
## close on it.
var _rep_at := {}             # repeater key -> where it really stands (this node's space)
var _rep_keys: Array = []     # keys of the last build, in order
var _drop_key: String = ""    # "?" while a drop is expected; then the new repeater's key
var _pick_ghost: Node3D       # the one being picked up, until the jaws close
var _pick_wait: bool = false
var _cells_lamp: MeshInstance3D
var _carousel: Node3D


func setup(k: Dictionary) -> void:
	data = k
	level = float(k.get("level", -3.0))
	width = float(k.get("width", 2.4))
	for id in k.get("nodes", {}):
		var p: Array = k["nodes"][id]
		_nodes[str(id)] = Vector2(float(p[0]), float(p[1]))
	_ramp = k.get("ramp", [])
	for e in k.get("edges", []):
		var is_ramp: bool = _ramp.size() == 2 and ((e[0] == _ramp[0] and e[1] == _ramp[1]) or (e[0] == _ramp[1] and e[1] == _ramp[0]))
		_edges.append({"a": str(e[0]), "b": str(e[1]), "w": 1.4 if is_ramp else width, "ramp": is_ramp})
	var water: Dictionary = k.get("water", {})
	if not water.is_empty():
		var a: Vector2 = _nodes[str(water["edge"][0])]
		var b: Vector2 = _nodes[str(water["edge"][1])]
		_water = {"a": a.lerp(b, float(water["from"])), "b": a.lerp(b, float(water["to"]))}


func _ready() -> void:
	for e in _edges:
		_corridor(e)
	for id in _nodes:
		if id == _start_node():
			continue
		if id == "LAB":
			_lab(_nodes[id])
		else:
			_cell(id)
	_cable()
	_dress()


func _start_node() -> String:
	return str(_ramp[0]) if not _ramp.is_empty() else ""


## The floor height at a node: the ramp starts on Sala K's floor, everything else is down below.
func _y(id: String) -> float:
	return 0.0 if id == _start_node() else level


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# ---------------------------------------------------------------- tunnels

## One straight tunnel between two junction cells (or the ramp from Sala K): floor, ceiling, walls.
func _corridor(e: Dictionary) -> void:
	var b := StationBuilder
	var pa: Vector2 = _nodes[e["a"]]
	var pb: Vector2 = _nodes[e["b"]]
	var dir := (pb - pa).normalized()
	var w: float = e["w"]
	var ca := 0.0 if e["a"] in [_start_node(), "LAB"] else width * 0.5
	var cb := 0.0 if e["b"] in [_start_node(), "LAB"] else width * 0.5
	var s := pa + dir * ca
	var t := pb - dir * cb
	var ya := _y(e["a"])
	var yb := _y(e["b"])
	var floor_mat := b.surface("floor_oily")
	var wall_mat := b.surface("concrete_old")
	var side := Vector2(-dir.y, dir.x)
	# Floor and ceiling as slabs running from s to t (sloped on the ramp).
	# Floor and roof a centimetre inside the walls' outer faces on each side (coplanar faces flicker).
	_slab(_v3(s, ya), _v3(t, yb), w + 2.0 * WALL - 0.02, 0.2, floor_mat, -0.1)
	_slab(_v3(s, ya + H), _v3(t, yb + H), w + 2.0 * WALL - 0.02, 0.2, wall_mat, 0.1)
	for sgn in [-1.0, 1.0]:
		var off: Vector2 = side * (w * 0.5 + WALL * 0.5) * sgn
		var top := maxf(ya, yb) + H + 0.1
		var bottom := minf(ya, yb) - 0.1
		var mid := (s + t) * 0.5 + off
		var length := s.distance_to(t)
		var size := Vector3(WALL, top - bottom, length) if absf(dir.y) > 0.5 else Vector3(length, top - bottom, WALL)
		b.box(self, size, Vector3(mid.x, (top + bottom) * 0.5, mid.y), wall_mat, true)
	if not _water.is_empty() and _on_segment(_water["a"], pa, pb) and _on_segment(_water["b"], pa, pb):
		var wa: Vector2 = _water["a"]
		var wb: Vector2 = _water["b"]
		var mid := (wa + wb) * 0.5
		var along_z := absf(dir.y) > 0.5
		var size := Vector2(w, wa.distance_to(wb)) if along_z else Vector2(wa.distance_to(wb), w)
		var shores := Vector4(0, 0, 1, 1) if along_z else Vector4(1, 1, 0, 0)   # (shallow at both ends of the stretch)
		TunnelSet.flood_pool(self, Vector3(mid.x, level + TunnelSet.FLOOD_LEVEL, mid.y), size, shores)
		b.stencil(self, "tunnel.flooded", _v3(wa - dir * 1.0 + side * (w * 0.5 - 0.02), level + 1.6), Vector3(side.x, 0, side.y) * -1.0, 32)


## A slab from a to b (local to the gallery; look_at would take them as global and misplace every
## tunnel when the gallery sits under the station).
func _slab(a: Vector3, b3: Vector3, w: float, thick: float, m: Material, lift: float) -> void:
	var length := maxf(a.distance_to(b3) - 0.02, 0.0)   # its ends a centimetre inside the cells and walls it meets
	var mi := StationBuilder.box(self, Vector3(w, thick, length), (a + b3) * 0.5, m, true)
	if length > 0.01:
		mi.basis = Basis.looking_at((b3 - a).normalized(), Vector3.UP)
	mi.position += mi.basis.y.normalized() * lift


static func _on_segment(p: Vector2, a: Vector2, b: Vector2) -> bool:
	var ab := b - a
	var t := (p - a).dot(ab) / maxf(ab.length_squared(), 0.0001)
	return t >= -0.01 and t <= 1.01 and p.distance_to(a + ab * clampf(t, 0.0, 1.0)) < 0.05


## A junction cell: floor and ceiling, and a wall on every side no tunnel leaves by (with fillers
## beside a narrower tunnel's mouth).
func _cell(id: String) -> void:
	var b := StationBuilder
	var p: Vector2 = _nodes[id]
	var y := _y(id)
	var half := width * 0.5
	b.box(self, Vector3(width + 2 * WALL - 0.02, 0.2, width + 2 * WALL - 0.02), Vector3(p.x, y - 0.1, p.y), b.surface("floor_oily"), true)
	b.box(self, Vector3(width + 2 * WALL - 0.02, 0.2, width + 2 * WALL - 0.02), Vector3(p.x, y + H + 0.1, p.y), b.surface("concrete_old"), true)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var mouth := 0.0
		for e in _edges:
			var other := ""
			if e["a"] == id:
				other = e["b"]
			elif e["b"] == id:
				other = e["a"]
			if other != "" and ((_nodes[other] as Vector2) - p).normalized().dot(d) > 0.99:
				mouth = e["w"]
		var side := Vector2(-d.y, d.x)
		var at := p + d * (half + WALL * 0.5)
		if mouth <= 0.0:
			if id == "N4" and d.x > 0.5:
				_grate(at, d)
				continue
			_wall_piece(at, d, width + 2 * WALL, y)
		elif mouth < width - 0.01:
			var filler := (width - mouth) * 0.5
			for sgn in [-1.0, 1.0]:
				_wall_piece(at + side * sgn * (mouth * 0.5 + filler * 0.5), d, filler, y)


func _wall_piece(at: Vector2, normal: Vector2, length: float, y: float) -> void:
	var size := Vector3(WALL, H + 0.2, length) if absf(normal.x) > 0.5 else Vector3(length, H + 0.2, WALL)
	StationBuilder.box(self, size, Vector3(at.x, y + H * 0.5, at.y), StationBuilder.surface("concrete_old"), true)


## The K cable on the right-hand wall of every tunnel, with a brass tag every 15 m.
func _cable() -> void:
	var b := StationBuilder
	var cable := b.paint(Color(0.06, 0.06, 0.06), 0.6, 0.2)
	var brass := b.paint(Color(0.72, 0.62, 0.2), 0.5, 0.6)
	for e in _edges:
		var pa: Vector2 = _nodes[e["a"]]
		var pb: Vector2 = _nodes[e["b"]]
		var dir := (pb - pa).normalized()
		var side := Vector2(-dir.y, dir.x)
		var off := side * (float(e["w"]) * 0.5 - 0.09)
		var a := _v3(pa + off, _y(e["a"]) + 2.15)
		var c := _v3(pb + off, _y(e["b"]) + 2.15)
		_rod(a, c, 0.045, cable)
		var length := pa.distance_to(pb)
		var at := 7.5
		while at < length - 2.0:
			var p := pa.lerp(pb, at / length) + off - side * 0.06
			var y := lerpf(_y(e["a"]), _y(e["b"]), at / length) + 2.03
			var tag := b.box(self, Vector3(0.16, 0.07, 0.005) if absf(dir.x) > 0.5 else Vector3(0.005, 0.07, 0.16), Vector3(p.x, y, p.y), brass)
			tag.set_meta("qa_float_ok", true)
			at += 15.0


func _rod(a: Vector3, c: Vector3, radius: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(c)
	mesh.radial_segments = 8
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)
	mi.position = (a + c) * 0.5
	var dir := (c - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	mi.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	mi.set_meta("qa_float_ok", true)


# ---------------------------------------------------------------- places

func _dress() -> void:
	var b := StationBuilder
	# Red emergency lamps still burn at the first two junctions; the rest of the gallery is dark.
	for id in ["N0", "N1", "N3"]:
		if _nodes.has(id):
			var p: Vector2 = _nodes[id]
			var lamp := b.box(self, Vector3(0.14, 0.08, 0.14), Vector3(p.x, level + H - 0.04, p.y), b.emissive(Color(1.0, 0.18, 0.1), 2.5))
			lamp.set_meta("qa_attach", self)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.25, 0.15)
			light.light_energy = 0.55
			light.omni_range = 7.0
			light.position = Vector3(p.x, level + H - 0.3, p.y)
			add_child(light)
	# The K cells: battery crates against the end wall of the west branch, a charging socket.
	var cells: Dictionary = data.get("cells", {})
	if _nodes.has(str(cells.get("node", ""))):
		var p: Vector2 = _nodes[str(cells["node"])]
		# The battery bank against the branch's end wall, its cells facing the robot; the control
		# box (meter, status lamp, charging socket) on its north end.
		var bank := K_CELLS.instantiate() as Node3D
		bank.position = Vector3(p.x - width * 0.5 + 0.295, level, p.y)
		bank.rotation_degrees.y = 90.0
		add_child(bank)
		var lamp_mat := b.emissive(UiTheme.AMBER, 2.0)
		_cells_lamp = MeshInstance3D.new()
		var lens := SphereMesh.new()
		lens.radius = 0.022
		lens.height = 0.03
		_cells_lamp.mesh = lens
		_cells_lamp.material_override = lamp_mat
		_cells_lamp.rotation_degrees.x = 90.0
		_cells_lamp.position = bank.position + Vector3(0.0, 0.72, 0.705)
		_cells_lamp.set_meta("qa_attach", bank)
		add_child(_cells_lamp)
		b.stencil(self, "K", Vector3(p.x - width * 0.5 + 0.01, level + 1.6, p.y), Vector3(1, 0, 0), 60)
	# The collapse at the end of the plan's route: the ceiling came down in slabs.
	if _nodes.has("N5"):
		var p: Vector2 = _nodes["N5"]
		var rubble := COLLAPSE.instantiate() as Node3D
		rubble.position = Vector3(p.x, level, p.y - 0.35)
		rubble.rotation_degrees.y = 12.0
		rubble.set_meta("qa_embed_ok", true)   # its slabs run into the walls they fell from
		add_child(rubble)
		var heap := b.box(self, Vector3(2.2, 1.2, 1.6), Vector3(p.x, level + 0.6, p.y - 0.35), b.surface("concrete_old"), true)
		heap.visible = false   # what the robot runs into
	_build_platform()


## The Aurora metro grate: steel bars across the end of the east branch, and through them the
## platform (with Teo's group on it, if they made it there in chapter 3).
func _grate(at: Vector2, normal: Vector2) -> void:
	var grate := GRATE.instantiate() as Node3D
	grate.position = Vector3(at.x, level, at.y)
	grate.rotation_degrees.y = rad_to_deg(atan2(normal.x, normal.y))   # its face along the tunnel
	grate.set_meta("qa_embed_ok", true)   # its frame is anchored in the tunnel walls
	add_child(grate)
	var blocker := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, H, width)
	shape.shape = box
	blocker.add_child(shape)
	blocker.position = Vector3(at.x, level + H * 0.5, at.y)
	add_child(blocker)


func _build_platform() -> void:
	if not _nodes.has("N4"):
		return
	var b := StationBuilder
	var p: Vector2 = _nodes["N4"] + Vector2(width * 0.5 + 0.4, 0)
	b.box(self, Vector3(12.0, 0.2, 6.0), Vector3(p.x + 6.0, level - 0.1, p.y), b.surface("sidewalk"))
	b.box(self, Vector3(12.0, 0.2, 6.0), Vector3(p.x + 6.0, level + 3.6, p.y), b.surface("concrete_old"))
	b.box(self, Vector3(12.0, 3.7, 0.2), Vector3(p.x + 6.0, level + 1.75, p.y - 3.0), b.surface("wall_block"))
	b.box(self, Vector3(12.0, 3.7, 0.2), Vector3(p.x + 6.0, level + 1.75, p.y + 3.0), b.surface("wall_block"))
	var light := OmniLight3D.new()   # the platform's own emergency strip, warm and dim
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 0.9
	light.omni_range = 9.0
	light.position = Vector3(p.x + 4.0, level + 3.0, p.y)
	add_child(light)
	var in_metro := Sim.sim != null and str(Sim.sim.world.flag("carry.m03")) in ["aurora", "viaduto"]
	if not in_metro:
		return
	# Teo and his people (the Aurora set's own cast, with the operator's clips): waiting, breathing,
	# looking round, each at a different moment of the clip.
	var cast: Array[PackedScene] = [AuroraStreet.TEO, AuroraStreet.SURVIVORS[0], AuroraStreet.SURVIVORS[1]]
	var specs := [[Vector3(p.x + 2.2, level, p.y - 0.6), -80.0], [Vector3(p.x + 3.1, level, p.y + 0.9), -110.0], [Vector3(p.x + 4.4, level, p.y - 1.5), -95.0]]
	for i in specs.size():
		var holder := Node3D.new()
		holder.position = specs[i][0]
		holder.rotation_degrees.y = specs[i][1]
		add_child(holder)
		var model := cast[i].instantiate() as Node3D
		model.rotation_degrees.y = 180.0
		holder.add_child(model)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			var anim := players[0] as AnimationPlayer
			AuroraStreet._borrow_clips(model, anim)
			# Standing about, breathing (the operator's own Meshy idle: its old "Long_Breathe" clip went
			# with the Meshy poses, and they stood in their bind pose; autoplay 17/10).
			const CLIP := "Idle_9"
			if anim.has_animation(CLIP):
				anim.get_animation(CLIP).loop_mode = Animation.LOOP_LINEAR
				anim.play(CLIP)
				anim.seek(anim.get_animation(CLIP).length * (0.15 + 0.3 * i), true)


## Lab 49/K: a concrete room under the city, lit and recently used. A second RK-7 console (the
## station's own model) with its screen on, a chair turned to it, the master tape on the desk, tape
## racks, and a projector aimed at a screen on the far wall.
func _lab(door: Vector2) -> void:
	var b := StationBuilder
	var c := Vector2(door.x, door.y - LAB_SIZE.y * 0.5)
	var hx := LAB_SIZE.x * 0.5
	var hz := LAB_SIZE.y * 0.5
	var wall := b.surface("wall_plaster")
	# (No two faces in one plane: the floor sits 4 mm under the gallery's at the threshold, floor and
	# ceiling stop a centimetre inside the walls' outer faces, the north wall runs into the sides.)
	b.box(self, Vector3(LAB_SIZE.x + 0.38, 0.2, LAB_SIZE.y + 0.38), Vector3(c.x, level - 0.104, c.y), b.surface("floor_painted"), true)
	b.box(self, Vector3(LAB_SIZE.x + 0.38, 0.2, LAB_SIZE.y + 0.38), Vector3(c.x, level + 3.1, c.y), b.surface("ceiling"), true)
	b.box(self, Vector3(WALL, 3.2, LAB_SIZE.y), Vector3(c.x - hx - 0.1, level + 1.5, c.y), wall, true)
	b.box(self, Vector3(WALL, 3.2, LAB_SIZE.y), Vector3(c.x + hx + 0.1, level + 1.5, c.y), wall, true)
	b.box(self, Vector3(LAB_SIZE.x + 0.4, 3.2, WALL), Vector3(c.x, level + 1.5, c.y - hz - 0.1), wall, true)
	var gap := width * 0.5 + 0.01
	for sgn in [-1.0, 1.0]:   # north wall, with the gallery's mouth in the middle
		var piece := hx - gap + 0.01
		b.box(self, Vector3(piece, 3.2, WALL), Vector3(c.x + sgn * (gap + piece * 0.5), level + 1.5, door.y + 0.1), wall, true)
	b.box(self, Vector3(width + 0.04, 3.19 - H, WALL - 0.01), Vector3(c.x, level + H + (3.19 - H) * 0.5, door.y + 0.1), wall, true)
	b.stencil(self, "LAB 49/K", Vector3(c.x, level + 2.75, door.y - 0.02), Vector3(0, 0, -1), 56)
	# Fluorescent tubes, on.
	for x in [-2.4, 2.4]:
		var tube := b.box(self, Vector3(1.2, 0.05, 0.12), Vector3(c.x + x, level + 2.96, c.y), b.emissive(Color(0.86, 0.94, 1.0), 4.0))
		tube.set_meta("qa_attach", self)
		var light := OmniLight3D.new()
		light.light_color = Color(0.86, 0.94, 1.0)
		light.light_energy = 1.3
		light.omni_range = 7.0
		light.shadow_enabled = true
		light.position = Vector3(c.x + x, level + 2.7, c.y)
		add_child(light)
	# The second RK-7 console, against the west part of the south wall, facing the door.
	var targets: Dictionary = data.get("targets", {})
	var console_at: Vector3 = _target(targets, "lab_console", Vector3(c.x - 3.6, level + 1.0, c.y - 3.2))
	var console := RADIO.instantiate() as Node3D
	console.position = Vector3(console_at.x, level, c.y - hz + 0.45)
	add_child(console)
	_solid(console)
	var screen_text := Label3D.new()
	screen_text.text = StoryText.fill(tr("lab.console_screen"))
	screen_text.font = UiTheme.mono()
	screen_text.font_size = 28
	screen_text.pixel_size = 0.0011
	screen_text.modulate = UiTheme.PHOSPHOR
	screen_text.outline_size = 0
	# On the console's left screen (its measured glass: dev/fit_overlays), tilted with it.
	screen_text.pixel_size = 0.0007
	screen_text.position = console.position + Vector3(-0.433, 1.065, -0.082) + Vector3(0.0, 0.283, 0.959) * 0.004
	screen_text.rotation_degrees.x = -16.4
	add_child(screen_text)
	_solid(Kit.place(self, "SchoolChair_01", Vector3(console_at.x - 0.8, level, c.y - hz + 1.4), 125.0))   # pushed back from the console
	var tape_at: Vector3 = _target(targets, "lab_tape", console_at + Vector3(1.2, 0, 0.5))
	_tape = MASTER_TAPE.instantiate() as Node3D
	_tape.position = Vector3(tape_at.x, level + 0.79, tape_at.z)
	_tape.rotation_degrees.y = 15.0
	add_child(_tape)
	_solid(Kit.place(self, "metal_office_desk", Vector3(tape_at.x + 0.2, level, tape_at.z - 0.35), 0.0))
	# Tape racks along the west wall.
	for z in [c.y - 1.8, c.y + 0.6]:
		_solid(Kit.place(self, "worn_metal_rack", Vector3(c.x - hx + 0.35, level, z), 90.0))
	# Projector on a cart and the screen on the south wall's east half.
	var proj_at: Vector3 = _target(targets, "lab_projector", Vector3(c.x + 3.6, level + 1.1, c.y - 3.2))
	_solid(Kit.place(self, "tool_cart", Vector3(proj_at.x, level, c.y + 0.6), 180.0))
	var projector := PROJECTOR.instantiate() as Node3D
	projector.position = Vector3(proj_at.x, level + 0.94, c.y + 0.6)
	projector.rotation_degrees.y = 180.0   # its lens towards the screen
	add_child(projector)
	_carousel = Console.joint(projector, "carousel")
	_screen = b.box(self, Vector3(2.2, 1.3, 0.03), Vector3(proj_at.x, level + SCREEN_Y, c.y - hz + 0.04), b.emissive(Color(0.9, 0.9, 0.86), 0.0))
	_screen.set_meta("qa_attach", self)
	_slides = Label3D.new()
	_slides.font = UiTheme.stencil()
	_slides.font_size = 54
	_slides.pixel_size = 0.0028
	_slides.modulate = Color(0.08, 0.08, 0.1)
	_slides.outline_size = 0
	_slides.width = 700.0
	_slides.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slides.position = Vector3(proj_at.x, level + SCREEN_Y, c.y - hz + 0.07)
	_slides.visible = false
	add_child(_slides)
	_slide_y = _slides.position.y
	# The name gets its own line, about three times the text's height: read on the robot's feed at
	# 720p from the doorway (the slide's small type was a blur, and the name is the night's reveal).
	_slide_name = _slides.duplicate() as Label3D
	_slide_name.font_size = 130
	_slide_name.width = 760.0
	_slide_name.position.y = _slide_y - 0.14
	add_child(_slide_name)
	_projector_light = SpotLight3D.new()
	_projector_light.light_color = Color(0.95, 0.95, 1.0)
	_projector_light.light_energy = 0.0
	_projector_light.spot_range = 6.0
	_projector_light.spot_angle = 22.0
	add_child(_projector_light)
	_projector_light.position = Vector3(proj_at.x, level + 1.15, c.y + 0.4)
	_projector_light.look_at(Vector3(proj_at.x, level + SCREEN_Y, c.y - hz), Vector3.UP)
	_lab_breaker(_target(targets, "lab_breaker", Vector3(c.x + hx - 0.4, level + 1.2, c.y + 2.4)), c.x + hx)   # north of the projector cart


## A solid box around a piece of the lab's furniture: the robot bumps into it instead of driving
## through it (the models carry no collision of their own).
func _solid(node: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var n: Node = mi
		while n != self and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b := xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	shape.shape = bs
	body.add_child(shape)
	body.position = box.get_center()
	add_child(body)


## The lab's main breaker on its east wall (Meshy, the handle cut out: dev/articulate). "LabBreaker"
## holds it; turning "Handle" about its X by −60° throws the lever (it hangs down when on).
func _lab_breaker(at: Vector3, wall_x: float) -> void:
	var holder := Node3D.new()
	holder.name = "LabBreaker"
	holder.position = Vector3(wall_x - 0.115, level + 0.9, at.z)
	holder.rotation_degrees.y = -90.0   # its door faces into the lab (west)
	add_child(holder)
	var model := BREAKER.instantiate() as Node3D
	holder.add_child(model)
	var pivot := Console.joint(model, "handle")
	var handle := Node3D.new()
	handle.name = "Handle"
	handle.position = model.transform * pivot.position
	holder.add_child(handle)
	var held := pivot.global_transform
	pivot.get_parent().remove_child(pivot)
	handle.add_child(pivot)
	pivot.global_transform = held


## Chapter 5: the robot (or Hellem) threw the lab's breaker: the handle swings down and the lab goes
## dark, lights, console screen and all.
var _lab_dark: bool = false


func _sync_breaker(sim: Simulation) -> void:
	if not sim.world.is_flag("k.cut.lab"):
		return
	var handle := get_node_or_null("LabBreaker/Handle") as Node3D
	if handle:
		handle.rotation_degrees.x = move_toward(handle.rotation_degrees.x, -60.0, 240.0 * get_process_delta_time())
	if _lab_dark or not _nodes.has("LAB"):
		return
	_lab_dark = true
	var door: Vector2 = _nodes["LAB"]
	var room := Rect2(door.x - LAB_SIZE.x * 0.5 - 0.5, door.y - LAB_SIZE.y - 0.5, LAB_SIZE.x + 1.0, LAB_SIZE.y + 1.0)
	for node in get_children():
		if (node is Light3D or node is Label3D) and room.has_point(Vector2((node as Node3D).position.x, (node as Node3D).position.z)):
			(node as Node3D).visible = false
		elif node is MeshInstance3D and (node as MeshInstance3D).material_override is StandardMaterial3D \
				and ((node as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled \
				and room.has_point(Vector2((node as Node3D).position.x, (node as Node3D).position.z)):
			((node as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.0


func _target(targets: Dictionary, id: String, fallback: Vector3) -> Vector3:
	if not targets.has(id):
		return fallback
	var t: Array = targets[id]
	return Vector3(float(t[0]), float(t[1]), float(t[2]))


# ---------------------------------------------------------------- live state

## Called by the TunnelSet every frame: repeaters on the floor, the cells' lamp, the projector.
func sync(sim: Simulation) -> void:
	_sync_repeaters(sim)
	_sync_breaker(sim)
	if _cells_lamp:
		var on := sim.world.is_flag("robot.on_cells")
		(_cells_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = (3.0 if fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else 0.5) if on else 1.2
	if _tape:   # it leaves the desk when the jaws close on it (the arm takes 1.2 s to get there)
		var taken := sim.world.is_flag("robot.has_tape") or sim.world.is_flag("carry.lab_tape")   # (night 5: it went home)
		if _tape_left < 0.0:
			_tape_left = 0.0 if taken else 1.2
		if taken:
			_tape_left = maxf(0.0, _tape_left - get_process_delta_time())
		_tape.visible = not taken or _tape_left > 0.0
	if _slides:
		var playing := sim.world.is_flag("lab.playing")
		_slides.visible = playing
		_slide_name.visible = false
		_projector_light.light_energy = 2.5 if playing else 0.0
		(_screen.material_override as StandardMaterial3D).emission_energy_multiplier = 1.4 if playing else 0.0
		if playing:
			var left := float(sim.world.flag("lab.play_left")) if sim.world.flag("lab.play_left") != null else 0.0
			var slide := clampi(int((120.0 - left) / 24.0), 0, 4)   # (the cycle protocol before the lead: R3 review)
			_show_slide(tr("lab.slide_%d" % slide))
			if _carousel:   # the tray clicks round one slot per slide
				Console.drive_joint(_carousel, -9.0 * slide, get_process_delta_time(), 6.0)


## A slide's text on the screen; its lines with the operator's name go on the large label below.
func _show_slide(raw: String) -> void:
	var small: Array[String] = []
	var big: Array[String] = []
	for line in raw.split("\n"):
		if line.contains("{operator}"):
			big.append(StoryText.fill(line))
		else:
			small.append(line)
	_slides.text = "\n".join(small)
	_slide_name.text = "\n".join(big)
	_slide_name.visible = not big.is_empty()
	_slide_name.font_size = clampi(int(130.0 * 9.0 / maxf(9.0, _slide_name.text.length())), 72, 130)   # a long name still fits the screen
	_slides.font_size = 80 if _slide_name.visible else 54   # the name slide's own line, readable too
	_slides.position.y = _slide_y + (0.24 if _slide_name.visible else 0.0)


func _sync_repeaters(sim: Simulation) -> void:
	var q := sim.repeater_qualities() if not sim.repeaters.is_empty() else ([] as Array[float])
	var sig := "%s|%s|%s" % [sim.repeaters, q.map(func(v: float) -> bool: return v >= 0.0), _drop_key]
	if sig == _repeater_sig:
		for i in _repeaters.size():
			_blink(_repeaters[i], q[i] >= 0.0)
		return
	_repeater_sig = sig
	var keys: Array = []
	for p: Vector2 in sim.repeaters:
		keys.append(_rep_key(p))
	for i in _repeaters.size():
		var gone := i < _rep_keys.size() and not keys.has(_rep_keys[i])
		if gone and _pick_wait and _pick_ghost == null:
			_pick_ghost = _repeaters[i]   # it stays on the floor until the jaws close on it
		else:
			_repeaters[i].queue_free()
	_repeaters.clear()
	for i in sim.repeaters.size():
		var p: Vector2 = sim.repeaters[i]
		var k: String = keys[i]
		if _drop_key == "?" and not _rep_keys.has(k):
			_drop_key = k
		var prop := _repeater_prop(_rep_at.get(k, Vector3(p.x, level, p.y)))
		prop.visible = k != _drop_key
		_repeaters.append(prop)
	_rep_keys = keys


static func _rep_key(p: Vector2) -> String:
	return "%.2f,%.2f" % [p.x, p.y]


## Before the arm carries one down (RobotConsole): the next new repeater waits for the jaws.
func expect_drop() -> void:
	_drop_key = "?"


## The jaws opened: the repeater stands where they let it go (world space).
func dropped(at: Vector3) -> void:
	if _drop_key != "" and _drop_key != "?":
		var local := to_local(at)
		_rep_at[_drop_key] = Vector3(local.x, level, local.z)
	_drop_key = ""
	_repeater_sig = ""


## Before the arm reaches for one: the repeater taken up stays on the floor until `picked`.
func expect_pick() -> void:
	_pick_wait = true


func picked() -> void:
	if _pick_ghost:
		_pick_ghost.queue_free()
	_pick_ghost = null
	_pick_wait = false


## A dropped repeater (Meshy model) with its status LED and glow, which _blink drives.
func _repeater_prop(at: Vector3) -> Node3D:
	var b := StationBuilder
	var node := Node3D.new()
	node.name = "Repeater"
	node.position = at
	add_child(node)
	node.add_child(REPEATER.instantiate())   # Meshy: steel case, meters, whip antenna
	var led := MeshInstance3D.new()   # over the case's own status lamp, top front
	var lens := SphereMesh.new()
	lens.radius = 0.008
	lens.height = 0.008
	led.mesh = lens
	led.material_override = b.emissive(Color(0.3, 1.0, 0.4), 4.0)
	led.position = Vector3(0.0, 0.25, 0.096)
	led.name = "Led"
	node.add_child(led)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(0.3, 1.0, 0.4)
	glow.light_energy = 0.4
	glow.omni_range = 1.6
	glow.position = Vector3(0, 0.3, 0)
	node.add_child(glow)
	return node


func _blink(node: Node3D, linked: bool) -> void:
	var on := fmod(Time.get_ticks_msec() / 500.0, 2.0) < (1.6 if linked else 0.4)
	var color := Color(0.3, 1.0, 0.4) if linked else Color(1.0, 0.25, 0.15)
	var led := node.get_node("Led") as MeshInstance3D
	var m := led.material_override as StandardMaterial3D
	m.emission = color
	m.emission_energy_multiplier = 4.0 if on else 0.2
	var glow := node.get_node("Glow") as OmniLight3D
	glow.light_color = color
	glow.light_energy = 0.4 if on else 0.05


## The flooded stretch (the robot crawls through it).
func in_water(local: Vector3) -> bool:
	if _water.is_empty() or local.y > level + 1.0:
		return false
	var p := Vector2(local.x, local.z)
	var a: Vector2 = _water["a"]
	var c: Vector2 = _water["b"]
	var ab := c - a
	var t := (p - a).dot(ab) / maxf(ab.length_squared(), 0.0001)
	return t > 0.0 and t < 1.0 and p.distance_to(a + ab * t) < width * 0.5 + 0.2
