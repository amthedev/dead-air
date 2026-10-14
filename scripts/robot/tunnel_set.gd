class_name TunnelSet
extends Node3D
## The service tunnel the robot explores (MISSION_01 §8), in its own world. An L-shaped concrete
## tunnel: 40 m north from the RK-7 hatch, a bend, then 30 m east under the canal. Valve V-3 in an
## alcove before the bend, the VS-N1 junction box and the inspection window on pier P2 after it,
## and flooded water beyond.

const DOCK := Vector3(0, 0, -1.5)
const VALVE := Vector3(-0.82, 0.45, -34.0)   # the handwheel, facing the tunnel
const JUNCTION := Vector3(12.0, 1.0, -41.4)
const PORT := Vector3(22.0, 1.2, -41.45)
const WATER_X := 26.0
const BEND := Vector3(0, 0, -40.0)

var robot: RobotBody
## Meshy (realistic) with their moving parts cut out (Auto Split + dev/articulate): the valve's
## handwheel turns, the junction box's cover swings open on its hinges.
const VALVE_MODEL := preload("res://assets/models/articulated/valve_v3.scn")
const JUNCTION_MODEL := preload("res://assets/models/articulated/junction_box.scn")

var valve_wheel: Node3D         # the valve (model root)
var handwheel: Node3D           # its handwheel's joint
var junction_cover: Node3D      # VS-N1's cover door joint
var port_shutter: Node3D        # the steel shutter over the inspection window (slides up)
## Chapter 2 (CHAPTER_02 §3, K6): Sala K, reached through a crawl duct off the west wall. The
## retransmitter on its rack, the loop recorder, the battery cells and the K fuse box.
const K_DUCT_Z := -12.0
## The ramp down to Line K leaves Sala K's south wall here (x), as in chapter 4's k_network.
const RAMP_X := -8.4
const GRATE_POINT := Vector3(-1.5, 0.6, K_DUCT_Z)
const RAMP_GATE_POINT := Vector3(RAMP_X, 1.0, -15.0)
const K_RACK := Vector3(-10.9, 1.0, -12.0)
const K_FUSE := Vector3(-9.6, 1.2, -14.5)
var _k_light: OmniLight3D
var _k_lamp: Node3D
## Sala K's rack and fuse (Meshy, realistic): the loop recorder's reels turn while line K lives, and
## the fuse carrier comes out of its holder when K is cut.
const K_RACK_MODEL := preload("res://assets/models/articulated/k_rack.scn")
const K_FUSE_MODEL := preload("res://assets/models/tunnel/k_fuse.glb")
## The carrier in the fuse box's own space (measured: the handle stands 14 cm out of the box's face).
const FUSE_HANDLE := AABB(Vector3(-0.041, 0.27, -0.008), Vector3(0.082, 0.084, 0.153))
const FUSE_PULL := 0.09
var _reels: Array[Node3D] = []
var _reel_angle: float = 0.0
var _fuse_handle: Node3D
## Chapter 4 (CHAPTER_04): the Line K gallery down the ramp in Sala K's south wall.
var line_k: LineKSet


## Built under the station (Station sets these before adding it): the tunnel shares the station's
## world, its environment goes on the robot's feed camera instead of a WorldEnvironment, the robot is
## the station's, and the ceiling opens over the dock for the lift shaft.
var embedded: bool = false
var environment: Environment
const SHAFT := 1.3   # lift well opening over the dock (m)


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.ambient_light_energy = 0.015
	env.fog_enabled = true
	env.fog_density = 0.022
	env.fog_light_color = Color(0.2, 0.22, 0.22)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment = env
	if not embedded:
		var we := WorldEnvironment.new()
		we.environment = env
		add_child(we)
	var b := StationBuilder
	var wet := b.surface("floor_oily")
	var wall := b.surface("concrete_old")
	# Segment A along −Z (x −1.5..1.5), segment B along +X (z −41.5..−38.5).
	b.box(self, Vector3(3.0, 0.2, 42.0), Vector3(0, -0.1, -20.0), wet, true)
	# Ceiling, open over the dock for the lift shaft that comes down from the workshop.
	var h := SHAFT * 0.5
	b.box(self, Vector3(3.0, 0.2, 41.0 + DOCK.z - h), Vector3(0, 2.6, (-41.0 + DOCK.z - h) * 0.5), wall, true)
	b.box(self, Vector3(3.0, 0.2, 1.0 - (DOCK.z + h)), Vector3(0, 2.6, (1.0 + DOCK.z + h) * 0.5), wall, true)
	for side in [-1.0, 1.0]:
		var w := 1.5 - h
		b.box(self, Vector3(w, 0.2, SHAFT), Vector3(side * (h + w * 0.5), 2.6, DOCK.z), wall, true)
	b.box(self, Vector3(0.2, 2.6, 38.5), Vector3(1.6, 1.3, -19.25), wall, true)
	if _has_sala_k():   # Sala K behind the K duct's grate in the west wall, every night (data/locks.json)
		b.box(self, Vector3(0.2, 2.6, 12.45), Vector3(-1.6, 1.3, -5.225), wall, true)
		b.box(self, Vector3(0.2, 2.6, 28.45), Vector3(-1.6, 1.3, -26.775), wall, true)
		b.box(self, Vector3(0.2, 1.3, 1.1), Vector3(-1.6, 1.95, K_DUCT_Z), wall, true)
		_build_sala_k()
		var k: Dictionary = Sim.sim.mission_data().get("k_network", {})
		if not k.is_empty():
			line_k = LineKSet.new()
			line_k.name = "LineK"
			line_k.setup(k)
			add_child(line_k)
	else:
		b.box(self, Vector3(0.2, 2.6, 42.0), Vector3(-1.6, 1.3, -20.0), wall, true)
	b.box(self, Vector3(3.4, 2.6, 0.2), Vector3(0, 1.3, 0.1), wall, true)
	b.box(self, Vector3(32.0, 0.2, 3.0), Vector3(16.0, -0.1, -40.0), wet, true)
	b.box(self, Vector3(32.0, 0.2, 3.0), Vector3(16.0, 2.6, -40.0), wall, true)
	# South wall, with the inspection window's opening cut through it (the canal and pier P2 behind).
	var win_l := PORT.x - 0.6
	var win_r := PORT.x + 0.6
	var win_b := PORT.y - 0.4
	var win_t := PORT.y + 0.4
	for spec in [[Vector3(win_l + 1.6, 2.6, 0.2), Vector3((win_l - 1.6) * 0.5, 1.3, -41.6)],
			[Vector3(32.0 - win_r, 2.6, 0.2), Vector3((win_r + 32.0) * 0.5, 1.3, -41.6)],
			[Vector3(win_r - win_l, win_b, 0.2), Vector3(PORT.x, win_b * 0.5, -41.6)],
			[Vector3(win_r - win_l, 2.6 - win_t, 0.2), Vector3(PORT.x, (win_t + 2.6) * 0.5, -41.6)]]:
		b.box(self, spec[0], spec[1], wall, true).set_meta("qa_float_ok", true)   # the tunnel's shell (as the one piece it was)
	b.box(self, Vector3(30.4, 2.6, 0.2), Vector3(16.8, 1.3, -38.4), wall, true)
	b.box(self, Vector3(0.2, 2.6, 3.0), Vector3(32.0, 1.3, -40.0), wall, true)
	# Pipes along the walls.
	var steel := b.paint(Color(0.2, 0.22, 0.22), 0.5, 0.6)
	b.cylinder(self, 0.08, 40.0, Vector3(1.35, 2.2, -20.0), Vector3(90, 0, 0), steel)
	b.cylinder(self, 0.08, 32.0, Vector3(16.0, 2.2, -38.65), Vector3(0, 0, 90), steel)
	# Dock plate at the hatch.
	b.box(self, Vector3(1.2, 0.012, 1.2), Vector3(DOCK.x, 0.006, DOCK.z), b.paint(Color(0.6, 0.5, 0.15), 0.6))
	# Valve V-3 (Meshy model) on the drain line along the west wall. The line runs on wall brackets
	# at 0.45 m and the valve lies on its side, its stem out into the tunnel: the handwheel stands up
	# facing the robot at its camera's height, so the jaws can be seen turning it (Allan).
	var line_y := 0.45
	var line_x := -1.25
	var bracket := b.surface("pipe")
	b.pipe(self, Vector3(line_x, line_y, -30.0), Vector3(line_x, line_y, -33.75), 0.1)
	b.pipe(self, Vector3(line_x, line_y, -34.25), Vector3(line_x, line_y, -38.0), 0.1)
	for z in [-30.6, -32.8, -35.2, -37.4]:   # brackets: an arm out of the wall and a strap round the pipe
		b.box(self, Vector3(0.26, 0.04, 0.06), Vector3(-1.37, line_y - 0.12, z), bracket)
		b.box(self, Vector3(0.04, 0.16, 0.06), Vector3(-1.48, line_y - 0.06, z), bracket)
		b.cylinder(self, 0.108, 0.04, Vector3(line_x, line_y, z), Vector3(90, 0, 0), b.paint(Color(0.18, 0.18, 0.17), 0.5, 0.7))
	valve_wheel = VALVE_MODEL.instantiate() as Node3D
	# Model: flanges along its X, stem up its Y (flange axis 0.141 m up). Pipe along the tunnel (Z),
	# stem out of the wall (+X).
	valve_wheel.basis = Basis(Vector3.UP, deg_to_rad(90.0)) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	valve_wheel.position = Vector3(line_x - 0.141, line_y, -34.0)
	valve_wheel.set_meta("qa_float_ok", true)   # carried in line by the pipe on its brackets
	add_child(valve_wheel)
	handwheel = Console.joint(valve_wheel, "handwheel")
	b.stencil(self, "V-3", Vector3(-1.39, 1.15, -34.0), Vector3(1, 0, 0), 48)
	# VS-N1 junction box (Meshy model) on the north wall.
	var junction := JUNCTION_MODEL.instantiate() as Node3D
	junction.position = Vector3(JUNCTION.x, 0.62, -41.45)   # its back on the wall
	add_child(junction)
	junction_cover = Console.joint(junction, "cover")
	b.stencil(self, "VS-N1", JUNCTION + Vector3(0, 0.45, 0.1), Vector3(0, 0, 1), 40)
	# Inspection window onto pier P2: a dark glass, and beyond it the cracked pier in murky water.
	# The glass is murky but clear enough to read the pier through (it was an opaque dark slab: the
	# cracks behind it could never be seen); a steel frame round it.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.16, 0.24, 0.22, 0.32)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic_specular = 0.9
	var pane := b.box(self, Vector3(1.2, 0.8, 0.02), PORT, glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var frame := b.paint(Color(0.2, 0.21, 0.2), 0.55, 0.6)
	for spec in [[Vector3(1.32, 0.06, 0.08), Vector3(0, 0.43, 0)], [Vector3(1.32, 0.06, 0.08), Vector3(0, -0.43, 0)],
			[Vector3(0.06, 0.92, 0.08), Vector3(-0.63, 0, 0)], [Vector3(0.06, 0.92, 0.08), Vector3(0.63, 0, 0)]]:
		b.box(self, spec[0], PORT + spec[1], frame)
	# A steel shutter over it, closed until the robot works it (it slides up into the wall).
	port_shutter = Node3D.new()
	port_shutter.name = "PortShutter"
	port_shutter.position = PORT + Vector3(0, 0, 0.06)
	add_child(port_shutter)
	var plate := b.box(port_shutter, Vector3(1.22, 0.82, 0.03), Vector3.ZERO, b.surface("rust"))
	plate.set_meta("qa_float_ok", true)
	for y in [-0.25, 0.0, 0.25]:   # stiffening ribs
		b.box(port_shutter, Vector3(1.2, 0.04, 0.03), Vector3(0, y, 0.03), b.surface("rust")).set_meta("qa_float_ok", true)
	b.box(port_shutter, Vector3(0.16, 0.05, 0.05), Vector3(0, -0.34, 0.05), b.paint(Color(0.15, 0.15, 0.15), 0.5, 0.7)).set_meta("qa_float_ok", true)   # the handle
	var murk := OmniLight3D.new()
	murk.light_color = Color(0.3, 0.45, 0.4)
	murk.light_energy = 1.1
	murk.omni_range = 3.0
	murk.position = PORT + Vector3(0, 0.3, -1.2)
	add_child(murk)
	var pier := b.cylinder(self, 0.9, 4.0, PORT + Vector3(-0.3, 0.6, -2.4), Vector3.ZERO, b.paint(Color(0.32, 0.32, 0.3), 0.9))
	pier.name = "PierP2"
	# The cracks: a jagged branching fracture from the waterline up the pier's face (it was two black
	# bars), projected onto the concrete with a dark wet stain beside it.
	var cracks := Decal.new()
	cracks.texture_albedo = _crack_texture()
	cracks.size = Vector3(1.1, 1.0, 1.5)
	cracks.albedo_mix = 1.0
	cracks.cull_mask = 1
	cracks.position = PORT + Vector3(-0.15, 0.1, -1.5)   # across the window
	cracks.rotation_degrees.x = 90.0   # project along −Z, into the pier's face
	add_child(cracks)
	# The canal bed the piers stand in, seen through the murky window.
	b.box(self, Vector3(14.0, 0.2, 13.0), PORT + Vector3(-1.5, -1.5, -7.0), b.paint(Color(0.05, 0.06, 0.05), 1.0))
	b.cylinder(self, 0.4, 4.0, PORT + Vector3(-2.6, 0.6, -2.6), Vector3.ZERO, b.paint(Color(0.34, 0.34, 0.32), 0.9)).name = "PierW1"
	b.stencil(self, "tunnel.port", PORT + Vector3(0, 0.6, 0.04), Vector3(0, 0, 1), 36)
	# Flooded end.
	var water := b.paint(Color(0.04, 0.07, 0.07), 0.05, 0.3)
	b.box(self, Vector3(6.0, 0.05, 3.0), Vector3(WATER_X + 3.0, 0.25, -40.0), water)
	b.stencil(self, "tunnel.flooded", Vector3(WATER_X - 0.5, 1.6, -38.55), Vector3(0, 0, -1), 36)
	# A dead bulb every ten metres, one still flickering.
	var flicker := OmniLight3D.new()
	flicker.light_color = Color(1.0, 0.7, 0.4)
	flicker.light_energy = 0.4
	flicker.omni_range = 5.0
	flicker.position = Vector3(0, 2.3, -22.0)
	flicker.name = "Flicker"
	add_child(flicker)
	if robot == null:   # standalone (dev views, QA): its own robot on the dock
		robot = RobotBody.new()
		add_child(robot)
		robot.position = DOCK
	robot.tunnel = self


func _process(_delta: float) -> void:
	var f := get_node("Flicker") as OmniLight3D
	f.visible = randf() > 0.08
	_sync_fixtures(_delta)
	if line_k and Sim.sim:
		line_k.sync(Sim.sim)
	if _k_light and Sim.sim:
		var cut := Sim.sim.world.is_flag("k.cut")
		_k_light.visible = not cut and not (RecorderConsole.pulsing(Sim.sim.power.clock_time) and randf() < 0.5)
		if not cut:   # the loop never stops while K lives
			_reel_angle -= 150.0 * _delta
		for i in _reels.size():
			Console.drive_joint(_reels[i], _reel_angle * (1.0 if i == 0 else 0.82), _delta, 30.0)
		if _fuse_handle:
			var unit := float(_fuse_handle.get_meta("unit"))
			var out := float(_fuse_handle.get_meta("rest_z")) + (FUSE_PULL * unit if cut else 0.0)
			_fuse_handle.position.z = move_toward(_fuse_handle.position.z, out, _delta * 0.25 * unit)


## Cuts a moving part out of a one-piece model: the triangles whose centres lie in `box` (the
## model's own space, as instanced) go to a new mesh beside the body's, and leave the body. For a
## part that stands clear of the rest (a fuse carrier out of its holder): nothing to close behind it.
static func _split_part(model: Node3D, box: AABB) -> Node3D:
	var mi := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var xf := Transform3D()
	var n: Node = mi
	while n != null and n is Node3D:
		xf = (n as Node3D).transform * xf
		if n == model:
			break
		n = n.get_parent()
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if index.is_empty():
		index.resize(verts.size())
		for i in verts.size():
			index[i] = i
	var body := PackedInt32Array()
	var part := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var c := xf * ((verts[index[t]] + verts[index[t + 1]] + verts[index[t + 2]]) / 3.0)
		(part if box.has_point(c) else body).append_array([index[t], index[t + 1], index[t + 2]])
	var material := mi.get_active_material(0)
	var pieces: Array[ArrayMesh] = []
	for list in [body, part]:
		var a := arrays.duplicate()
		a[Mesh.ARRAY_INDEX] = list
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, material)
		pieces.append(m)
	mi.mesh = pieces[0]
	var handle := MeshInstance3D.new()
	handle.name = "Part"
	handle.mesh = pieces[1]
	handle.material_override = mi.material_override
	var holder := Node3D.new()   # slides along the model's own +Z (its front)
	holder.transform = model.transform.affine_inverse() * xf * mi.transform.affine_inverse()
	holder.set_meta("rest_z", holder.position.z)
	holder.set_meta("unit", 1.0 / model.transform.basis.get_scale().z)   # metres -> the model's units
	model.add_child(holder)
	handle.transform = mi.transform
	holder.add_child(handle)
	return holder


## The world persists (Allan): Sala K is there every night. On night 1 its duct is closed by a grate
## bolted shut; from night 2 the grate lies kicked in (CHAPTER_02). Not built without a simulation
## (dev views of the bare tunnel).
func _has_sala_k() -> bool:
	return Sim.sim != null


## A lock's state tonight ("open" without a simulation).
func _lock(id: String) -> String:
	return Sim.sim.locks.state(id) if Sim.sim else Locks.OPEN


## Where the ramp to the Line K gallery leaves Sala K's south wall (x span). From night 2 the
## opening is there, its gate chained until night 4; on night 1 the wall is whole.
func _ramp_gap() -> Vector2:
	var k: Dictionary = Sim.sim.mission_data().get("k_network", {}) if Sim.sim else {}
	if k.is_empty():
		if Sim.sim == null or Locks.chapter_index(Sim.sim.mission_id) < Locks.chapter_index("m02"):
			return Vector2.ZERO
		return Vector2(RAMP_X - 0.7, RAMP_X + 0.7)
	var x := float(k["nodes"][str(k["ramp"][0])][0])
	return Vector2(x - 0.7, x + 0.7)


## A steel grate: a frame and upright bars in a vertical plane, centred on `at`, `along` its width
## (the X or Z axis). Solid when `collide` (one thin box over the whole panel).
func _grate_panel(parent: Node3D, at: Vector3, along: Vector3, width: float, height: float, bars: int, collide: bool) -> Node3D:
	var b := StationBuilder
	var rust := b.surface("rust")
	var panel := Node3D.new()
	panel.name = "Grate"
	panel.position = at
	parent.add_child(panel)
	var across := Vector3.UP.cross(along).abs()
	var t := 0.03
	var horiz := along * width + Vector3.UP * 0.04 + across * t
	b.box(panel, horiz, Vector3(0, height * 0.5 - 0.02, 0), rust)
	b.box(panel, horiz, Vector3(0, -height * 0.5 + 0.02, 0), rust)
	b.box(panel, horiz, Vector3.ZERO, rust)
	for i in bars:
		var u := (float(i) / float(bars - 1) - 0.5) * (width - 0.03)
		b.box(panel, along * 0.018 + Vector3.UP * height + across * 0.018, along * u, rust)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = along * width + Vector3.UP * height + across * 0.06
		shape.shape = box
		body.add_child(shape)
		panel.add_child(body)
	return panel


## Night 1: the duct's grate, bolted into the tunnel wall at its four corners (the robot has no bit
## for those bolts; CHAPTER_02's broken grate is how night 2 finds it).
func _build_bolted_grate() -> void:
	var b := StationBuilder
	var panel := _grate_panel(self, Vector3(-1.47, 0.62, K_DUCT_Z), Vector3(0, 0, 1), 1.16, 1.24, 9, true)
	panel.set_meta("qa_embed_ok", true)   # its edges are bolted into the wall's face
	for y in [-0.56, 0.56]:
		for z in [-0.52, 0.52]:
			b.box(panel, Vector3(0.03, 0.05, 0.05), Vector3(0.03, y, z), b.surface("rust"))


## The ramp's gate: chained across the opening until night 4 (the dark mouth of the ramp behind
## it), then swung open against the ramp's east wall, its cut chain on the floor.
func _build_ramp_gate(gap: Vector2, gallery: bool) -> void:
	var b := StationBuilder
	var x := (gap.x + gap.y) * 0.5
	var w := gap.y - gap.x
	if not gallery:   # nights 2–3: only the ramp's first metres, closed by the gate
		var wall := b.surface("concrete_old")
		# Each piece a centimetre short of the faces it meets (no coplanar faces, no overlaps).
		b.box(self, Vector3(w - 0.02, 0.2, 1.87), Vector3(x, -0.1, -16.055), b.surface("floor_oily"), true)
		b.box(self, Vector3(w - 0.02, 0.2, 1.78), Vector3(x, 2.2, -16.1), wall, true)
		for side in [-1.0, 1.0]:
			b.box(self, Vector3(0.2, 2.5, 1.99), Vector3(x + side * (w * 0.5 + 0.1), 1.05, -16.205), wall, true)
		b.box(self, Vector3(w - 0.02, 2.5, 0.2), Vector3(x, 1.05, -17.1), wall, true)
	if _lock("k_ramp_gate") == Locks.LOCKED:
		var gate := _grate_panel(self, Vector3(x, 1.0, -15.1), Vector3(1, 0, 0), w - 0.04, 1.96, 11, true)
		gate.name = "RampGate"
		gate.set_meta("qa_embed_ok", true)   # hung inside the wall's opening
		var steel := b.surface("rust")
		for i in 5:   # the chain round the gate's edge and the jamb, a padlock hanging off it
			var link := b.box(gate, Vector3(0.05, 0.035, 0.012), Vector3(w * 0.5 - 0.06, 0.12 - i * 0.04, 0.05), steel)
			link.rotation_degrees.z = 90.0 if i % 2 == 0 else 0.0
		b.box(gate, Vector3(0.06, 0.07, 0.03), Vector3(w * 0.5 - 0.06, -0.1, 0.06), b.paint(Color(0.55, 0.45, 0.2), 0.4, 0.8))
	else:   # open: swung on its east hinges back against Sala K's east wall, the cut chain on the floor
		var gate := _grate_panel(self, Vector3(gap.y + 0.06, 1.0, -15.0 + (w - 0.04) * 0.5), Vector3(0, 0, 1), w - 0.04, 1.96, 11, false)
		gate.name = "RampGate"
		for i in 4:
			var link := b.box(self, Vector3(0.05, 0.012, 0.035), Vector3(gap.x + 0.5 + i * 0.045, 0.006, -14.85), b.surface("rust"))
			link.rotation_degrees.y = 25.0 * i


func _build_sala_k() -> void:
	var b := StationBuilder
	var floor_mat := b.surface("floor_oily")
	var wall := b.surface("concrete_old")
	# The duct: 6 m long, 1.1 m wide, 1.3 m high.
	b.box(self, Vector3(6.0, 0.2, 1.1), Vector3(-4.6, -0.1, K_DUCT_Z), floor_mat, true)
	b.box(self, Vector3(6.0, 0.2, 1.1), Vector3(-4.6, 1.4, K_DUCT_Z), wall, true)
	for dz in [-0.65, 0.65]:   # side walls end at the tunnel wall and at Sala K's wall
		b.box(self, Vector3(5.7, 1.3, 0.2), Vector3(-4.55, 0.65, K_DUCT_Z + dz), wall, true)
	if _lock("k_duct_grate") == Locks.LOCKED:
		_build_bolted_grate()
	else:
		var grate := b.box(self, Vector3(0.04, 1.0, 1.0), Vector3(-0.85, 0.03, K_DUCT_Z + 0.1), b.surface("rust"))
		grate.rotation_degrees = Vector3(0, 12, 84)   # kicked in, lying on the tunnel floor
	# The room: 4.4 × 6 m, 2.4 m high.
	# Under the walls, not flush with their faces; on the south side it stops where the K ramp starts
	# (−15.11): reaching 4 cm further, its edge stood 1 cm proud of the ramp and the robot coming up
	# backwards caught on it (Allan: "it can't get up the ramp").
	b.box(self, Vector3(4.7, 0.2, 6.26), Vector3(-9.8, -0.1, -11.98), floor_mat, true)
	b.box(self, Vector3(4.4, 0.2, 6.0), Vector3(-9.8, 2.5, -12.0), wall, true)
	b.box(self, Vector3(0.2, 2.6, 6.0), Vector3(-12.1, 1.2, -12.0), wall, true)
	var gap := _ramp_gap()
	if gap == Vector2.ZERO:
		b.box(self, Vector3(4.8, 2.6, 0.2), Vector3(-9.8, 1.2, -15.1), wall, true)   # corners overlap the side walls
	else:   # chapter 4: the ramp down to the K gallery opens in this wall
		b.box(self, Vector3(gap.x + 12.2, 2.6, 0.2), Vector3((gap.x - 12.2) * 0.5, 1.2, -15.1), wall, true)
		b.box(self, Vector3(-7.4 - gap.y, 2.6, 0.2), Vector3((gap.y - 7.4) * 0.5, 1.2, -15.1), wall, true)
		var lintel := b.box(self, Vector3(gap.y - gap.x, 0.5, 0.2), Vector3((gap.x + gap.y) * 0.5, 2.35, -15.1), wall, true)
		lintel.set_meta("qa_embed_ok", true)   # the ramp's roof runs into it, inside the wall (unseen)
		b.stencil(self, "tunnel.k_ramp", Vector3((gap.x + gap.y) * 0.5, 2.2, -14.98), Vector3(0, 0, 1), 32)
		_build_ramp_gate(gap, Sim.sim.mission_data().has("k_network"))
	b.box(self, Vector3(4.8, 2.6, 0.2), Vector3(-9.8, 1.2, -8.9), wall, true)
	b.box(self, Vector3(0.2, 2.6, 2.45), Vector3(-7.5, 1.2, -13.775), wall, true)
	b.box(self, Vector3(0.2, 2.6, 2.45), Vector3(-7.5, 1.2, -10.225), wall, true)
	b.box(self, Vector3(0.2, 1.2, 1.1), Vector3(-7.5, 1.9, K_DUCT_Z), wall, true)
	# The rack: the retransmitter, the loop recorder (its reels turn) and its batteries.
	var rack := K_RACK_MODEL.instantiate() as Node3D
	rack.name = "KRack"
	rack.position = Vector3(-11.64, 0, K_DUCT_Z)
	rack.rotation_degrees.y = 90.0   # its front into the room
	add_child(rack)
	for reel in ["reel_left", "reel_right"]:
		var pivot := Console.joint(rack, reel)
		if pivot:
			_reels.append(pivot)
	b.stencil(self, "tunnel.k_rack", Vector3(-11.98, 2.2, K_DUCT_Z), Vector3(1, 0, 0), 40)
	# The counter nobody explains (HISTORIA §2): one step per night, seven in all.
	var cycle := b.stencil(self, "tunnel.k_cycle", Vector3(-11.98, 1.98, K_DUCT_Z), Vector3(1, 0, 0), 28)
	cycle.text = tr("tunnel.k_cycle") % int(Sim.sim.mission_data().get("day", 4))
	cycle.modulate = Color(0.78, 0.25, 0.18, 0.9)
	# Battery cells and the cables to the rack and up to the station.
	# Battery cells: military crates (1.8 × 1.0 × 0.3 m) on the floor by the west wall.
	Kit.place(self, "old_military_crate", Vector3(-11.32, 0, -14.0), 90.0)
	Kit.place(self, "old_military_crate", Vector3(-10.25, 0, -14.0), 90.0)
	Kit.place(self, "old_military_crate", Vector3(-11.32, 0, -10.15), 90.0)
	b.pipe(self, Vector3(-11.3, 0.026, -13.05), Vector3(-11.35, 0.026, -12.66), 0.025)   # on the floor, cells to the rack's side
	b.pipe(self, Vector3(-11.9, 1.9, -12.6), Vector3(-11.9, 2.4, -12.6), 0.03)
	b.pipe(self, Vector3(-11.9, 2.35, -12.6), Vector3(-7.6, 2.35, -12.6), 0.03)
	# Someone sat here, facing the rack, listening.
	Kit.place(self, "SchoolChair_01", Vector3(-10.3, 0, -11.3), -100.0)
	Kit.place(self, "office_notepads", Vector3(-11.3, 0.301, -14.2), 70.0).position.y = 0.301
	# Fuse box on the north wall: pulling K's fuse is the "cut" ending.
	var fuse := K_FUSE_MODEL.instantiate() as Node3D
	_fuse_handle = _split_part(fuse, FUSE_HANDLE)
	fuse.position = Vector3(K_FUSE.x, 0.7, -14.865)
	add_child(fuse)
	b.stencil(self, "tunnel.k_fuse", K_FUSE + Vector3(0, 0.75, -0.4), Vector3(0, 0, 1), 32)
	# K has its own power: a caged lamp still burns, red.
	_k_lamp = Kit.place(self, "caged_hanging_light", Vector3(-9.4, 1.6, -12.9), 0.0)   # along the room: clear of the robot's view
	_k_lamp.position.y = 2.4   # its origin is the top of the chains: hung from the ceiling
	for mi in _k_lamp.find_children("*", "MeshInstance3D", true, false):   # its housing would shade its own light off the floor
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_k_light = OmniLight3D.new()
	_k_light.light_color = Color(1.0, 0.25, 0.18)
	_k_light.light_energy = 0.9
	_k_light.omni_range = 5.5
	_k_light.shadow_enabled = true
	_k_light.position = Vector3(-9.4, 1.95, -12.9)
	add_child(_k_light)


## Distance travelled along the tunnel from the hatch, and the number of bends in between.
func path_info(global_p: Vector3) -> Array:
	var p := to_local(global_p)
	if p.y > 1.5:   # still up in the shaft or the workshop: right by the hatch
		return [0.0, 0]
	if p.x < -1.5 and p.z > BEND.z + 1.5:   # in the K duct or Sala K: one turn off the tunnel
		return [absf(K_DUCT_Z) + (-1.5 - p.x), 1]
	if p.z > BEND.z + 1.5:
		return [absf(p.z), 0]
	return [absf(BEND.z) + maxf(0.0, p.x), 1]


## The target the robot can act on from here, if any.
func target_near(global_p: Vector3, global_facing: Vector3) -> String:
	var p := to_local(global_p)
	var facing := (global_basis.inverse() * global_facing).normalized()
	var targets := [["valve_v3", VALVE], ["junction_vs_n1", JUNCTION], ["inspection_port", PORT]]
	if _k_light:   # Sala K: past the grate (bolted on night 1: the grate itself answers)
		if _lock("k_duct_grate") == Locks.LOCKED:
			targets.append(["k_duct_grate", GRATE_POINT])
		else:
			targets.append(["sala_k_rack", K_RACK])
			targets.append(["sala_k_fuse", K_FUSE])
			if _ramp_gap() != Vector2.ZERO and _lock("k_ramp_gate") == Locks.LOCKED:
				targets.append(["k_ramp_gate", RAMP_GATE_POINT])
	if line_k:   # chapter 4: the cells and the lab (taken once: the tape)
		var k_targets: Dictionary = line_k.data.get("targets", {})
		for id in k_targets:
			if id == "lab_tape" and (Sim.sim.world.is_flag("robot.has_tape") or Sim.sim.world.is_flag("carry.lab_tape")):
				continue
			var t: Array = k_targets[id]
			targets.append([id, Vector3(float(t[0]), float(t[1]), float(t[2]))])
	for spec in targets:
		var to: Vector3 = spec[1] - p
		if absf(to.y) > 2.5:
			continue   # another level (the gallery runs under the service tunnel)
		to.y = 0.0
		if to.length() < 1.8 and facing.dot(to.normalized()) > 0.6:
			return spec[0]
	return ""


## A fracture in concrete: a jagged trunk climbing from the bottom edge, splitting into branches
## that thin out, drawn dark with a faint damp halo (alpha), seeded so it is the same every run.
static func _crack_texture() -> Texture2D:
	var w := 256
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2049
	var stack: Array = [[Vector2(w * 0.55, h - 2.0), Vector2(0, -1), 17.0, 0]]   # wide enough to read on a 640-line feed
	while not stack.is_empty():
		var c: Array = stack.pop_back()
		var p: Vector2 = c[0]
		var dir: Vector2 = c[1]
		var width: float = c[2]
		var depth: int = c[3]
		var length := h * 1.1 if depth == 0 else rng.randf_range(70.0, 160.0) / (1.0 + depth * 0.5)   # the trunk runs the full height
		var walked := 0.0
		while walked < length and width > 0.6 and p.y > 4.0:
			dir = dir.rotated(rng.randf_range(-0.55, 0.55)).lerp(Vector2(0, -1), 0.18).normalized()
			var step := rng.randf_range(4.0, 9.0)
			var q := p + dir * step
			_stroke(img, p, q, width)
			p = q
			walked += step
			width *= 0.985
			if depth < 3 and rng.randf() < 0.06:
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				stack.append([p, dir.rotated(side * rng.randf_range(0.5, 1.1)), width * 0.6, depth + 1])
		if depth == 0 and p.y > 30.0:   # the trunk carries on past its first run
			stack.append([p, Vector2(0, -1), width * 0.8, 1])
	img.flip_y()   # the decal maps the image's top to the bottom: the trunk rises from the waterline
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _stroke(img: Image, a: Vector2, b: Vector2, width: float) -> void:
	var n := int(ceil(a.distance_to(b)))
	for k in n + 1:
		var c := a.lerp(b, float(k) / maxf(n, 1))
		var r := int(ceil(width * 2.2))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var px := Vector2i(int(c.x) + dx, int(c.y) + dy)
				if px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
					continue
				var d := Vector2(dx, dy).length()
				var core := clampf(width * 0.5 + 0.5 - d, 0.0, 1.0)   # the open crack
				var halo := clampf(1.0 - d / (width * 2.2), 0.0, 1.0) * 0.28   # damp edge
				var old := img.get_pixelv(px)
				var alpha := maxf(old.a, maxf(core, halo))
				var v := lerpf(0.09, 0.015, core)
				img.set_pixelv(px, Color(minf(old.r if old.a > 0.0 else 1.0, v), minf(old.g if old.a > 0.0 else 1.0, v), minf(old.b if old.a > 0.0 else 1.0, v * 0.9), alpha))


## What the robot works it moves itself, with the jaws (RobotBody.crank / pull): the valve's
## handwheel, VS-N1's cover, the inspection shutter. What was already done when the tunnel was built
## (a save) shows done.
const WHEEL_OPEN := 480.0       # degrees: four strokes of the arm, a turn and a third (anticlockwise, seen from the tunnel)
const COVER_OPEN := -105.0
const SHUTTER_UP := 0.86
const SHUTTER_PULLED := 0.3     # how far the jaws lift it before its counterweight takes over
var wheel_angle: float = 0.0
var cover_angle: float = 0.0
var shutter_lift: float = 0.0
var _seen_closed := {}           # fixture -> it was closed while this tunnel stood (the arm opens it)


func _sync_fixtures(delta: float) -> void:
	var sim := Sim.sim
	if sim == null:
		return
	if handwheel:
		if str(sim.world.fact("tunel.valvula_v3")) != "aberta":
			wheel_angle = 0.0
			_seen_closed["valve"] = true
		elif not _seen_closed.has("valve"):
			wheel_angle = WHEEL_OPEN
		Console.drive_joint(handwheel, wheel_angle, delta, 25.0)
	if junction_cover:
		if not sim.world.is_flag("robot.junction"):
			cover_angle = 0.0
			_seen_closed["cover"] = true
		elif not _seen_closed.has("cover"):
			cover_angle = COVER_OPEN
		Console.drive_joint(junction_cover, cover_angle, delta, 25.0)
	if port_shutter:
		if not sim.world.is_flag("robot.inspection"):
			shutter_lift = 0.0
			_seen_closed["shutter"] = true
		elif not _seen_closed.has("shutter") or shutter_lift >= SHUTTER_PULLED - 0.01:
			shutter_lift = move_toward(shutter_lift, SHUTTER_UP, delta * 0.45)   # the counterweight
		port_shutter.position.y = PORT.y + shutter_lift


## Where the jaws grip each fixture (world space).
func wheel_centre() -> Vector3:
	return handwheel.global_position if handwheel else to_global(VALVE)


## The handwheel's axle in world space (the way its joint turns).
func wheel_axis() -> Vector3:
	return (handwheel.get_parent_node_3d().global_basis * (handwheel.get_meta("axis") as Vector3)).normalized()


func cover_latch(angle: float) -> Vector3:
	var rest: Transform3D = junction_cover.get_meta("rest", junction_cover.transform)
	var axis: Vector3 = (junction_cover.get_meta("axis") as Vector3).normalized()
	var xf := junction_cover.get_parent_node_3d().global_transform * Transform3D(Basis(axis, deg_to_rad(angle)) * rest.basis, rest.origin)
	return xf * Vector3(0.112, 0.0, 0.022)


func shutter_handle(lift: float) -> Vector3:
	return to_global(PORT + Vector3(0, -0.34 + lift, 0.11))
