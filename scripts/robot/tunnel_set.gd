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
## How high standing water lies over the floor where a tunnel floods.
const FLOOD_LEVEL := 0.008   # (just over the floor: its surface, not a slab on stilts)

var robot: RobotBody
## Meshy (realistic) with their moving parts cut out (Auto Split + dev/articulate): the valve's
## handwheel turns, the junction box's two hasps swing out on their knuckles and its cover on its hinges.
const VALVE_MODEL := preload("res://assets/models/articulated/valve_v3.scn")
const JUNCTION_MODEL := preload("res://assets/models/articulated/junction_box.scn")

var valve_wheel: Node3D         # the valve (model root)
var handwheel: Node3D           # its handwheel's joint
var junction_cover: Node3D      # VS-N1's cover door joint
var port_shutter: Node3D        # the steel shutter over the inspection window (runs up its rails)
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
## Sala K's three fuse boxes (chapter 2), left to right seen from the room: fixture -> [x, its stencil].
## The stencils lie (Allan: labels swapped): the one marked "K" feeds the station like "A" does; K's
## own is the right-hand one, marked "B" (the K7 tape says so). A station one drawn blacks it out.
const FUSES := {"fuse_a": [-10.4, "A"], "fuse_k": [-10.0, "K"], "fuse": [-9.6, "B"]}
const FUSE_TARGETS := {"sala_k_fuse_a": "fuse_a", "sala_k_fuse_k": "fuse_k", "sala_k_fuse": "fuse"}
var _reels: Array[Node3D] = []
var _reel_angle: float = 0.0
var _fuse_handles := {}           # fixture -> its carrier (cut out of its box)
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
	# Screen-space reflections: the flooded water mirrors the robot's lamp and the walls (flood_pool).
	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.4
	environment = env
	if not embedded:
		var we := WorldEnvironment.new()
		we.environment = env
		add_child(we)
	var b := StationBuilder
	var wet := b.surface("floor_oily")
	var wall := b.surface("concrete_old")
	# Segment A along −Z (x −1.5..1.5), segment B along +X (z −41.5..−38.5). A's floor, ceiling and
	# west wall run on to B's far wall (z −41.5): they stopped half a metre short and the bend's outer
	# corner showed the void through the floor, the ceiling and the corner itself (Allan, 17/10).
	b.box(self, Vector3(3.0, 0.2, 42.5), Vector3(0, -0.1, -20.25), wet, true)
	# Ceiling, open over the dock for the lift shaft that comes down from the workshop.
	var h := SHAFT * 0.5
	b.box(self, Vector3(3.0, 0.2, 41.5 + DOCK.z - h), Vector3(0, 2.6, (-41.5 + DOCK.z - h) * 0.5), wall, true)
	b.box(self, Vector3(3.0, 0.2, 1.0 - (DOCK.z + h)), Vector3(0, 2.6, (1.0 + DOCK.z + h) * 0.5), wall, true)
	for side in [-1.0, 1.0]:
		var w := 1.5 - h
		b.box(self, Vector3(w, 0.2, SHAFT), Vector3(side * (h + w * 0.5), 2.6, DOCK.z), wall, true)
	b.box(self, Vector3(0.2, 2.6, 38.5), Vector3(1.6, 1.3, -19.25), wall, true)
	if _has_sala_k():   # Sala K behind the K duct's grate in the west wall, every night (data/locks.json)
		b.box(self, Vector3(0.2, 2.6, 12.45), Vector3(-1.6, 1.3, -5.225), wall, true)
		b.box(self, Vector3(0.2, 2.6, 29.15), Vector3(-1.6, 1.3, -27.125), wall, true)
		b.box(self, Vector3(0.2, 1.3, 1.1), Vector3(-1.6, 1.95, K_DUCT_Z), wall, true)
		_build_sala_k()
		KCable.build(self)   # line K's cable from the hatch to the duct, to follow with the lamp (playtest 03)
		var k: Dictionary = Sim.sim.mission_data().get("k_network", {})
		if not k.is_empty():
			line_k = LineKSet.new()
			line_k.name = "LineK"
			line_k.setup(k)
			add_child(line_k)
	else:
		b.box(self, Vector3(0.2, 2.6, 42.7), Vector3(-1.6, 1.3, -20.35), wall, true)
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
	# VS-N1 junction box (Meshy model) on the north wall: its cover on two hinges on the left, held
	# shut by two hasps on the right (each swings out on its knuckle at the box's corner).
	junction = JUNCTION_MODEL.instantiate() as Node3D
	junction.position = Vector3(JUNCTION.x, 0.62, -41.45)   # its back on the wall
	add_child(junction)
	junction_cover = Console.joint(junction, "cover")
	latches = [Console.joint(junction, "latch_top"), Console.joint(junction, "latch_bottom")]
	_furnish_junction(junction)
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
	# A steel shutter over it, closed until the robot works it: it runs up and down in two U-channel
	# rails standing off the wall (the plate's edges in them), up to the ceiling, on a counterweight.
	port_shutter = Node3D.new()
	port_shutter.name = "PortShutter"
	port_shutter.position = PORT + Vector3(0, 0, SHUTTER_Z)
	add_child(port_shutter)
	var plate := b.box(port_shutter, Vector3(SHUTTER_W, SHUTTER_H, 0.03), Vector3.ZERO, b.surface("rust"))
	plate.set_meta("qa_float_ok", true)   # (it hangs in its rails)
	for y in [-0.25, 0.0, 0.25]:   # stiffening ribs, short of the rails' front flanges
		b.box(port_shutter, Vector3(SHUTTER_W - 0.12, 0.04, 0.03), Vector3(0, y, 0.03), b.surface("rust")).set_meta("qa_float_ok", true)
	# The handle: a round bar on two standoffs welded to the plate, a hand's depth clear of it.
	var grip_steel := b.paint(Color(0.17, 0.17, 0.16), 0.45, 0.75)
	b.cylinder(port_shutter, HANDLE_R, 0.24, HANDLE, Vector3(0, 0, 90), grip_steel).set_meta("qa_float_ok", true)
	for x in [-0.095, 0.095]:
		var stand_off := HANDLE.z - 0.015   # from the plate's face to the bar's middle
		b.cylinder(port_shutter, 0.011, stand_off, Vector3(x, HANDLE.y, 0.015 + stand_off * 0.5), Vector3(90, 0, 0), grip_steel).set_meta("qa_float_ok", true)
	var rail_steel := b.paint(Color(0.19, 0.2, 0.19), 0.55, 0.65)
	var wall_z := -41.5   # the south wall's face
	var plate_back := PORT.z + SHUTTER_Z - 0.015
	var plate_front := PORT.z + SHUTTER_Z + 0.015
	var rail_lo := PORT.y - SHUTTER_H * 0.5 - 0.03
	var rail_h := 2.5 - rail_lo   # up to the ceiling
	var rail_y := rail_lo + rail_h * 0.5
	for s in [-1.0, 1.0]:
		var inner := SHUTTER_W * 0.5 - 0.015   # the flanges reach 1.5 cm over the plate's edge
		var web := SHUTTER_W * 0.5 + 0.008
		# Back flange: a stand-off from the wall to just behind the plate; front flange before it; the web.
		b.box(self, Vector3(web - inner, rail_h, plate_back - 0.002 - wall_z), Vector3(PORT.x + s * (inner + web) * 0.5, rail_y, (wall_z + plate_back - 0.002) * 0.5), rail_steel).set_meta("qa_float_ok", true)
		b.box(self, Vector3(web - inner, rail_h, 0.006), Vector3(PORT.x + s * (inner + web) * 0.5, rail_y, plate_front + 0.002 + 0.003), rail_steel).set_meta("qa_float_ok", true)
		b.box(self, Vector3(0.006, rail_h, plate_front + 0.008 - wall_z), Vector3(PORT.x + s * (web + 0.003), rail_y, (wall_z + plate_front + 0.008) * 0.5), rail_steel).set_meta("qa_float_ok", true)
	var murk := OmniLight3D.new()
	murk.light_color = Color(0.3, 0.45, 0.4)
	murk.light_energy = 1.1
	murk.omni_range = 3.0
	murk.position = PORT + Vector3(0, 0.3, -1.2)
	add_child(murk)
	# The pier: old cast concrete, dark and wet from the canal (it was a flat pale paint that read as a
	# card behind the glass), darker still towards the waterline.
	var pier := b.cylinder(self, 0.9, 4.0, PORT + Vector3(-0.3, 0.6, -2.4), Vector3.ZERO, _wet_concrete())
	(pier.mesh as CylinderMesh).radial_segments = 48
	pier.name = "PierP2"
	# The cracks: a jagged branching fracture from the waterline up the pier's face (it was two black
	# bars), projected onto the concrete with a dark wet stain beside it.
	var cracks := Decal.new()
	var crack := _crack_textures()
	cracks.texture_albedo = crack[0]
	cracks.texture_normal = crack[1]   # (a groove: its edges catch the murk light)
	cracks.texture_orm = crack[2]      # (matt inside the crack: no glint along it)
	cracks.size = Vector3(1.1, 1.0, 1.5)
	cracks.albedo_mix = 1.0
	cracks.cull_mask = 1
	cracks.position = PORT + Vector3(-0.15, 0.1, -1.5)   # across the window
	cracks.rotation_degrees.x = 90.0   # project along −Z, into the pier's face
	add_child(cracks)
	# The canal bed the piers stand in, seen through the murky window.
	b.box(self, Vector3(14.0, 0.2, 13.0), PORT + Vector3(-1.5, -1.5, -7.0), b.paint(Color(0.05, 0.06, 0.05), 1.0))
	b.cylinder(self, 0.4, 4.0, PORT + Vector3(-2.6, 0.6, -2.6), Vector3.ZERO, _wet_concrete()).name = "PierW1"
	# The canal's murk all round, behind the piers (through the glass the empty background showed as a
	# flat grey of fog with a hard edge where the bed ended): dark green-black water on every side,
	# lightening a little with distance as the fog takes it.
	var murk_mat := StandardMaterial3D.new()
	murk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	murk_mat.albedo_color = Color(0.012, 0.024, 0.022)
	# (Each a little short of the others, of the tunnel's wall and of the piers' tops.)
	for spec in [[Vector3(16.0, 4.55, 0.2), Vector3(PORT.x - 1.5, 1.675, -55.6)],
			[Vector3(0.2, 4.55, 13.65), Vector3(PORT.x - 9.0, 1.675, -48.625)],
			[Vector3(0.2, 4.55, 13.65), Vector3(PORT.x + 6.0, 1.675, -48.625)],
			[Vector3(14.8, 0.1, 13.65), Vector3(PORT.x - 1.5, 3.9, -48.625)]]:
		var w := b.box(self, spec[0], spec[1], murk_mat)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.set_meta("qa_float_ok", true)   # (the water's extent, not a wall)
	# Its name stencilled on the plate between two ribs (on the wall over the window, the raised plate
	# hid it).
	b.stencil(port_shutter, "tunnel.port", Vector3(0, 0.125, 0.0165), Vector3(0, 0, 1), 30).set_meta("qa_float_ok", true)
	# Flooded end: standing water from WATER_X to the end wall, shallow at its shore (flood_pool).
	flood_pool(self, Vector3(WATER_X + 2.75, FLOOD_LEVEL, -40.0), Vector2(6.5, 3.0), Vector4(1, 0, 0, 0))   # (its ragged shore reaches back half a metre)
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
	_mirrors_near_robot()
	if line_k and Sim.sim:
		line_k.sync(Sim.sim)
	if _k_light and Sim.sim:
		var cut := Sim.sim.world.is_flag("k.cut")
		_k_light.visible = not cut and not (RecorderConsole.pulsing(Sim.sim.power.clock_time) and randf() < 0.5)
		if not cut:   # the loop never stops while K lives
			_reel_angle -= 150.0 * _delta
		for i in _reels.size():
			Console.drive_joint(_reels[i], _reel_angle * (1.0 if i == 0 else 0.82), _delta, 30.0)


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
	holder.set_meta("rest_pose", holder.transform)   # its pose in the holder, for the drop to start from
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
	# Stood 2 cm off the wall on spacers at its corners: the K cable runs down that wall face and
	# turns into the duct behind the grate's south post (finishing inspector 15/10: the post went
	# through the cable and its corner cover).
	var panel := _grate_panel(self, Vector3(-1.448, 0.62, K_DUCT_Z), Vector3(0, 0, 1), 1.16, 1.24, 9, true)
	panel.set_meta("qa_embed_ok", true)   # its spacers are bolted into the wall's face
	for y in [-0.56, 0.56]:
		for z in [-0.565, 0.565]:
			b.box(panel, Vector3(0.022, 0.05, 0.03), Vector3(-0.026, y, z), b.surface("rust"))   # spacer, on the wall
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
	# The rack's cable in its pipe: up, along under the ceiling and into the K cable's junction box's
	# north face (KCable), its elbows round.
	var py := KCable.PIPE_Y
	b.pipe(self, Vector3(-11.9, 1.9, -12.6), Vector3(-11.9, py, -12.6), 0.03)
	b.pipe(self, Vector3(-11.9, py, -12.6), Vector3(KCable.PIPE_X, py, -12.6), 0.03)
	b.pipe(self, Vector3(KCable.PIPE_X, py, -12.6), Vector3(KCable.PIPE_X, py, KCable.BOX.z - KCable.BOX_SIZE.z * 0.5), 0.03)
	for elbow in [Vector3(-11.9, py, -12.6), Vector3(KCable.PIPE_X, py, -12.6)]:
		var joint := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.03
		ball.height = 0.06
		ball.radial_segments = 12
		ball.rings = 6
		joint.mesh = ball
		joint.material_override = b.surface("pipe")
		joint.position = elbow
		joint.set_meta("qa", "pipe")
		add_child(joint)
	# Someone sat here, facing the rack, listening.
	Kit.place(self, "SchoolChair_01", Vector3(-10.3, 0, -11.3), -100.0)
	Kit.place(self, "office_notepads", Vector3(-11.3, 0.301, -14.2), 70.0).position.y = 0.301
	# Fuse box on the north wall: pulling K's fuse is the "cut" ending.
	for f in FUSES:
		var fuse := K_FUSE_MODEL.instantiate() as Node3D
		_fuse_handles[f] = _split_part(fuse, FUSE_HANDLE)
		fuse.position = Vector3(float(FUSES[f][0]), 0.7, -14.865)
		add_child(fuse)
		b.stencil(self, str(FUSES[f][1]), Vector3(float(FUSES[f][0]), 1.5, -14.86), Vector3(0, 0, 1), 40)
	b.stencil(self, "tunnel.k_fuses", Vector3(-10.0, 1.8, -14.86), Vector3(0, 0, 1), 32)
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
			for t in FUSE_TARGETS:
				targets.append([t, Vector3(float(FUSES[FUSE_TARGETS[t]][0]), K_FUSE.y, K_FUSE.z)])
			if _ramp_gap() != Vector2.ZERO and _lock("k_ramp_gate") == Locks.LOCKED:
				targets.append(["k_ramp_gate", RAMP_GATE_POINT])
	if line_k:   # chapter 4: the cells and the lab (taken once: the tape)
		var k_targets: Dictionary = line_k.data.get("targets", {})
		for id in k_targets:
			if id == "lab_tape" and (Sim.sim.world.is_flag("robot.has_tape") or Sim.sim.world.is_flag("carry.lab_tape")):
				continue
			var t: Array = k_targets[id]
			targets.append([id, Vector3(float(t[0]), float(t[1]), float(t[2]))])
	var best := ""
	var best_dot := 0.6
	for spec in targets:   # (the one it faces most squarely: Sala K's fuse boxes stand 40 cm apart)
		var to: Vector3 = spec[1] - p
		if absf(to.y) > 2.5:
			continue   # another level (the gallery runs under the service tunnel)
		to.y = 0.0
		var d := facing.dot(to.normalized())
		if to.length() < 1.8 and d > best_dot:
			best = spec[0]
			best_dot = d
	return best


## Pier P2's concrete: the tunnel's old concrete, darkened and glossed by the water it stands in.
static var _wet: StandardMaterial3D
static func _wet_concrete() -> StandardMaterial3D:
	if _wet:
		return _wet
	var mat := (StationBuilder.surface("concrete_old") as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.albedo_color = Color(0.36, 0.37, 0.35)
	mat.roughness = 0.48
	mat.metallic_specular = 0.6
	_wet = mat
	return mat


## A fracture in concrete: a jagged trunk climbing from the bottom edge in short straight runs
## that kink at random (concrete splits along its aggregate, it does not curve), opening and closing
## along its way, splitting into branches that thin out, with hairline spurs off it; a damp darker
## halo either side (alpha). Its relief, a groove as deep as the crack is open (a normal map), and
## its finish (ORM: matt and shadowed inside the crack, the damp edge glossier). Seeded: the same
## every run. Made once.
static var _crack_cache: Array = []
static func _crack_textures() -> Array:
	if not _crack_cache.is_empty():
		return _crack_cache
	var w := 384
	var h := 512
	var core := PackedFloat32Array()   # 0..1 the open crack
	var depth := PackedFloat32Array()  # how deep the groove is (relative)
	var halo := PackedFloat32Array()   # 0..1 the damp edge
	core.resize(w * h)
	depth.resize(w * h)
	halo.resize(w * h)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2049
	var up := Vector2(0, -1)
	# [start, heading, width (px), generation, length (px)]
	var stack: Array = [[Vector2(w * 0.52, h - 1.0), up, 7.5, 0, h * 1.2]]   # ~2 cm open at the waterline: it reads on the feed
	while not stack.is_empty():
		var c: Array = stack.pop_back()
		var p: Vector2 = c[0]
		var base: Vector2 = c[1]
		var width: float = c[2]
		var gen: int = c[3]
		var length: float = c[4]
		var walked := 0.0
		while walked < length and width > 0.7 and p.y > 2.0 and p.x > 2.0 and p.x < w - 2.0:
			base = base.rotated(rng.randf_range(-0.12, 0.12)).lerp(up, 0.06 if gen == 0 else 0.02).normalized()
			var step := rng.randf_range(5.0, 13.0)
			var q := p + base.rotated(rng.randf_range(-0.7, 0.7)) * step
			var open := width * rng.randf_range(0.7, 1.25)
			_stroke(core, depth, halo, w, h, p, q, open)
			p = q
			walked += step
			width *= 0.994 if gen == 0 else 0.975
			if gen < 3 and rng.randf() < 0.07:   # a branch
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				stack.append([p, base.rotated(side * rng.randf_range(0.5, 1.2)), width * 0.55, gen + 1, rng.randf_range(50.0, 150.0) / (1.0 + gen * 0.4)])
			if rng.randf() < 0.12:   # a hairline spur
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				stack.append([p, base.rotated(side * rng.randf_range(0.6, 1.5)), 1.1, 3, rng.randf_range(12.0, 40.0)])
	# Out to images, flipped (the decal maps the image's top to the bottom: the trunk rises from the
	# waterline).
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var orm := Image.create(w, h, false, Image.FORMAT_RGB8)
	var normal := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var fy := h - 1 - y
		for x in w:
			var i := y * w + x
			var k := core[i]
			var a := maxf(k, halo[i])
			var v := lerpf(0.07, 0.012, k)
			img.set_pixel(x, fy, Color(v, v, v * 0.9, a))
			orm.set_pixel(x, fy, Color(lerpf(1.0, 0.25, k), lerpf(0.42, 1.0, k), 0.0))
			# A groove: its walls face in towards the crack (height = -depth; image y flipped).
			var dx := depth[y * w + mini(x + 1, w - 1)] - depth[y * w + maxi(x - 1, 0)]
			var dy := depth[mini(y + 1, h - 1) * w + x] - depth[maxi(y - 1, 0) * w + x]
			var n := Vector3(dx * 1.6, -dy * 1.6, 1.0).normalized()
			normal.set_pixel(x, fy, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	orm.generate_mipmaps()
	normal.generate_mipmaps()
	_crack_cache = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(normal), ImageTexture.create_from_image(orm)]
	return _crack_cache


## One straight run of a crack, `width` px open, into the fields (max with what is there).
static func _stroke(core: PackedFloat32Array, depth: PackedFloat32Array, halo: PackedFloat32Array, w: int, h: int, a: Vector2, b: Vector2, width: float) -> void:
	var reach := width * 2.2 + 3.0
	var lo := Vector2i(maxi(int(minf(a.x, b.x) - reach), 0), maxi(int(minf(a.y, b.y) - reach), 0))
	var hi := Vector2i(mini(int(maxf(a.x, b.x) + reach) + 1, w - 1), mini(int(maxf(a.y, b.y) + reach) + 1, h - 1))
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	var deep := clampf(width / 7.5, 0.25, 1.0)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var pt := Vector2(x + 0.5, y + 0.5)
			var t := clampf((pt - a).dot(ab) / len2, 0.0, 1.0)
			var d := pt.distance_to(a + ab * t)
			if d > reach:
				continue
			var i := y * w + x
			var k := clampf(width * 0.5 + 0.5 - d, 0.0, 1.0)
			core[i] = maxf(core[i], k)
			depth[i] = maxf(depth[i], clampf(1.0 - d / (width * 0.5 + 1.0), 0.0, 1.0) * deep)
			halo[i] = maxf(halo[i], (1.0 - d / reach) * 0.3)


# ---------------------------------------------------------------- what the arm works

## What the robot works moves with its jaws and stays where they leave it (RobotBody.turn_rim, drag:
## every frame it goes as far as the jaws really take it): the valve's handwheel, VS-N1's two hasps
## and its cover, the inspection shutter (the arm lifts it as high as it reaches, its counterweight
## takes it the rest of the way), Sala K's fuse carrier. What the Simulation already had done when the
## tunnel was built (a save, a later night) shows done; what it undoes (an earlier save) shows shut.
const WHEEL_OPEN := 360.0       # degrees: a full turn, anticlockwise seen from the tunnel
const WHEEL_PULL := 60.0        # degrees the jaws drag the rim round in one pull (six pulls: the rim turns in the
                                # jaws as it goes, and a longer pull turned it past where they still pinch it)
const LATCH_OPEN := 110.0       # degrees each hasp swings out on its knuckle (clear of the cover's way)
const LATCH_FREE := 60.0        # past this a hasp is off the cover
const COVER_POP := -9.0         # both hasps off, the gasket pushes the cover out this far
const COVER_OPEN := -105.0
const SHUTTER_UP := 0.87        # metres: its bottom edge over the window's frame, its top under the ceiling
const SHUTTER_W := 1.4          # wide enough to cover the window's frame, its edges in the rails
const SHUTTER_H := 0.82
const SHUTTER_Z := 0.06         # its middle, out from the glass
const HANDLE := Vector3(0, -0.34, 0.055)   # the handle bar's middle (shutter space)
const HANDLE_R := 0.012
## Let go, its counterweight takes it on up (Motion.Spring): pulling hardest as the jaws let go, the
## rails' brake taking the speed off near the top, and it knocks onto its stop (hit_stop: the thud).
const COUNTER_HZ := 0.5
const COUNTER_ZETA := 1.0
const COUNTER_OVER := 0.12      # metres past the stop the counterweight would carry it
## Both hasps off, the gasket pushes the cover out onto them (a stiff little spring).
const POP_HZ := 5.0
const POP_ZETA := 0.45
## How far out in front of each the arm's swivel stands to work it (metres, horizontally).
const STAND := {"valve": 0.6, "junction": 0.55, "port": 0.5, "fuse": 0.55, "fuse_a": 0.55, "fuse_k": 0.55}
var junction: Node3D
var latches: Array = []         # VS-N1's hasps' joints: top, bottom
var wheel_angle: float = 0.0
var latch_angles: Array[float] = [0.0, 0.0]
var cover_angle: float = 0.0
var shutter_lift: float = 0.0
var fuse_outs := {"fuse_a": 0.0, "fuse_k": 0.0, "fuse": 0.0}   # metres each carrier is drawn out of its holder
## Pulled right out, a carrier is not left hanging off its holder: it drops to the floor and rolls a
## little, clear of the box, where the robot can pick it up to put it back (Allan, 18/10). `_fall`
## is 0 in its holder … 1 settled on the floor; the fall is deterministic, so a save replays it.
var _fuse_fall := {"fuse_a": 0.0, "fuse_k": 0.0, "fuse": 0.0}
const FUSE_FALL_TIME := 0.55    # seconds from leaving the holder to resting on the floor
const FUSE_FLOOR_Y := 0.045     # the carrier lying on its side, its middle this high off the floor
const FUSE_ROLL := 0.3          # metres out from the wall it rolls, to where the robot stands
var _counter: Motion.Spring     # the shutter's counterweight, once the jaws let go
var _shutter_free: bool = false # let go: the counterweight is taking it up
var _pop_spring: Motion.Spring  # the cover popping out on its gasket
var _shutter_done := Callable()
var _popped: bool = false
var _working := {}              # fixture -> the arm is on it (the Simulation does not move it meanwhile)
var _sim_done := {}             # fixture -> done, as the Simulation said last frame


func _sim_says_done(fixture: String) -> bool:
	var sim := Sim.sim
	match fixture:
		"valve":
			return str(sim.world.fact("tunel.valvula_v3")) == "aberta"
		"junction":
			return sim.world.is_flag("robot.junction")
		"port":
			return sim.world.is_flag("robot.inspection")
		"fuse":
			return sim.world.is_flag("k.cut")
		"fuse_a", "fuse_k":
			return sim.world.is_flag("fuse.out.sala_k_" + fixture)
	return false


func _set_fixture(fixture: String, open: bool) -> void:
	match fixture:
		"valve":
			wheel_angle = WHEEL_OPEN if open else 0.0
		"junction":
			latch_angles.fill(LATCH_OPEN if open else 0.0)
			cover_angle = COVER_OPEN if open else 0.0
			_popped = open
			_pop_spring = null
		"port":
			shutter_lift = SHUTTER_UP if open else 0.0
			_shutter_free = false
		"fuse", "fuse_a", "fuse_k":
			fuse_outs[fixture] = FUSE_PULL if open else 0.0
			_fuse_fall[fixture] = 1.0 if open else 0.0   # cut in a loaded save: already lying on the floor, not falling anew


func _sync_fixtures(delta: float) -> void:
	var sim := Sim.sim
	if sim == null:
		return
	if robot and not robot.is_working() and not _shutter_free:
		_working.clear()   # (work the arm gave up on)
	for f in ["valve", "junction", "port", "fuse", "fuse_a", "fuse_k"]:
		var d := _sim_says_done(f)
		if not _working.has(f) and _sim_done.has(f) and d != bool(_sim_done[f]):
			_set_fixture(f, d)   # the Simulation changed it (a save loaded)
		elif not _sim_done.has(f) and d:
			_set_fixture(f, true)   # done before this tunnel stood
		_sim_done[f] = d
	if _shutter_free and _counter:   # its counterweight: speeding up, braking near the top, a thud on the stop
		var was := _counter.x
		_counter.step(delta)
		if robot and _held_back(_counter.x - was):
			_counter.x = was   # (a jaw still over its bar holds it: it goes once the jaws are off it)
			_counter.v = 0.0
		shutter_lift = _counter.x
		if shutter_lift >= SHUTTER_UP - 0.0005 and absf(_counter.v) < 0.01:
			shutter_lift = SHUTTER_UP
			_shutter_free = false
			if _shutter_done.is_valid():
				_shutter_done.call()
				_shutter_done = Callable()
	# A carrier pulled right out drops to the floor; pushed back in, it is in hand again, not fallen.
	for f in _fuse_fall:
		if float(fuse_outs[f]) >= FUSE_PULL - 0.005:
			_fuse_fall[f] = minf(1.0, float(_fuse_fall[f]) + delta / FUSE_FALL_TIME)
		else:
			_fuse_fall[f] = 0.0
	if _pop_spring:
		cover_angle = _pop_spring.step(delta)
		if absf(_pop_spring.v) < 0.05 and absf(cover_angle - COVER_POP) < 0.05:
			cover_angle = COVER_POP
			_pop_spring = null
	_place_fixtures()


## The jaws let go of the shutter's handle: the counterweight takes it from where it is.
func _let_shutter_go(done: Callable) -> void:
	_counter = Motion.Spring.new(COUNTER_HZ, COUNTER_ZETA, 0.0, SHUTTER_UP, 0.12)
	_counter.x = shutter_lift
	_counter.goal = SHUTTER_UP + COUNTER_OVER
	_counter.hit_stop.connect(func(speed: float, side: int) -> void:
		if side > 0 and speed > 0.08 and robot:   # the thud on the top stop, as hard as it came
			robot.hear("thunk", Motion.thud_db(speed, 0.5) + 2.0, 0.85, port_shutter.global_position + global_basis.y * SHUTTER_H * 0.5))
	_shutter_free = true
	_shutter_done = done


## The shutter `rise` metres higher would run into a jaw (one not already in it).
func _held_back(rise: float) -> bool:
	if rise <= 0.0:
		return false
	var meshes := _meshes_of(port_shutter)
	var up := Transform3D(Basis(), global_basis.y.normalized() * rise)
	var moved := {}
	for m in meshes:
		moved[m] = up * (m as Node3D).global_transform
	return robot.jaws_in(meshes, moved) and not robot.jaws_in(meshes)


## The fixtures where they are (the joints set outright: the arm or the Simulation moved them).
func _place_fixtures() -> void:
	if handwheel:
		Console.drive_joint(handwheel, wheel_angle, 1.0, 1000.0)
	for i in latches.size():
		Console.drive_joint(latches[i], latch_angles[i], 1.0, 1000.0)
	if junction_cover:
		Console.drive_joint(junction_cover, cover_angle, 1.0, 1000.0)
	if port_shutter:
		port_shutter.position.y = PORT.y + shutter_lift
	for f in _fuse_handles:
		var h: Node3D = _fuse_handles[f]
		var fall := float(_fuse_fall[f])
		if fall <= 0.0:   # in its holder: slid out along z by fuse_outs, as before
			h.transform = _fuse_rest_pose(h)
			h.position.z = float(h.get_meta("rest_z")) + float(fuse_outs[f]) * float(h.get_meta("unit"))
		else:             # out of the holder: falling, or lying on the floor
			h.transform = _fuse_rest_pose(h).interpolate_with(_fuse_floor_pose(f, h), _fall_ease(fall))


## A carrier's pose in its box, pulled right out of the holder (where its fall begins): slid out
## along z by the full pull.
func _fuse_rest_pose(h: Node3D) -> Transform3D:
	var base: Transform3D = h.get_meta("rest_pose")
	base.origin.z = float(h.get_meta("rest_z")) + FUSE_PULL * float(h.get_meta("unit"))
	return base


## Where a dropped carrier lies on the floor, in its box's own space: on its side (turned 90° about
## x), fallen to the floor and rolled FUSE_ROLL out from the wall, where the robot stands to work it.
func _fuse_floor_pose(f: String, h: Node3D) -> Transform3D:
	var box := h.get_parent_node_3d()
	var out := box.to_global(Vector3.ZERO).direction_to(box.to_global(Vector3(0, 0, 1)))   # +z of the box, the way it faces
	var at := box.to_global(_fuse_rest_pose(h).origin)
	at.y = global_position.y + FUSE_FLOOR_Y
	at += Vector3(out.x, 0, out.z).normalized() * FUSE_ROLL
	at.x += (0.12 if f == "fuse_a" else (-0.1 if f == "fuse_k" else 0.04))
	var basis := Basis(Vector3(1, 0, 0), deg_to_rad(90.0))   # tipped onto its side
	basis = Basis(Vector3(0, 1, 0), deg_to_rad(20.0 if f != "fuse_k" else -25.0)) * basis   # each a little askew
	return box.global_transform.affine_inverse() * Transform3D(basis, at)


## The fall's shape, 0..1: it drops fast (gravity), lands, and the last of it is the short roll that
## eases to a stop. Deterministic, so a loaded save puts it in the same place.
func _fall_ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	if t < 0.7:
		return (t / 0.7) * (t / 0.7)            # the drop, speeding up
	return 1.0 - (1.0 - (t - 0.7) / 0.3) ** 2   # the roll, easing out


## Done, by the arm or the Simulation (the robot console hides its prompt).
func fixture_done(target: String) -> bool:
	match target:
		"valve_v3":
			return wheel_angle >= WHEEL_OPEN - 5.0
		"junction_vs_n1":
			return cover_angle <= COVER_OPEN + 5.0
		"inspection_port":
			return shutter_lift >= SHUTTER_UP - 0.01 or _shutter_free
		"sala_k_fuse":
			return float(fuse_outs["fuse"]) >= FUSE_PULL - 0.005
	return false   # (a station fuse is never done: drawn, the robot puts it back)


## A target the robot works both ways: drawn, E again puts it back (Sala K's station fuses).
func toggles(target: String) -> bool:
	return target in ["sala_k_fuse_a", "sala_k_fuse_k"]


## A station fuse out of its holder.
func fuse_is_out(target: String) -> bool:
	return FUSE_TARGETS.has(target) and float(fuse_outs[FUSE_TARGETS[target]]) >= FUSE_PULL - 0.005


## Inside VS-N1 (the Meshy box is a shell: opened, the wall showed through it and the cover's
## inside was black): a galvanized liner and back plate, a DIN rail of terminal blocks with the
## sensor's cores running down to the glands, the sensor's local logger with its data port (where the
## robot connects: S09) and a green lamp, and a plate inside the cover. Built in the box's own space,
## inside the opening the cover closes (measured: x -0.057 to 0.067, y 0.137 to 0.386, the back 5 cm
## behind the front rim).
const JB_IN := AABB(Vector3(-0.057, 0.137, -0.044), Vector3(0.124, 0.249, 0.07))
func _furnish_junction(box: Node3D) -> void:
	var b := StationBuilder
	# Galvanized and passivated sheet: dull and oxidized, mostly diffuse (fully metallic, with no
	# reflections in the dark tunnel, they read as black holes in the robot's lamp).
	var zinc := b.surface("pipe").duplicate() as StandardMaterial3D
	zinc.albedo_color = Color(0.5, 0.52, 0.5)
	zinc.metallic = 0.3
	var passivated := b.surface("pipe").duplicate() as StandardMaterial3D
	passivated.albedo_color = Color(0.62, 0.58, 0.46)
	passivated.metallic = 0.3
	var lo := JB_IN.position
	var hi := JB_IN.end
	var mid := JB_IN.get_center()
	var t := 0.0025
	var parts: Array[MeshInstance3D] = []
	parts.append(b.box(box, Vector3(JB_IN.size.x, JB_IN.size.y, t), Vector3(mid.x, mid.y, lo.z + t * 0.5), zinc))   # back
	for sx in [-1.0, 1.0]:   # sides
		parts.append(b.box(box, Vector3(t, JB_IN.size.y, JB_IN.size.z), Vector3(mid.x + sx * (JB_IN.size.x - t) * 0.5, mid.y, mid.z), zinc))
	for sy in [-1.0, 1.0]:   # top and bottom
		parts.append(b.box(box, Vector3(JB_IN.size.x - 2.0 * t, t, JB_IN.size.z), Vector3(mid.x, mid.y + sy * (JB_IN.size.y - t) * 0.5, mid.z), zinc))
	# The mounting plate, standing off the back on four studs.
	var plate_z := lo.z + t + 0.006
	parts.append(b.box(box, Vector3(JB_IN.size.x - 0.02, JB_IN.size.y - 0.02, 0.002), Vector3(mid.x, mid.y, plate_z + 0.001), passivated))
	var dark_steel := b.paint(Color(0.22, 0.22, 0.21), 0.45, 0.8)
	for c in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var at := Vector3(mid.x + c.x * (JB_IN.size.x * 0.5 - 0.016), mid.y + c.y * (JB_IN.size.y * 0.5 - 0.016), 0.0)
		parts.append(b.cylinder(box, 0.003, 0.006, Vector3(at.x, at.y, lo.z + t + 0.003), Vector3(90, 0, 0), zinc))
		parts.append(b.cylinder(box, 0.0035, 0.002, Vector3(at.x, at.y, plate_z + 0.003), Vector3(90, 0, 0), dark_steel))
	var face := plate_z + 0.002
	# The DIN rail and its terminal blocks (grey; the earth green and yellow, the neutral blue), an end
	# stop either side.
	var rail_y := hi.y - 0.06
	parts.append(b.box(box, Vector3(JB_IN.size.x - 0.03, 0.035, 0.0075), Vector3(mid.x, rail_y, face + 0.00375), b.paint(Color(0.66, 0.67, 0.66), 0.32, 0.9)))
	var grey := Color(0.46, 0.46, 0.44)
	var colours := [grey, grey, grey, Color(0.16, 0.3, 0.55), grey, Color(0.45, 0.55, 0.15), grey]
	var wires := [Color(0.35, 0.2, 0.1), Color(0.08, 0.08, 0.08), Color(0.45, 0.45, 0.45), Color(0.15, 0.28, 0.6), Color(0.35, 0.2, 0.1), Color(0.55, 0.6, 0.1), Color(0.08, 0.08, 0.08)]
	var pitch := 0.0062
	var x0 := mid.x - pitch * (colours.size() - 1) * 0.5
	var block_z := face + 0.0075 + 0.0135
	for i in colours.size():
		var x := x0 + pitch * i
		parts.append(b.box(box, Vector3(pitch - 0.0004, 0.046, 0.027), Vector3(x, rail_y, block_z), b.paint(colours[i], 0.55)))
		for dy in [-0.016, 0.016]:   # its two screws, in their wells on the front
			parts.append(b.cylinder(box, 0.0018, 0.0012, Vector3(x, rail_y + dy, block_z + 0.0136), Vector3(90, 0, 0), b.paint(Color(0.6, 0.6, 0.58), 0.35, 0.9)))
		# The core from the block's foot down the left side to the glands in the bottom.
		var top := Vector3(x, rail_y - 0.023, block_z - 0.004)
		var bottom := Vector3(mid.x - 0.045 + i * 0.0065, lo.y + t, face + 0.008)
		var core := b.cylinder(box, 0.0016, top.distance_to(bottom), (top + bottom) * 0.5, Vector3.ZERO, b.paint(wires[i], 0.45))
		core.basis = Basis.looking_at((bottom - top).normalized(), Vector3.FORWARD) * Basis(Vector3.RIGHT, PI * 0.5)
		parts.append(core)
	for sx in [-1.0, 1.0]:
		parts.append(b.box(box, Vector3(0.008, 0.04, 0.03), Vector3(x0 - pitch * 0.5 - 0.004 if sx < 0 else x0 + pitch * (colours.size() - 0.5) + 0.004, rail_y, block_z + 0.0015), b.paint(Color(0.3, 0.3, 0.29), 0.5)))
	# The logger: a small grey case on the right under the rail, its round data port and its lamp.
	var logger_c := Vector3(mid.x + 0.03, lo.y + 0.075, face + 0.013)
	parts.append(b.box(box, Vector3(0.048, 0.06, 0.026), logger_c, b.paint(Color(0.16, 0.17, 0.17), 0.55, 0.2)))
	parts.append(b.cylinder(box, 0.0075, 0.01, logger_c + Vector3(0.0, -0.012, 0.018), Vector3(90, 0, 0), b.paint(Color(0.55, 0.52, 0.42), 0.35, 0.85)))
	parts.append(b.cylinder(box, 0.0045, 0.0012, logger_c + Vector3(0.0, -0.012, 0.0236), Vector3(90, 0, 0), b.paint(Color(0.03, 0.03, 0.03), 0.6)))
	parts.append(b.cylinder(box, 0.0022, 0.002, logger_c + Vector3(0.014, 0.018, 0.014), Vector3(90, 0, 0), b.emissive(Color(0.3, 1.0, 0.4), 2.5)))
	parts.append(b.box(box, Vector3(0.03, 0.009, 0.0006), logger_c + Vector3(-0.004, 0.018, 0.0133), b.paint(Color(0.7, 0.68, 0.6), 0.75)))   # its label
	# Its lead in from the bottom, behind the cores.
	var lead_top := logger_c + Vector3(-0.012, -0.03, -0.004)
	var lead_bottom := Vector3(lead_top.x, lo.y + t, lead_top.z)
	parts.append(b.cylinder(box, 0.0025, lead_top.y - lead_bottom.y, (lead_top + lead_bottom) * 0.5, Vector3.ZERO, b.paint(Color(0.1, 0.1, 0.1), 0.5)))
	# The cover's inside: a plate over the back of its shell, clear of the box's rim when shut.
	if junction_cover:
		var cb := _part_box(junction_cover)
		parts.append(b.box(junction_cover, Vector3(cb.size.x - 0.008, cb.size.y - 0.008, 0.0015),
			Vector3(cb.get_center().x, cb.get_center().y, cb.position.z + 0.0065), zinc))
	for p in parts:
		p.set_meta("qa_float_ok", true)   # (fixed inside the box)
		if p.get_aabb().get_longest_axis_size() < 0.03:
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where a robot target is, in the tunnel's space (the head tilts to look at it).
func target_point(id: String) -> Vector3:
	match id:
		"valve_v3":   # the handwheel, standing out from the wall
			return VALVE
		"junction_vs_n1":
			return JUNCTION
		"inspection_port":
			return PORT
		"sala_k_rack":
			return K_RACK
		"sala_k_fuse", "sala_k_fuse_a", "sala_k_fuse_k":   # the fuse box on Sala K's north wall (0.7–1.26 m), not the interaction point
			return Vector3(float(FUSES[FUSE_TARGETS[id]][0]), 0.98, -14.8)
		"k_duct_grate":
			return GRATE_POINT
		"k_ramp_gate":
			return RAMP_GATE_POINT
	if line_k:
		var t: Array = (line_k.data.get("targets", {}) as Dictionary).get(id, [])
		if t.size() == 3:
			return Vector3(float(t[0]), float(t[1]), float(t[2]))
	return Vector3.INF


## The robot works `target` (the robot console's E, the bench): it drives up to it and the arm does
## what is seen to be done (Allan): turns the valve's wheel by its rim, swings VS-N1's hasps off and
## pulls its cover open, lifts the inspection shutter, draws Sala K's fuse, takes the master tape, or
## reaches in and grips (a rack, a console, a projector, the cells). `done` the moment it takes effect:
## the wheel's last pull, the cover open, the shutter up, the fuse out, the tape shut in the jaws, the
## jaws on the thing.
func work(bot: RobotBody, target: String, done: Callable) -> void:
	var at := to_global(target_point(target))
	bot.aim = at
	match target:
		"valve_v3":
			_work_valve(bot, done)
		"junction_vs_n1":
			_work_junction(bot, done)
		"inspection_port":
			_work_port(bot, done)
		"sala_k_fuse", "sala_k_fuse_a", "sala_k_fuse_k":
			_work_fuse(bot, FUSE_TARGETS[target], done)
		"lab_tape":   # the jaws take the master tape off the desk and keep it
			bot.approach(at, func() -> void: bot.pick("tape", done, true))
		_:
			bot.approach(at, func() -> void: bot.reach(done))


## The work on a fixture took effect: told now, and the Simulation's say from here on is that.
func _finish(fixture: String, done: Callable) -> void:
	if done.is_valid():
		done.call()
	_sim_done[fixture] = _sim_says_done(fixture)
	_working.erase(fixture)


## Stands the robot square in front of `at` (world), `out` (world) being the way the thing faces: the
## swivel STAND[fixture] out along it, the robot facing the thing.
func _stand(bot: RobotBody, fixture: String, at: Vector3, out: Vector3, then: Callable) -> void:
	var flat := Vector3(out.x, 0.0, out.z).normalized()
	_working[fixture] = true
	bot.approach_spot(at + flat * float(STAND[fixture]), atan2(flat.x, flat.z), then)


## Valve V-3: pull by pull, the jaws drag the handwheel's rim round (RobotBody.turn_rim).
func _work_valve(bot: RobotBody, done: Callable) -> void:
	_stand(bot, "valve", wheel_centre(), wheel_axis(), func() -> void:
		bot.turn_rim(wheel_centre(), wheel_axis(), maxf(WHEEL_OPEN - wheel_angle, 1.0), WHEEL_PULL, func(deg: float) -> void:
			wheel_angle += deg
			Console.drive_joint(handwheel, wheel_angle, 1.0, 1000.0),
			_finish.bind("valve", done)))


## VS-N1: the jaws swing the top hasp off the cover, then the bottom one (the cover, held against its
## gasket by them, springs out a finger's width as the second comes off), then take the cover by its
## free edge, a jaw behind it, and draw it open round its hinges.
func _work_junction(bot: RobotBody, done: Callable) -> void:
	var face := junction.global_basis.z.normalized()
	_stand(bot, "junction", junction.global_transform * Vector3(0.06, 0.27, 0.05), face, func() -> void:
		var holds: Array = []
		for i in latches.size():
			if latch_angles[i] < LATCH_OPEN - 5.0:
				holds.append(_latch_hold.bind(bot, i))
		holds.append(_cover_hold.bind(done))
		bot.drag(holds))


## A hasp swung out on its knuckle by the jaws, from its free end.
func _latch_hold(bot: RobotBody, i: int) -> Dictionary:
	var pivot: Node3D = latches[i]
	var axis := (pivot.get_parent_node_3d().global_basis * (pivot.get_meta("axis") as Vector3)).normalized()
	var centre := pivot.global_position
	var box := _part_box(pivot)   # (its own space)
	var grip := pivot.global_transform * Vector3(box.position.x + 0.014, box.get_center().y, box.end.z - 0.0015)
	var start := latch_angles[i]
	var swing := LATCH_OPEN - start
	var end := centre + Basis(axis, deg_to_rad(swing)) * (grip - centre)
	return {"grip": grip, "from": junction.global_basis.z.normalized(), "meshes": _meshes_of(junction), "seconds": 1.6,
		"path": func(k: float) -> Vector3: return centre + Basis(axis, deg_to_rad(swing * k)) * (grip - centre),
		"follow": func(g: Vector3) -> void:
			var turned := rad_to_deg(_flat(grip - centre, axis).signed_angle_to(_flat(g - centre, axis), axis))
			latch_angles[i] = clampf(start + turned, 0.0, LATCH_OPEN + 5.0)
			_place_fixtures(),   # (now: the jaws give and close on it as it stands this frame)
		"leave": _flat(end - centre, axis).normalized(),
		"after": func() -> void:   # both off the cover, and the jaws back from it: it springs out
			if not _popped and latch_angles[0] > LATCH_FREE and latch_angles[1] > LATCH_FREE:
				_pop(bot),
		"pause": 0.3}


## Both hasps off: the gasket behind the cover pushes it out a little (a dull click). (Held by the
## second hasp's jaws until they are back from it: popping into them, it went through a jaw.)
func _pop(bot: RobotBody) -> void:
	_popped = true
	bot.hear("click", -14.0, 0.45, junction_cover.global_position)
	_pop_spring = Motion.Spring.new(POP_HZ, POP_ZETA, COVER_OPEN, 0.0, 0.2)
	_pop_spring.x = cover_angle
	_pop_spring.goal = COVER_POP


## The cover taken by its free edge (a jaw behind it, the others on its face) and drawn open round its
## hinges, as far as it goes.
func _cover_hold(done: Callable) -> Dictionary:
	var pivot := junction_cover
	if _pop_spring:   # (the jaws take it as the gasket left it)
		_pop_spring = null
		_place_fixtures()
	var axis := (pivot.get_parent_node_3d().global_basis * (pivot.get_meta("axis") as Vector3)).normalized()
	var centre := pivot.global_position
	# 12 mm in from its free edge, between the hasps, 6 mm behind it (where the gasket pushed it out from).
	var grip := cover_latch(cover_angle, Vector3(-0.012, 0.0, -0.006))
	var start := cover_angle
	var swing := COVER_OPEN - start
	return {"grip": grip, "from": pivot.global_basis.z.normalized(), "meshes": _meshes_of(junction), "seconds": 2.2,
		"path": func(k: float) -> Vector3: return centre + Basis(axis, deg_to_rad(swing * k)) * (grip - centre),
		"follow": func(g: Vector3) -> void:
			var turned := rad_to_deg(_flat(grip - centre, axis).signed_angle_to(_flat(g - centre, axis), axis))
			cover_angle = clampf(start + turned, COVER_OPEN - 3.0, 0.0)
			_place_fixtures(),
		"at_end": _finish.bind("junction", done),
		"leave": junction.global_basis.z.normalized()}


## The inspection shutter: the jaws close round its handle bar and lift it as high as the arm goes,
## the plate going up with them; they let go and its counterweight carries it on up to its stop.
func _work_port(bot: RobotBody, done: Callable) -> void:
	var out := global_basis.z.normalized()
	_stand(bot, "port", shutter_handle(shutter_lift), out, func() -> void:
		var start := shutter_lift
		var g0 := shutter_handle(start)
		var up := global_basis.y.normalized()
		bot.drag([{"grip": g0, "from": out, "meshes": _meshes_of(port_shutter), "seconds": 1.6, "as_far": true,
			"path": func(k: float) -> Vector3: return g0 + up * (SHUTTER_UP - start) * k,
			"follow": func(g: Vector3) -> void:
				shutter_lift = clampf(start + (g - g0).dot(up), start, SHUTTER_UP)
				port_shutter.position.y = PORT.y + shutter_lift,
			"let_go": func() -> void: _let_shutter_go(_finish.bind("port", done))}]))


## Sala K's fuse. In its holder: the jaws draw the carrier out, and once it is clear it drops to the
## floor (the fall runs in _sync_fixtures). On the floor: the jaws pick it up off the floor and carry
## it back into its spring clips. The `done` (which puts the station back on in 2 min) fires on the
## frame it seats, not when it is lifted off the floor.
func _work_fuse(bot: RobotBody, f: String, done: Callable) -> void:
	var box := (_fuse_handles[f] as Node3D).get_parent_node_3d()
	var out := box.global_basis.z.normalized()
	if float(_fuse_fall[f]) >= 1.0:   # fallen: pick it up off the floor and put it back
		_replace_fallen_fuse(bot, f, box, out, done)
		return
	_stand(bot, f, fuse_point(FUSE_HANDLE.get_center(), f), out, func() -> void:
		var start := float(fuse_outs[f])
		var goal := FUSE_PULL   # (in its holder, the only move is out; once out it falls)
		var g0 := fuse_point(FUSE_HANDLE.get_center() + Vector3(0, 0, FUSE_HANDLE.size.z * 0.3 + start), f)
		bot.drag([{"grip": g0, "from": out, "meshes": _meshes_of(box), "seconds": 1.0,
			"path": func(k: float) -> Vector3: return g0 + out * (goal - start) * k,
			"follow": func(g: Vector3) -> void:
				fuse_outs[f] = clampf(start + (g - g0).dot(out), start, goal)
				_place_fixtures(),
			"strain": 0.15, "jolt": 0.25, "catch": 0.1,   # out of its spring clips with a jolt
			"give_sound": ["click", -8.0, 0.6],
			"at_end": _finish.bind(f, done)}]))


## The carrier lies on the floor by the box: the robot reaches down to its handle, lifts it, carries
## it up and pushes it home into its clips. Along the way _fuse_fall eases 1 -> 0 (up off the floor)
## and fuse_outs FUSE_PULL -> 0 (into the holder); the jaws follow the handle the whole way.
func _replace_fallen_fuse(bot: RobotBody, f: String, box: Node3D, out: Vector3, done: Callable) -> void:
	var h := _fuse_handles[f] as Node3D
	var floor_grip := box.to_global((_fuse_floor_pose(f, h) * (FUSE_HANDLE.get_center() + Vector3(0, 0, FUSE_HANDLE.size.z * 0.3))))
	var home_grip := fuse_point(FUSE_HANDLE.get_center() + Vector3(0, 0, FUSE_HANDLE.size.z * 0.3), f)
	_stand(bot, f, floor_grip, out, func() -> void:   # stand in front of the box; the carrier is at its foot
		bot.drag([{"grip": floor_grip, "from": Vector3.UP, "meshes": _meshes_of(box), "seconds": 1.4,
			"path": func(k: float) -> Vector3: return floor_grip.lerp(home_grip, smoothstep(0.0, 1.0, k)),
			"follow": func(_g: Vector3) -> void:
				var k := clampf(floor_grip.distance_to(_g) / maxf(floor_grip.distance_to(home_grip), 0.001), 0.0, 1.0)
				_fuse_fall[f] = clampf(1.0 - k * 1.3, 0.0, 1.0)   # up off the floor first
				fuse_outs[f] = FUSE_PULL * clampf(1.0 - (k - 0.3) / 0.7, 0.0, 1.0)   # then into the clips
				_place_fixtures(),
			"strain": 0.0, "jolt": 0.0, "catch": 0.0,   # pushed home, it only stiffens into the clips
			"give_sound": ["click", -8.0, 0.6],
			"at_end": func() -> void:
				_fuse_fall[f] = 0.0
				fuse_outs[f] = 0.0
				_place_fixtures()
				_finish(f, done)}]))   # the station comes back on from here


## A point of fuse box `f` (FUSE_HANDLE's space: metres from the box's origin, as built) in the world.
## (The model is scaled up on import: its own transform would scale the metres again.)
func fuse_point(p: Vector3, f: String = "fuse") -> Vector3:
	var box := (_fuse_handles[f] as Node3D).get_parent_node_3d()
	return box.get_parent_node_3d().global_transform * (box.position + p)


## The flooded water's mirrors follow the robot's lamp only while it is near one (MIRROR_NEAR).
const MIRROR_NEAR := 9.0
func _mirrors_near_robot() -> void:
	for n in get_tree().get_nodes_in_group("flood_mirror"):
		var probe := n as ReflectionProbe
		var near := robot != null and robot.is_inside_tree() \
				and robot.global_position.distance_to(probe.global_position) < MIRROR_NEAR
		var mode := ReflectionProbe.UPDATE_ALWAYS if near else ReflectionProbe.UPDATE_ONCE
		if probe.update_mode != mode:
			probe.update_mode = mode   # (to ONCE: one last picture, where the lamp left it)


## A moving part's mesh bounds in its joint's own space.
static func _part_box(pivot: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for c in pivot.get_children():
		if c is MeshInstance3D:
			var b := (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


static func _meshes_of(node: Node) -> Array:
	return node.find_children("*", "MeshInstance3D", true, false)


static func _flat(v: Vector3, axis: Vector3) -> Vector3:
	return v - axis * v.dot(axis)


## Where the jaws work each fixture (world space).
func wheel_centre() -> Vector3:
	return handwheel.global_position if handwheel else to_global(VALVE)


## The handwheel's axle in world space (the way its joint turns).
func wheel_axis() -> Vector3:
	return (handwheel.get_parent_node_3d().global_basis * (handwheel.get_meta("axis") as Vector3)).normalized()


## VS-N1's cover's free edge, swung `angle` degrees on its hinges (world): measured on the cover's
## own mesh, its outer edge at mid-height between the hasps and on its back face (`offset` from
## there in the cover's own space: inwards -x, out from the box +z).
func cover_latch(angle: float, offset: Vector3 = Vector3.ZERO) -> Vector3:
	var pivot := junction_cover
	var rest: Transform3D = pivot.get_meta("rest", pivot.transform)
	var axis: Vector3 = (pivot.get_meta("axis") as Vector3).normalized()
	var xf := pivot.get_parent_node_3d().global_transform * Transform3D(Basis(axis, deg_to_rad(angle)) * rest.basis, rest.origin)
	var box := _part_box(pivot)
	var mid_y := box.get_center().y
	if latches.size() == 2 and latches[0] and latches[1]:
		mid_y = ((latches[0] as Node3D).position.y + (latches[1] as Node3D).position.y) * 0.5 - rest.origin.y
	return xf * (Vector3(box.end.x, mid_y, box.position.z) + offset)


## The middle of the shutter's handle bar with the shutter lifted `lift` (world).
func shutter_handle(lift: float) -> Vector3:
	return to_global(PORT + Vector3(0, lift, SHUTTER_Z) + HANDLE)


## Standing water (assets/shaders/flood_water.gdshader) on `parent`: a plane `size` metres (x, z)
## centred on `at`, its shores the ends flagged in `shores` (−x, +x, −z, +z), where it thins to
## nothing over the wet floor. Its edges run into the walls. Allan, 17/10: it was a flat blue slab
## floating over the floor, the floor seen under it.
static func flood_pool(parent: Node3D, at: Vector3, size: Vector2, shores: Vector4) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var mi := MeshInstance3D.new()
	mi.name = "FloodWater"
	mi.mesh = plane
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/flood_water.gdshader")
	m.set_shader_parameter("shores", shores)
	m.set_shader_parameter("size", size)
	mi.material_override = m
	mi.set_meta("qa_float_ok", true)   # (a water surface over the floor, not a thing on it)
	parent.add_child(mi)
	# What it mirrors: the tunnel round it, caught once (the screen-space reflections add what moves,
	# the robot's lamp on the walls). Without it the water read as bare dark floor.
	var probe := ReflectionProbe.new()
	probe.name = "FloodMirror"
	probe.size = Vector3(size.x + 0.4, 2.8, size.y + 0.4)
	probe.origin_offset = Vector3(0, -0.6, 0)   # (it looks from about the robot camera's height)
	probe.position = at + Vector3(0, 1.2, 0)
	probe.box_projection = true
	# Redrawn every frame only while the robot is near it (its lamp is most of the light here);
	# otherwise caught once and left (it cost six extra renders a frame on every night, the player
	# up in the station: _mirrors_near_robot).
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.add_to_group("flood_mirror")
	probe.intensity = 1.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	parent.add_child(probe)
	return mi
