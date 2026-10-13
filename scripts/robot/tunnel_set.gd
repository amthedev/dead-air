class_name TunnelSet
extends Node3D
## The service tunnel the robot explores (MISSION_01 §8), in its own world. An L-shaped concrete
## tunnel: 40 m north from the RK-7 hatch, a bend, then 30 m east under the canal. Valve V-3 in an
## alcove before the bend, the VS-N1 junction box and the inspection window on pier P2 after it,
## and flooded water beyond.

const DOCK := Vector3(0, 0, -1.5)
const VALVE := Vector3(-1.1, 0.9, -34.0)
const JUNCTION := Vector3(12.0, 1.0, -41.4)
const PORT := Vector3(22.0, 1.2, -41.45)
const WATER_X := 26.0
const BEND := Vector3(0, 0, -40.0)

var robot: RobotBody
const VALVE_MODEL := preload("res://assets/models/tunnel/valve_v3.glb")
const JUNCTION_MODEL := preload("res://assets/models/tunnel/junction_box.glb")

var valve_wheel: Node3D
## Chapter 2 (CHAPTER_02 §3, K6): Sala K, reached through a crawl duct off the west wall. The
## retransmitter on its rack, the loop recorder, the battery cells and the K fuse box.
const K_DUCT_Z := -12.0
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
	if _has_sala_k():   # chapter 2: a broken grate in the west wall opens onto the K duct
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
	b.box(self, Vector3(33.6, 2.6, 0.2), Vector3(15.2, 1.3, -41.6), wall, true)
	b.box(self, Vector3(30.4, 2.6, 0.2), Vector3(16.8, 1.3, -38.4), wall, true)
	b.box(self, Vector3(0.2, 2.6, 3.0), Vector3(32.0, 1.3, -40.0), wall, true)
	# Pipes along the walls.
	var steel := b.paint(Color(0.2, 0.22, 0.22), 0.5, 0.6)
	b.cylinder(self, 0.08, 40.0, Vector3(1.35, 2.2, -20.0), Vector3(90, 0, 0), steel)
	b.cylinder(self, 0.08, 32.0, Vector3(16.0, 2.2, -38.65), Vector3(0, 0, 90), steel)
	# Dock plate at the hatch.
	b.box(self, Vector3(1.2, 0.012, 1.2), Vector3(DOCK.x, 0.006, DOCK.z), b.paint(Color(0.6, 0.5, 0.15), 0.6))
	# Valve V-3 (Meshy model) on the drain line along the west wall; the whole valve shudders when
	# the robot works the wheel.
	# The drain line runs into the valve from both sides, on concrete saddles.
	b.pipe(self, Vector3(-1.25, 0.25, -30.0), Vector3(-1.25, 0.25, -33.6), 0.11)
	b.pipe(self, Vector3(-1.25, 0.25, -34.4), Vector3(-1.25, 0.25, -38.0), 0.11)
	for z in [-30.4, -32.9, -35.1, -37.6]:
		b.box(self, Vector3(0.32, 0.14, 0.22), Vector3(-1.25, 0.07, z), b.surface("concrete_old"))
	valve_wheel = VALVE_MODEL.instantiate() as Node3D
	valve_wheel.position = Vector3(-1.25, 0.0, -34.0)
	valve_wheel.rotation_degrees.y = 90.0
	add_child(valve_wheel)
	b.stencil(self, "V-3", VALVE + Vector3(0.36, 0.45, 0), Vector3(1, 0, 0), 48)
	# VS-N1 junction box (Meshy model) on the north wall.
	var junction := JUNCTION_MODEL.instantiate() as Node3D
	junction.position = Vector3(JUNCTION.x, 0.75, -41.48)
	add_child(junction)
	b.stencil(self, "VS-N1", JUNCTION + Vector3(0, 0.45, 0.1), Vector3(0, 0, 1), 40)
	# Inspection window onto pier P2: a dark glass, and beyond it the cracked pier in murky water.
	b.box(self, Vector3(1.2, 0.8, 0.05), PORT, b.paint(Color(0.05, 0.08, 0.08), 0.1, 0.0))
	var murk := OmniLight3D.new()
	murk.light_color = Color(0.3, 0.45, 0.4)
	murk.light_energy = 0.6
	murk.omni_range = 3.0
	murk.position = PORT + Vector3(0, 0.3, -1.2)
	add_child(murk)
	var pier := b.cylinder(self, 0.9, 4.0, PORT + Vector3(-0.3, 0.6, -2.4), Vector3.ZERO, b.paint(Color(0.32, 0.32, 0.3), 0.9))
	pier.name = "PierP2"
	for spec in [[Vector3(0.06, 2.4, 0.06), Vector3(0.0, 0.8, -1.52), 18.0], [Vector3(0.05, 1.2, 0.05), Vector3(-0.35, 0.3, -1.55), -30.0]]:
		var crack := b.box(self, spec[0], PORT + spec[1], b.paint(Color(0.02, 0.02, 0.02), 1.0))   # cracks drawn on the pier
		crack.rotation_degrees = Vector3(0, 0, spec[2])
		crack.set_meta("qa_embed_ok", true)
		crack.set_meta("qa_float_ok", true)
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


func _has_sala_k() -> bool:
	return Sim.sim != null and ((Sim.sim.mission_data().get("robot_targets", {}) as Dictionary).has("sala_k_rack")
		or Sim.sim.mission_data().has("k_network"))


## Where the ramp to the Line K gallery leaves Sala K's south wall (x span), if there is one.
func _ramp_gap() -> Vector2:
	var k: Dictionary = Sim.sim.mission_data().get("k_network", {}) if Sim.sim else {}
	if k.is_empty():
		return Vector2.ZERO
	var x := float(k["nodes"][str(k["ramp"][0])][0])
	return Vector2(x - 0.7, x + 0.7)


func _build_sala_k() -> void:
	var b := StationBuilder
	var floor_mat := b.surface("floor_oily")
	var wall := b.surface("concrete_old")
	# The duct: 6 m long, 1.1 m wide, 1.3 m high.
	b.box(self, Vector3(6.0, 0.2, 1.1), Vector3(-4.6, -0.1, K_DUCT_Z), floor_mat, true)
	b.box(self, Vector3(6.0, 0.2, 1.1), Vector3(-4.6, 1.4, K_DUCT_Z), wall, true)
	for dz in [-0.65, 0.65]:   # side walls end at the tunnel wall and at Sala K's wall
		b.box(self, Vector3(5.7, 1.3, 0.2), Vector3(-4.55, 0.65, K_DUCT_Z + dz), wall, true)
	var grate := b.box(self, Vector3(0.04, 1.0, 1.0), Vector3(-0.85, 0.03, K_DUCT_Z + 0.1), b.surface("rust"))
	grate.rotation_degrees = Vector3(0, 12, 84)   # kicked in, lying on the tunnel floor
	# The room: 4.4 × 6 m, 2.4 m high.
	b.box(self, Vector3(4.7, 0.2, 6.3), Vector3(-9.8, -0.1, -12.0), floor_mat, true)   # under the walls, not flush with their faces
	b.box(self, Vector3(4.4, 0.2, 6.0), Vector3(-9.8, 2.5, -12.0), wall, true)
	b.box(self, Vector3(0.2, 2.6, 6.0), Vector3(-12.1, 1.2, -12.0), wall, true)
	var gap := _ramp_gap()
	if gap == Vector2.ZERO:
		b.box(self, Vector3(4.8, 2.6, 0.2), Vector3(-9.8, 1.2, -15.1), wall, true)   # corners overlap the side walls
	else:   # chapter 4: the ramp down to the K gallery opens in this wall
		b.box(self, Vector3(gap.x + 12.2, 2.6, 0.2), Vector3((gap.x - 12.2) * 0.5, 1.2, -15.1), wall, true)
		b.box(self, Vector3(-7.4 - gap.y, 2.6, 0.2), Vector3((gap.y - 7.4) * 0.5, 1.2, -15.1), wall, true)
		b.box(self, Vector3(gap.y - gap.x, 0.5, 0.2), Vector3((gap.x + gap.y) * 0.5, 2.35, -15.1), wall, true)
		b.stencil(self, "tunnel.k_ramp", Vector3((gap.x + gap.y) * 0.5, 2.2, -14.98), Vector3(0, 0, 1), 32)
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
	var mission_targets: Dictionary = Sim.sim.mission_data().get("robot_targets", {}) if Sim.sim else {}
	if _k_light and mission_targets.has("sala_k_rack"):
		targets.append(["sala_k_rack", K_RACK])
		if not Sim.sim.world.is_flag("k.cut"):
			targets.append(["sala_k_fuse", K_FUSE])
	if line_k:   # chapter 4: the cells and the lab (taken once: the tape)
		var k_targets: Dictionary = line_k.data.get("targets", {})
		for id in k_targets:
			if id == "lab_tape" and Sim.sim.world.is_flag("robot.has_tape"):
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
