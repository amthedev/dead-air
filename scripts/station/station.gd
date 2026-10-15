class_name Station
extends Node3D
## The RK-7 relay station (MISSION_01 §3 / TECH_DESIGN): builds the greybox rooms, places the
## consoles, wires the room lights to the "lights" power load and hosts the player, subtitles,
## pause menu and ending card. Starts a new mission if none is running.
##
## Dev args (after `--`): --view=x,y,z,yaw_deg,pitch_deg  --advance=<game seconds>
##                        --focus=<console name>           --lights=off

const RADIO_ROOM := Rect2(-4.0, -8.5, 8.0, 7.25)
const ARCHIVE := Rect2(-11.0, -6.5, 5.5, 5.25)
const ENERGY := Rect2(-11.0, 1.25, 6.5, 6.25)
const WORKSHOP := Rect2(4.5, 1.25, 6.5, 6.25)
const CORRIDOR := Rect2(-12.0, -1.25, 24.0, 2.5)
const PLAYER_START := Vector3(0.0, 0.0, -5.6)
## The robot's dock in the workshop is a cargo lift down a shaft to the service tunnel, which lies
## TUNNEL_DEPTH below the station (Allan: "the robot is in one room, and when you drive it it is
## somewhere else"). One robot, one world.
const DOCK := Vector3(8.4, 0.0, 6.3)
const TUNNEL_DEPTH := 4.0
## The K cable's junction box in the K-49 shaft: the height of its foot (the box itself at chest height).
const RISER_Y := 0.8
const CUTTERS_Z := -0.02  # their hook in the K-49 shaft, on its back wall over the pit
## The K-49 shaft's pit (door-local): the ladder down it is on its near side, under the doorway, so
## Hellem climbs down with her back to the pit (MaraActor; chapter 5).
const K_PIT := 2.6
const K_LADDER_X := -0.32
const LADDER_HALF := 0.3     # its stiles either side (where her hands are as she climbs)
const PASSAGE_H := 1.95      # the way on at the pit's bottom, under its far wall
const PASSAGE_Z := 0.225
const K_DOOR_MODEL := preload("res://assets/models/articulated/door_k49.scn")
## Door K-49's leaf turns about its hinge line at the leaf's room face (door-local; finishing audit
## 15/10: it turned about the middle of its 37 cm thickness, driving its room-side edge through the
## frame's hinge post), out to K_OPEN_DEG: short of the hinge knuckles, clear of the pulled-out shelf.
const K_HINGE := Vector3(0.17, 0.0, 0.505)
const K_OPEN_DEG := 135.0
const K_GRIP := Vector3(0.215, 1.10, -0.33)   # its latch lever, by the spindle (door-local, measured on the mesh)
const LEAF_PULL := 44.0                      # degrees/s² while her hand pulls it
## The last archive shelf, pulled out of the way of door K-49 (and of its open leaf, which it stood
## in): into the archive's south-west corner, along the corridor wall, its binders to the room.
const SHELF_HOME := Vector3(-10.55, 0.0, -3.3)
const SHELF_OUT := Vector3(-10.33, 0.0, -1.62)
const SHELF_OUT_YAW := 90.0
const K_RISER_MODEL := preload("res://assets/models/articulated/k_riser.scn")   # the K cable's junction box in the shaft
const CUTTERS_MODEL := preload("res://assets/models/props/cable_cutters.glb")
const MUG_REST := Vector3(1.418, 0.8, -3.8)      # Hellem's mug on its drum (dev measure of her drink clip)
const MUG_DRUM := Vector3(1.326, 0.0, -3.762)
## Chapter 4-5: the archive's oxy-fuel cutting kit by door K-49 (Allan, 13/10: nothing appears from
## nowhere; a torch needs its gas): the cylinders on their carry frame (Meshy), a flat steel case on
## the floor within reach, the torch lying on it (Hellem takes it from there and lays it back), and
## the twin hose from the regulators to the torch, wherever it is.
const GAS_KIT_MODEL := preload("res://assets/models/props/gas_kit.glb")
const KIT_CYLINDERS := Vector3(-9.3, 0.0, -4.6)
const KIT_CASE := Vector3(-9.83, 0.0, -4.02)          # under her fist at the pick-up's lowest (dev measure)
const KIT_TORCH_GRIP := Vector3(-9.827, 0.074, -4.022)
const KIT_TORCH_AXIS := Vector3(0.24, 0.0, -0.97)      # it lies along the way her fist lifts it
const KIT_REGULATOR := Vector3(-0.1, 0.6, 0.16)        # the hose's start on the kit (its own space)

var player: Player
var consoles: Dictionary = {}       # name -> Console
var _room_lights: Array[Light3D] = []
var _lights_on: bool = true
var _lights_known: bool = false   # the first frame takes the lights as they are
var _env: Environment
var _flicker: float = 0.0
var _subtitles: Subtitles
var _post: ShaderMaterial
var _pause: PauseMenu
var _ending: EndingCard
var epilogue: Epilogue              # the last night's ending, played here before its card
var epilogue_light: float = 1.0     # the epilogue dims (or raises) every room light by this
var clock_override: float = -1.0    # the wall clocks show this time instead of the night's (≥ 0)
var hint: ObjectiveHint
var _autosave_timer: float = 0.0
## The night's save points before its big decisions (data/decision_points.json), looked at twice a second.
var _decisions: DecisionPoints
var _decision_timer: float = 0.0
var _hum: AudioStreamPlayer3D
var _hum_spin: float = 1.0    # the generator's speed, 0 stopped … 1 running (it spins up and down, never jumps)
var _hum_load: float = 0.0    # the load its hum follows, eased (a trip or a switch never steps the pitch)
var _tube: OmniLight3D
var robot: RobotBody
var tunnel: TunnelSet
var lift: AnimatableBody3D
var _arrival: MaraArrival
var _mara: MaraActor
var _generator: Node3D
var _sway: float = 0.0          # pendant lamps swinging after a jolt (trip, Eco, blast door)
var _sway_t: float = 0.0
var _robot_t: float = 0.0
var _k_revealed: bool = false
var _vent: AudioStreamPlayer3D
var _drip_timer: float = 2.0
var _k_sparks: GPUParticles3D
var _k_flash: OmniLight3D
var _k49_open: bool = false
var _weld: WeldBar              # the bar welded across door K-49's gap (cut by Hellem's torch)
var _k_clock: float = -1.0      # the night's clock at the last frame (the cut keeps its pace)
var _leaf_state: String = ""    # door K-49's leaf once free: "free" | "pulled" | "coast" | "rest"
var _leaf_speed: float = 0.0    # degrees a second
var _leaf_decel: float = 0.0
var _k_handle: Node3D           # the point on its handle Hellem's fingers close round
var _spark_hold: float = 0.0   # chapter 5: the flash when the operator cuts the K cable
const STUTTER_EVERY := 0.34   # seconds between the room lights' stutters (under 3 Hz)
var _stutter_left: float = 0.0
var _dim: float = 1.0          # the rooms dimmed instead of flickering ("reduce effects")
var _riser_cut: bool = false
var _riser_lower: Node3D        # the cable below the junction box: it drops down the shaft when cut
var _kit: Node3D                # the gas cylinders by door K-49
var _kit_torch: Node3D          # the torch lying on its case (its model is its child)
var _hoses: Array[MeshInstance3D] = []   # red (fuel) and green (oxygen)
var _hose_from: Vector3 = Vector3.INF
var _torch_roar: AudioStreamPlayer3D
var _torch_lit_t: float = 0.0   # seconds since Hellem's torch was lit (0: not lit)
var _cutting: bool = false       # its nozzle on a weld bead (with hysteresis)
var _glare_aim: float = 0.0
var _glare_next: float = 0.0
var _bead_point: Vector3
var _riser_run: Node3D          # and the rest of the cable under it
var _cutters: Node3D            # the insulated cable cutters on their hook beside it
const DRIP_SPOTS := [Vector3(-2.8, 0.05, 0.25), Vector3(5.8, 0.05, -0.35), Vector3(-10.2, 0.05, 0.3), Vector3(-7.4, 0.05, 5.0)]
var _perf: Dictionary = {}   # dev: --perf collects frame times after warm-up
## Tests that inspect individual objects (WorldQa) turn the static-geometry merge off.
static var merge_geometry: bool = true


func _ready() -> void:
	add_to_group("station")
	for arg in OS.get_cmdline_user_args():   # dev: --mission=m02 starts that chapter directly
		if arg.begins_with("--mission="):
			Sim.new_game(arg.trim_prefix("--mission="))
	if Sim.sim == null:
		Sim.new_game()
	# A save about to be loaded decides which night this station is: it is built from the
	# Simulation's mission (consoles, Hellem, the objective's rules), and "Continue" used to build
	# night 1's station and then load a later night into it (playthrough 14/10: no load recorder
	# on night 2, night 1's objective on screen).
	if Engine.get_main_loop().has_meta("load_slot"):
		var saved := SaveSystem.mission_of(str(Engine.get_main_loop().get_meta("load_slot")))
		if saved != "" and saved != Sim.sim.mission_id:
			Sim.new_game(saved)
	_build_environment()
	Settings.changed.connect(func(key: String) -> void:
		if key == "video/quality":
			apply_quality(str(Settings.get_value("video/quality"))))
	_build_rooms()
	_dress()
	_build_lights()
	_build_reflections()
	_build_consoles()
	_build_props()
	if merge_geometry and not OS.get_cmdline_user_args().has("--nomerge"):   # dev A/B switch
		StationBuilder.merge_static(self)
		_build_occluders()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = PLAYER_START
	SaveSystem.player_state_provider = get_state
	SaveSystem.player_state_consumer = set_state
	_subtitles = Subtitles.new()
	add_child(_subtitles)
	(consoles["radio"] as RadioConsole).line_received.connect(_subtitles.on_radio_line)
	(consoles["radio"] as RadioConsole).off_tune.connect(func(text: String) -> void: note(text, 4.0))
	_subtitles.line_started.connect((consoles["radio"] as RadioConsole).play_recorded)
	_subtitles.lost_reason = func() -> String: return (consoles["radio"] as RadioConsole).lost_reason
	(consoles["radio"] as RadioConsole).line_received.connect(func(key: String, _audible: bool) -> void:
		if key.contains(".ensaio."):
			_flicker = maxf(_flicker, 0.9))
	if _mara:
		(consoles["radio"] as RadioConsole).line_received.connect(_mara.on_line)
	_pause = PauseMenu.new()
	add_child(_pause)
	_ending = EndingCard.new()
	add_child(_ending)
	hint = ObjectiveHint.new()
	add_child(hint)
	Sim.ended.connect(_on_mission_ended)
	Sim.started.connect(_connect_sim)
	_connect_sim(Sim.sim)
	Sim.event_emitted.connect(_on_sim_event)
	AudioDirector.set_loop("drone", -20.0)   # the station's room tone, under the vents and the generator
	var vent_box := Node3D.new()
	vent_box.position = Vector3(0, 2.6, 0)
	add_child(vent_box)
	_vent = AudioDirector.loop_3d("vent", vent_box, "Ambience", -10.0)
	_vent.max_distance = 30.0
	apply_quality(str(Settings.get_value("video/quality")))
	var fresh := not Engine.get_main_loop().has_meta("load_slot")
	_apply_dev_args()
	if fresh and Sim.sim.intent_log.is_empty() and OS.get_cmdline_user_args().is_empty() \
			and DisplayServer.get_name() != "headless":   # no card in dev captures and tests
		_chapter_card()


func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.42, 0.5, 0.55)
	_env.ambient_light_energy = 0.02
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.25
	_env.ssao_enabled = true
	_env.ssao_radius = 0.8
	_env.ssao_intensity = 2.0
	_env.ssil_enabled = true
	# Real-time GI: the bulbs' light bounces off concrete and paint (playtest 1: "lighting looks
	# generic"). SDFGI needs no bake, which suits a station built by code.
	_env.sdfgi_enabled = true
	_env.sdfgi_use_occlusion = true
	_env.sdfgi_cascades = 3
	_env.sdfgi_min_cell_size = 0.15
	_env.sdfgi_energy = 1.1
	_env.sdfgi_bounce_feedback = 0.6
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 0.9
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.016
	_env.volumetric_fog_albedo = Color(0.82, 0.84, 0.86)
	_env.volumetric_fog_anisotropy = 0.55
	_env.volumetric_fog_length = 24.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 0.78
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var post := ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	_post = mat
	mat.shader = preload("res://assets/shaders/post_station.gdshader")
	if Settings.get_value("access/reduce_effects"):
		mat.set_shader_parameter("aberration", 0.0)
	mat.set_shader_parameter("sharpen", 0.5 if Settings.get_value("video/smooth_aa") else 0.0)
	Settings.changed.connect(func(key: String) -> void:
		if key == "video/smooth_aa":
			mat.set_shader_parameter("sharpen", 0.5 if Settings.get_value("video/smooth_aa") else 0.0))
	post.material = mat
	layer.add_child(post)


func _build_rooms() -> void:
	var b := StationBuilder
	b.room_shell(self, RADIO_ROOM, b.HEIGHT, false, "floor")
	b.room_shell(self, ARCHIVE, b.HEIGHT, false, "floor_painted")
	b.room_shell(self, ENERGY, b.HEIGHT, false, "floor_oily")
	b.room_shell(self, WORKSHOP, b.HEIGHT, false, "floor_workshop",
		Rect2(DOCK.x - TunnelSet.SHAFT * 0.5, DOCK.z - TunnelSet.SHAFT * 0.5, TunnelSet.SHAFT, TunnelSet.SHAFT))
	b.room_shell(self, CORRIDOR, b.HEIGHT, true)
	# Corridor walls: north (to radio room and archive), south (to energy and workshop), ends.
	b.wall(self, "x", -1.25, -12.0, 12.0, [{"at": -8.25, "width": 1.1}, {"at": 0.0, "width": 1.3}])
	var south_doors := [{"at": -7.75, "width": 1.2}, {"at": 7.75, "width": 1.2}]
	b.wall(self, "x", 1.25, -12.0, 12.0, south_doors, -1)
	# Its other face is finished as each room: the energy room's own block and red band (PLAYTEST
	# 02: in its corner the corridor's green band met the red one), the workshop's grey-green.
	b.lining(self, "x", 1.25, ENERGY.position.x, ENERGY.end.x, south_doors, 1, "wall_block", "band_red")
	b.lining(self, "x", 1.25, WORKSHOP.position.x, WORKSHOP.end.x, south_doors, 1, "", "band")
	b.wall(self, "z", -12.0, -1.25, 1.25)
	b.wall(self, "z", 12.0, -1.25, 1.25, [{"at": 0.0, "width": 1.4, "height": 2.25}])
	# Radio room: plastered concrete, grey-green band.
	b.wall(self, "z", -4.0, -8.5, -1.25, [], 0, "wall_plaster")
	b.wall(self, "z", 4.0, -8.5, -1.25, [], 0, "wall_plaster")
	b.wall(self, "x", -8.5, -4.0, 4.0, [], 0, "wall_plaster")
	# Archive: stained concrete.
	# Chapter 4 on: door K-49 opens onto the shaft behind this wall (a doorway behind its frame).
	var k49: Array = [{"at": -3.3, "width": 1.0, "height": 2.05}] if Sim.sim and Sim.sim.mission_data().has("k_network") else []
	b.wall(self, "z", -11.0, -6.5, -1.25, k49, 0, "wall_stained")
	b.wall(self, "z", -5.5, -6.5, -1.25, [], 0, "wall_stained")
	b.wall(self, "x", -6.5, -11.0, -5.5, [], 0, "wall_stained")
	# Energy: concrete block, red peeling band (machinery room).
	b.wall(self, "z", -11.0, 1.25, 7.5, [], 0, "wall_block", "band_red")
	b.wall(self, "z", -4.5, 1.25, 7.5, [], 0, "wall_block", "band_red")
	b.wall(self, "x", 7.5, -11.0, -4.5, [], 0, "wall_block", "band_red")
	# Workshop: board-formed concrete (service tunnel hatch is in the floor).
	b.wall(self, "z", 4.5, 1.25, 7.5)
	b.wall(self, "z", 11.0, 1.25, 7.5)
	b.wall(self, "x", 7.5, 4.5, 11.0)
	# Door signs.
	b.stencil(self, "station.sign.radio", Vector3(0, 2.45, -1.14), Vector3(0, 0, 1))
	b.stencil(self, "station.sign.archive", Vector3(-8.25, 2.45, -1.14), Vector3(0, 0, 1))
	b.stencil(self, "station.sign.energy", Vector3(-7.75, 2.45, 1.14), Vector3(0, 0, -1))
	b.stencil(self, "station.sign.workshop", Vector3(7.75, 2.45, 1.14), Vector3(0, 0, -1))
	b.stencil(self, "station.sign.tunnel", Vector3(9.9, 1.6, 7.39), Vector3(0, 0, -1), 48)


func _build_lights() -> void:
	var b := StationBuilder
	# Pendants hang between the beams.
	for pos in [Vector3(0.3, 2.4, -7.55), Vector3(1.6, 2.4, -5.35), Vector3(-1.5, 2.4, -3.0),
			Vector3(-8.3, 2.4, -5.0), Vector3(-8.6, 2.4, 4.4)]:
		_room_lights.append(b.bulb(self, pos))
	# Corridor: bulkhead lamps on alternating walls, leaving pools of dark between them.
	for spec in [[Vector3(-10.0, 2.2, -1.13), Vector3(0, 0, 1)], [Vector3(-2.7, 2.2, 1.13), Vector3(0, 0, -1)],
			[Vector3(3.5, 2.2, -1.13), Vector3(0, 0, 1)], [Vector3(10.0, 2.2, 1.13), Vector3(0, 0, -1)],
			[Vector3(3.88, 2.3, -1.75), Vector3(-1, 0, 0)],    # beside the bridge sensors (not above: long wall shadow)
			[Vector3(-10.88, 2.3, 4.7), Vector3(1, 0, 0)],     # over the power panel
			[Vector3(-9.4, 2.3, 1.37), Vector3(0, 0, 1)]]:     # archive-side energy wall
		_room_lights.append(b.wall_lamp(self, spec[0], spec[1]))
	# Workshop: a cold fluorescent tube over the bench.
	_tube = b.tube_light(self, Vector3(8.6, 2.6, 4.6))
	_tube.light_energy = 2.2
	_tube.omni_range = 8.0
	_room_lights.append(_tube)
	var tube2 := b.tube_light(self, Vector3(6.2, 2.6, 2.6))
	tube2.light_energy = 1.6
	tube2.omni_range = 7.0
	_room_lights.append(tube2)
	b.emergency(self, Vector3(0, 2.52, -1.36), Vector3(0, 0, -1), 0.35)
	b.emergency(self, Vector3(-11.88, 2.2, 0), Vector3(1, 0, 0), 0.4)
	b.emergency(self, Vector3(11.88, 2.5, 0.0), Vector3(-1, 0, 0), 0.45)
	b.emergency(self, Vector3(-4.62, 2.3, 6.0), Vector3(-1, 0, 0), 0.35)
	b.emergency(self, Vector3(10.88, 2.3, 6.5), Vector3(-1, 0, 0), 0.35)
	b.emergency(self, Vector3(-10.88, 2.3, -3.0), Vector3(1, 0, 0), 0.3)


## Set dressing (playtest 1: "generic walls"): pilasters, beams, pipes, cable runs, steel door
## frames with hazard stripes, damp stains and puddles. Pure decoration; collisions only where a
## player could walk into it.
func _dress() -> void:
	var b := StationBuilder
	# Radio room.
	for z in [-6.9, -3.8]:
		b.column(self, Vector3(-3.84, 0, z))
		b.column(self, Vector3(3.84, 0, z))
		b.beam(self, "x", z, -4.0, 4.0)
	for x in [-2.3, 2.3]:
		b.column(self, Vector3(x, 0, -8.34))
	# Wall pipes stand clear of the pilasters (their faces are at z = −8.18).
	b.pipe(self, Vector3(-4.0, 2.7, -8.06), Vector3(4.0, 2.7, -8.06), 0.07)
	b.pipe(self, Vector3(3.2, 2.7, -8.06), Vector3(3.2, 0.25, -8.06), 0.05)
	b.pipe(self, Vector3(-4.0, 2.5, -8.1), Vector3(4.0, 2.5, -8.1), 0.035)
	# Corridor.
	for x in [-11.0, -4.6, 4.6, 10.4]:
		b.column(self, Vector3(x, 0, -1.09))
	for x in [-10.4, -3.6, 3.6, 11.0]:
		b.column(self, Vector3(x, 0, 1.09))
	for x in [-9.6, -4.0, 2.4, 9.0]:
		b.beam(self, "z", x, -1.25, 1.25)
	# Ceiling services run under the beams (bottom at 2.65 m).
	b.pipe(self, Vector3(-12.0, 2.52, -0.82), Vector3(12.0, 2.52, -0.82), 0.07)
	b.pipe(self, Vector3(-12.0, 2.42, -0.62), Vector3(12.0, 2.42, -0.62), 0.045)
	# Ventilation duct along the south side (CC0 modular duct, Poly Haven).
	var duct_x := -11.2
	while duct_x < 9.6:
		var duct := Kit.piece(self, "modular_airduct_rectangular_01", "modular_airduct_rectangular_01_tripple_01", Vector3(duct_x, 2.36, 0.45), 90.0, "pipe")
		_duct_hanger(duct, Vector3(duct_x + 0.9, 0, 0.45))
		duct_x += 1.8
	b.door_frame(self, "x", -1.25, 0.0, 1.3)
	b.door_frame(self, "x", -1.25, -8.25, 1.1)
	b.door_frame(self, "x", 1.25, -7.75, 1.2)
	b.door_frame(self, "x", 1.25, 7.75, 1.2)
	b.door_frame(self, "z", 12.0, 0.0, 1.4, 2.25)
	for x in [-11.5, -6.0, -1.5, 2.0, 6.5, 9.5]:
		b.grime(self, Vector3(x, 0.5, -1.14), Vector3(0, 0, 1), Vector2(2.2, 1.0))
		b.grime(self, Vector3(x + 1.5, 0.5, 1.14), Vector3(0, 0, -1), Vector2(2.0, 1.0))
	for p in [Vector3(-2.8, 0.0, 0.25), Vector3(5.8, 0.0, -0.35), Vector3(-10.2, 0.0, 0.3)]:
		b.puddle(self, p, Vector2(1.6, 1.1))
	# Energy room: exhaust stack, oil stain, a cable run to the panel.
	b.pipe(self, Vector3(-9.15, 1.45, 6.75), Vector3(-9.15, 3.0, 6.75), 0.09)
	b.pipe(self, Vector3(-11.0, 2.5, 7.32), Vector3(-4.5, 2.5, 7.32), 0.07)
	b.pipe(self, Vector3(-10.85, 2.75, 1.25), Vector3(-10.85, 2.75, 7.5), 0.04)
	b.puddle(self, Vector3(-7.4, 0.0, 5.0), Vector2(1.8, 1.2))
	for z in [2.5, 5.5]:
		b.grime(self, Vector3(-10.89, 0.5, z), Vector3(1, 0, 0), Vector2(2.4, 1.0))
	b.beam(self, "z", -7.6, 1.25, 7.5)
	# Workshop: diamond plate around the robot dock, pipes on the east wall.
	# Hazard border round the lift opening (the lift itself is the diamond plate).
	for spec in [[Vector3(1.5, 0.004, 0.08), Vector3(0, 0, -0.69)], [Vector3(1.5, 0.004, 0.08), Vector3(0, 0, 0.69)],
			[Vector3(0.08, 0.004, 1.3), Vector3(-0.69, 0, 0)], [Vector3(0.08, 0.004, 1.3), Vector3(0.69, 0, 0)]]:
		b.box(self, spec[0], DOCK + spec[1] + Vector3(0, 0.003, 0), b.surface("hazard"))
	b.pipe(self, Vector3(10.85, 2.6, 1.25), Vector3(10.85, 2.6, 7.5), 0.06)
	b.pipe(self, Vector3(10.85, 2.6, 6.8), Vector3(10.85, 0.3, 6.8), 0.06)
	b.grime(self, Vector3(9.6, 0.5, 7.39), Vector3(0, 0, -1), Vector2(2.4, 1.2))
	b.beam(self, "z", 7.6, 1.25, 7.5)
	# Archive.
	b.beam(self, "x", -3.9, -11.0, -5.5)
	b.grime(self, Vector3(-8.25, 0.5, -6.39), Vector3(0, 0, 1), Vector2(3.0, 1.0))


func _build_consoles() -> void:
	_add_console("radio", RadioConsole.new(), Vector3(0, 0, -7.98), 0.0)
	_add_console("cameras", CameraBank.new(), Vector3(-3.5, 0, -5.4), 90.0)
	_add_console("board", SignalBoard.new(), Vector3(3.45, 0, -5.4), -90.0)
	_add_console("sensors", SensorPanel.new(), Vector3(3.78, 0, -2.6), -90.0)
	_add_console("map", MapTable.new(), Vector3(-0.2, 0, -3.6), 0.0)
	# Consoles with a CRT on a cabinet stand clear of their wall: the tube's back bulges 35 cm (QA).
	_add_console("field", FieldControl.new(), Vector3(-3.54, 0, -2.6), 90.0)
	_add_console("power", PowerConsole.new(), Vector3(-10.54, 0, 3.6), 90.0)
	(consoles["power"] as PowerConsole).breaker_landed.connect(func(ok: bool) -> void:
		_update_lights(Sim.sim, 0.0)   # the rooms go dark / light up on the frame the handle lands
		if not ok:   # the handle slams down: the station shakes with it, then the note says why
			jolt(0.6)
			_note_trip(Sim.sim))
	_add_console("tapes", TapeDeckConsole.new(), Vector3(-8.25, 0, -6.0), 0.0)
	var sim := Sim.sim
	if sim.signals.is_defined("S11"):
		_add_console("works_log", DocumentProp.new("S11", "doc.works_log.title", "doc.works_log.body"), Vector3(-6.1, 0.79, -3.45), -100.0)
	if sim.signals.is_defined("K0"):   # chapter 2: the 1971 electrical plan lies on the archive desk
		_add_console("plan", DocumentProp.new("K0", "doc.plan.title", "doc.plan.body"), Vector3(-6.1, 0.79, -3.45), -100.0)
	if sim.power.ids().has("recorder"):
		_add_console("recorder", RecorderConsole.new(), Vector3(-1.6, 0, -8.04), 0.0)
	_add_console("shift_notes", DocumentProp.new("", "doc.shift_notes.title", str(sim.mission_data().get("shift_notes_key", "doc.shift_notes.body"))), Vector3(-0.38, 0.735, -7.70), 8.0)   # on the radio's worktop, clear of its panel
	if sim.timeline.has_thread("aurora"):   # chapter 3: the timeline wall and the archive's filing cabinet
		_add_console("timeline", TimelineWall.new(), Vector3(1.95, 0, -1.802), 180.0)
	if sim.timeline.has_thread("aurora") or sim.mission_data().has("cabinet_signal"):
		_add_console("cabinet", ArchiveCabinet.new(), Vector3(-5.93, 0, -2.0), -90.0)
	_add_console("robot", RobotConsole.new(), Vector3(10.55, 0, 3.8), -90.0)
	if sim.power.ids().has("amplifier"):   # chapter 5: the antenna amplifier, right of the radio
		var amp := AntennaAmplifier.new()
		amp.name = "Amplifier"
		amp.position = Vector3(1.3, 0, -8.02)
		add_child(amp)


func _add_console(id: String, console: Console, pos: Vector3, yaw_deg: float) -> void:
	console.name = id
	console.position = pos
	console.rotation_degrees.y = yaw_deg
	add_child(console)
	consoles[id] = console


## Dev QA (--qa): fixtures and consoles that clip through structure, by world AABB overlap.
## Prints one line per offending pair; "qa: 0 overlaps" when clean.
const QA_RULES := {
	"lamp": ["beam", "column", "pipe", "frame", "console", "wall"],
	"pipe": ["column", "beam", "frame", "console"],
	"console": ["column", "beam", "frame", "wall"],
	"column": ["frame"],
}


func qa_overlaps() -> Array[String]:
	var items: Array = (get_meta("qa_boxes", []) as Array).duplicate()   # [kind, AABB, label]
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("qa") and (mi as MeshInstance3D).is_visible_in_tree() and mi.get_viewport() == get_viewport():
			items.append([str(mi.get_meta("qa")), _world_aabb(mi), str(mi.get_path()).get_file()])
	for id in consoles:
		var box := AABB()
		var first := true
		for mi in (consoles[id] as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.get_parent() is ScreenSurface or mi.has_meta("qa") or mi.get_viewport() != get_viewport():
				continue   # skip CRT faces and the city/tunnel worlds rendered inside the screens
			var b := _world_aabb(mi)
			box = b if first else box.merge(b)
			first = false
		if not first:
			var shrink := minf(0.02, minf(box.size.x, minf(box.size.y, box.size.z)) * 0.25)
			items.append(["console", box.grow(-shrink).abs(), id])
	var problems: Array[String] = []
	for i in items.size():
		for j in items.size():
			if i == j:
				continue
			var a: Array = items[i]
			var b: Array = items[j]
			if not (QA_RULES.get(a[0], []) as Array).has(b[0]):
				continue
			var inter := (a[1] as AABB).intersection(b[1])
			var tolerance := 0.06 if b[0] == "wall" else 0.01
			if inter.size.x > tolerance and inter.size.y > tolerance and inter.size.z > tolerance:
				problems.append("%s %s @ %s  ×  %s %s @ %s" % [a[0], a[2], (a[1] as AABB).get_center().snapped(Vector3.ONE * 0.01),
					b[0], b[2], (b[1] as AABB).get_center().snapped(Vector3.ONE * 0.01)])
	return problems


func print_overlaps() -> void:
	var problems := qa_overlaps()
	for p in problems:
		print("qa: ", p)
	print("qa: %d overlaps" % problems.size())


func _world_aabb(vi: VisualInstance3D) -> AABB:
	return (vi.global_transform * vi.get_aabb()).abs()


## Graphics presets (TECH_DESIGN §13). Measured on the M4 at 3840×1664 (playtest 1):
##   high   — real-time GI (SDFGI), soft contact shadows (PCSS), SSIL
##   medium — no SDFGI, soft-filtered shadows, SSIL
##   low    — no SDFGI/SSIL, cheaper shadows and fog: the Steam Deck / weak-laptop target
func apply_quality(level: String) -> void:
	var high := level == "high"
	var low := level == "low"
	_env.sdfgi_enabled = high
	_env.ssil_enabled = high
	_env.ssr_enabled = not low
	_env.ssr_max_steps = 64 if high else 40
	_env.ssr_fade_in = 0.15
	_env.ssr_fade_out = 2.0
	_env.ssr_depth_tolerance = 0.25
	_env.ssao_enabled = true
	_env.volumetric_fog_enabled = true
	# Measured (playtest 1, 1080p-equivalent on the M4): SSAO ~5 ms and volumetric fog ~3.5 ms were
	# the biggest costs; medium/low use half-resolution, cheaper versions of both.
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_HIGH if high else (RenderingServer.ENV_SSAO_QUALITY_LOW if not low else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW),
		not high, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if high else (48 if not low else 32), 64 if high else (48 if not low else 32))
	RenderingServer.environment_set_volumetric_fog_filter_active(not low)
	RenderingServer.positional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if not low else RenderingServer.SHADOW_QUALITY_HARD))
	# 8192 on medium/high: with a dozen shadowed lamps, the wide pendants (72° cones) landed in small
	# atlas tiles and drew blocky shadows (found with dev/probe_shadow_light; +150 MB, no measurable
	# frame cost on the M4).
	get_viewport().positional_shadow_atlas_size = 8192 if not low else 4096
	var vp := get_viewport()
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1   # the nearest lamp: a whole quadrant
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	for light in find_children("*", "Light3D", true, false):
		if light is DirectionalLight3D:
			continue
		var l := light as Light3D
		if not l.has_meta("base_size"):
			l.set_meta("base_size", l.light_size)
		l.light_size = float(l.get_meta("base_size")) if high else 0.0
		if low and l.light_energy < 0.6:
			l.shadow_enabled = false   # dim emergency lamps and CRT glows: no shadows on low


## Save/load: everything the station's nodes hold that the Simulation does not.
func get_state() -> Dictionary:
	return {"player": player.get_state(), "robot": (consoles["robot"] as RobotConsole).get_state(),
		"radio": (consoles["radio"] as RadioConsole).get_state()}


func set_state(state: Dictionary) -> void:
	player.set_state(state.get("player", {}))
	(consoles["robot"] as RobotConsole).set_state(state.get("robot", {}))
	(consoles["radio"] as RadioConsole).set_state(state.get("radio", {}))


## Power events become on-screen notes; reconnected whenever a new Simulation starts (load).
func _connect_sim(sim: Simulation) -> void:
	_decisions = DecisionPoints.create(sim.mission_id)
	_decision_timer = 0.0
	if _mara:
		sim.mara_at_task_spot = _mara.at_task_spot
	sim.signals.signal_discovered.connect(func(id: String) -> void:
		# A reveal holds longer and goes up first (signals.json "note_seconds"; PLAYTEST 03 n4 #5).
		var hold := float(sim.signals.definition(id).get("note_seconds", 0.0))
		_subtitles.show_note(tr("note.new_signal") % ("%s — %s" % [id, StoryText.fill(tr("sig.%s.short" % id))]), maxf(hold, 3.0), hold > 0.0)
		AudioDirector.play_sfx("blip", -8.0, 1.2))
	sim.signals.conflict_found.connect(func(fact: String) -> void:
		note(tr("note.conflict") % tr("fact.%s" % fact)))
	# (a trip's note and jolt come as the breaker handle lands: PowerConsole.breaker_landed)
	sim.power.reset_refused.connect(func(demand: int) -> void:
		note(tr("note.reset_refused") % [demand, sim.power.capacity]))
	sim.power.reset_locked.connect(func(left: float) -> void:
		note(tr("note.reset_locked") % PowerConsole.mmss(left), 4.0))
	sim.power.load_shed.connect(func(id: String) -> void:
		note(tr("note.load_shed") % tr(str(sim.power.definition(id).get("label_key", id)))))
	# Her trust is never a number on screen: it shows as how she takes what you say.
	sim.world.trust_changed.connect(func(delta: int) -> void:
		if sim.world.is_flag("mara.contacted") or sim.world.is_flag("mara.in_station"):
			note(tr("note.trust_up" if delta > 0 else "note.trust_down"), 2.5))


## Over capacity, the way out is to switch something off. Tripped from outside the panel (the
## generator trap, the ENSAIO) with the load within capacity, there is nothing to switch off: only
## the relays' lockout to wait out (playtest 13/10: told to switch something off, Allan pressed RESET
## four times on a breaker locked for five minutes).
func _note_trip(sim: Simulation) -> void:
	if sim.power.breaker_ok:
		return
	if sim.power.demand() > sim.power.capacity:
		note(tr("note.breaker") % [sim.power.demand(), sim.power.capacity])
	else:
		note(tr("note.breaker_locked") % PowerConsole.mmss(sim.power.lockout_left), 5.0)


## One box-projected reflection probe per room (wet floors, steel, CRT glass reflect the room they
## are in, not a generic sky) plus screen-space reflections on medium/high.
func _build_reflections() -> void:
	for rect in [RADIO_ROOM, ARCHIVE, ENERGY, WORKSHOP, CORRIDOR]:
		var r: Rect2 = rect
		var probe := ReflectionProbe.new()
		probe.size = Vector3(r.size.x, StationBuilder.HEIGHT, r.size.y)
		probe.position = Vector3(r.get_center().x, StationBuilder.HEIGHT * 0.5, r.get_center().y)
		probe.box_projection = true
		probe.interior = true
		probe.enable_shadows = true
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.max_distance = 30.0
		probe.blend_distance = 0.6
		probe.origin_offset = Vector3(0, -0.6, 0)   # capture from eye height
		add_child(probe)


## Trapeze hanger under a duct piece (0.66 × 0.51 m section, top at 2.62 m): two threaded rods to
## the ceiling and an angle bar under the duct (QA: the duct hung in the air).
func _duct_hanger(duct: Node, at: Vector3) -> void:
	var steel := StationBuilder.surface("pipe")
	var top := 2.36 + 0.256
	for dz in [-0.37, 0.37]:
		var rod := StationBuilder.box(self, Vector3(0.016, StationBuilder.HEIGHT - top + 0.27, 0.016), Vector3(at.x, (StationBuilder.HEIGHT + top - 0.27) * 0.5, at.z + dz), steel)
		rod.set_meta("qa_attach", duct)
	var bar := StationBuilder.box(self, Vector3(0.05, 0.03, 0.8), Vector3(at.x, 2.36 - 0.256 - 0.015, at.z), steel)
	bar.set_meta("qa_attach", duct)


## Furniture and clutter from Poly Haven (CC0), room by room. Every piece is a real model; the
## positions were set by eye in captures. Collision boxes only where the player could walk into it.
func _dress_cc0() -> void:
	# --- Radio room
	# The radio room chair gets a solid shape so the player cannot walk through it (PLAYTEST 02):
	# measured from the mesh, a block over the legs' footprint up to the seat (0.5 m) and the back
	# as a slab; both stay under eye-to-worktop lines, so the radio and the notes still answer.
	var chair := Kit.place(self, "SchoolChair_01", Vector3(0.1, 0, -6.85), 172.0)
	var chair_body := StaticBody3D.new()
	for spec in [[Vector3(0.56, 0.5, 0.66), Vector3(0, 0.25, -0.01)], [Vector3(0.46, 0.5, 0.07), Vector3(0, 0.75, -0.22)]]:
		var chair_shape := CollisionShape3D.new()
		var cb := BoxShape3D.new()
		cb.size = spec[0]
		chair_shape.shape = cb
		chair_shape.position = spec[1]
		chair_body.add_child(chair_shape)
	chair.add_child(chair_body)
	_place_on_wall("wall_clock", Vector3(-1.15, 2.05, -8.38), 0.0)
	_freq_card(Vector3(-0.95, 1.32, -8.398))
	Kit.place(self, "korean_fire_extinguisher_01", Vector3(3.62, 0, -7.95), -30.0)
	Kit.place(self, "cardboard_box_01", Vector3(-3.55, 0, -1.65), 8.0)
	Kit.place(self, "cardboard_box_01", Vector3(-3.5, 0.34, -1.7), -14.0)
	Kit.place(self, "security_camera_01", Vector3(3.6, 2.45, -1.585), -135.0).position.y = 2.45   # mount flush on the wall
	# The north-west corner: the station's shelf of radio logs and manuals (the archive's model).
	var logs := Node3D.new()
	logs.name = "LogShelf"
	logs.position = Vector3(-3.63, 0, -7.74)   # between the corner and the pilaster at z −6.9
	add_child(logs)
	Kit.place(logs, "steel_frame_shelves_01", Vector3.ZERO, 90.0, 0.1, "shelf")
	_stock_shelf(logs, 23)
	StationBuilder.box(logs, Vector3(0.5, 2.1, 1.1), Vector3(0, 1.05, 0), StationBuilder.surface("furniture"), true).visible = false
	# --- Corridor
	Kit.place(self, "korean_fire_extinguisher_01", Vector3(-1.75, 0, 1.0), 180.0)
	_place_on_wall("wall_clock", Vector3(-6.1, 2.05, -1.12), 0.0)
	Kit.place(self, "old_military_crate", Vector3(5.6, 0, 0.82), 0.0)   # against the wall, out of Mara's way to the door
	Kit.place(self, "cardboard_box_01", Vector3(10.9, 0, -0.85), 20.0)
	Kit.place(self, "metal_trash_can", Vector3(-11.6, 0, -0.3), 90.0)   # can + lid, 1.8 m long: along the end wall
	# --- Archive
	for i in 3:
		var shelf := Node3D.new()   # one node per shelf and its stock: chapter 2 slides the last one out
		shelf.name = "Shelf%d" % i
		shelf.position = Vector3(-10.62 if i < 2 else -10.55, 0, -5.9 + i * 1.3)   # the last one clears the K door frame
		add_child(shelf)
		Kit.place(shelf, "steel_frame_shelves_01", Vector3.ZERO, 90.0, 0.1, "shelf")
		_stock_shelf(shelf, 31 + i)
		StationBuilder.box(shelf, Vector3(0.5, 2.1, 1.1), Vector3(0, 1.05, 0), StationBuilder.surface("furniture"), true).visible = false
	Kit.place(self, "metal_office_desk", Vector3(-6.08, 0, -4.0), -90.0, 1.0, "desk")
	StationBuilder.box(self, Vector3(0.95, 0.8, 2.0), Vector3(-6.08, 0.4, -4.0), StationBuilder.surface("furniture"), true).visible = false
	Kit.place(self, "desk_lamp_arm_01", Vector3(-5.95, 0.79, -4.75), -120.0)
	var desk_light := SpotLight3D.new()   # the desk lamp is on: a warm pool on the desk
	desk_light.light_color = StationBuilder.WARM_BULB
	desk_light.light_energy = 2.0
	desk_light.spot_range = 2.5
	desk_light.spot_angle = 50.0
	desk_light.shadow_enabled = true
	desk_light.position = Vector3(-6.2, 1.45, -4.45)
	desk_light.rotation_degrees = Vector3(-80, -30, 0)
	add_child(desk_light)
	_room_lights.append(desk_light)
	Kit.place(self, "office_notepads", Vector3(-6.15, 0.79, -4.2), -90.0)
	Kit.place(self, "cardboard_box_01", Vector3(-9.6, 0, -6.05), 4.0)
	# --- Energy room
	Kit.place(self, "utility_box_02", Vector3(-4.85, 0, 3.2), -90.0)
	Kit.place(self, "utility_box_01", Vector3(-4.85, 0, 4.4), -90.0)
	Kit.place(self, "old_military_compressor", Vector3(-5.35, 0, 6.3), 180.0, 1.0, "prop", true)   # its origin is 4 m off the mesh
	Kit.place(self, "Barrel_01", Vector3(-10.45, 0, 6.95), 0.0)
	Kit.place(self, "Barrel_01", Vector3(-10.4, 0, 6.3), 40.0)
	Kit.place(self, "metal_jerrycan_green", Vector3(-6.9, 0, 7.15), 12.0)
	Kit.place(self, "korean_fire_extinguisher_01", Vector3(-7.0, 0, 1.55), 0.0)
	for spec in [[Vector3(-4.85, 0.7, 3.8), Vector3(0.95, 1.4, 2.0)], [Vector3(-5.35, 0.6, 6.3), Vector3(0.7, 1.2, 1.7)], [Vector3(-10.42, 0.45, 6.6), Vector3(0.6, 0.9, 1.3)]]:
		StationBuilder.box(self, spec[1], spec[0], StationBuilder.surface("furniture"), true).visible = false
	# --- Workshop
	Kit.place(self, "industrial_storage_cart", Vector3(6.4, 0, 6.85), 180.0)
	Kit.place(self, "metal_tool_chest", Vector3(6.0, 1.292, 6.95), 180.0)   # on the cart's deck, not its rails
	Kit.place(self, "bench_vice_01", Vector3(6.9, 1.292, 6.7), 180.0)
	Kit.place(self, "tool_cart", Vector3(4.95, 0, 4.2), 90.0)
	Kit.place(self, "metal_jerrycan_green", Vector3(5.0, 0, 2.6), 80.0)
	Kit.place(self, "Barrel_01", Vector3(4.95, 0, 1.75), 0.0)
	Kit.place(self, "old_tyre", Vector3(10.6, 0, 1.75), 0.0)
	# The east wall between the robot console and the lift: a parts shelf (the archive's steel shelf).
	var parts := Node3D.new()
	parts.name = "PartsShelf"
	parts.position = Vector3(10.63, 0, 5.7)
	parts.rotation_degrees.y = 180.0   # the archive's shelf turned round: its binders face the room
	add_child(parts)
	Kit.place(parts, "steel_frame_shelves_01", Vector3.ZERO, 90.0, 0.1, "shelf")
	_stock_shelf(parts, 57)
	# Along the north wall, clear of the door: a long ammunition crate with a box on it, and the
	# workshop's power box on the wall above.
	Kit.place(self, "old_military_crate", Vector3(9.35, 0, 2.04), 0.0)
	Kit.place(self, "cardboard_box_01", Vector3(9.0, 0.302, 1.85), -8.0).position.y = 0.302
	_place_on_wall("power_box_01", Vector3(9.55, 1.45, 1.40), 0.0)
	for spec in [[Vector3(6.4, 0.7, 6.85), Vector3(1.6, 1.4, 1.1)], [Vector3(4.95, 0.5, 4.2), Vector3(0.75, 1.0, 1.3)],
			[Vector3(10.63, 1.05, 5.7), Vector3(0.5, 2.1, 1.1)], [Vector3(9.35, 0.16, 1.86), Vector3(1.8, 0.32, 0.98)]]:
		StationBuilder.box(self, spec[1], spec[0], StationBuilder.surface("furniture"), true).visible = false


## Chapter 2 (CHAPTER_02): Mara in the station, feeder K's cable from the power room across the
## corridor into the archive, its tag (K4), and the welded door behind the last archive shelf (K5).
func _build_chapter2() -> void:
	var b := StationBuilder
	# Her chair, behind her spot by the map table (she sits there when there is nothing to do).
	var face := (MaraActor.SPOTS["home"]["face"] as Vector3).normalized()
	var seat := (MaraActor.SPOTS["home"]["pos"] as Vector3) - face * MaraActor.SEAT_BACK
	Kit.place(self, "SchoolChair_01", seat, rad_to_deg(atan2(face.x, face.z)))
	StationBuilder.box(self, Vector3(0.44, 0.5, 0.44), seat + face * 0.07 + Vector3(0, 0.25, 0), StationBuilder.surface("furniture"), true).visible = false
	if Sim.sim.world.is_flag("mara.in_station"):   # chapter 5: she may have walked out on night six
		_mara = MaraActor.new()
		_mara.name = "Hellem"
		add_child(_mara)
		# Her mug's place, on an old drum at her left (a small one: its lid at 0.76 m, under her hand
		# where the drink clip takes the mug and puts it back).
		var drum := Kit.place(self, "Barrel_01", MUG_DRUM, 20.0, 0.86, "prop", true)
		drum.name = "MugDrum"
		_mara.set_mug_rest(Transform3D(Basis(), MUG_REST))
	# Cable K: down the power room, through the corridor ceiling, along the archive to the wall.
	var run := [Vector3(-9.3, 2.66, 6.4), Vector3(-9.3, 2.66, -1.6), Vector3(-10.85, 2.66, -1.6),
		Vector3(-10.85, 2.66, -2.55), Vector3(-10.85, 2.2, -2.55)]
	for i in run.size() - 1:
		b.pipe(self, run[i], run[i + 1], 0.028)
	# Its tag: a brass plate on a short wire under the cable in the corridor, stamped on both faces
	# (it was a 16 cm sliver seen edge-on, its text spilling onto the beam beside it).
	var plate_y := 2.5
	var brass := b.paint(Color(0.66, 0.53, 0.26), 0.42, 0.85)
	var wire := b.box(self, Vector3(0.004, 2.632 - (plate_y + 0.06), 0.004), Vector3(-9.3, (2.632 + plate_y + 0.06) * 0.5, -0.3), b.paint(Color(0.3, 0.3, 0.3), 0.5, 0.8))
	wire.set_meta("dynamic", true)
	var tag := b.box(self, Vector3(0.006, 0.12, 0.32), Vector3(-9.3, plate_y, -0.3), brass)
	tag.set_meta("dynamic", true)
	tag.set_meta("qa_attach", wire)   # it hangs from its wire (QA: one object)
	for side in [-1.0, 1.0]:
		var text := Label3D.new()
		text.text = tr("station.k_tag")
		text.font = UiTheme.stencil()
		text.font_size = 26
		text.pixel_size = 0.001
		text.width = 280.0
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.modulate = Color(0.16, 0.12, 0.06)
		text.outline_size = 0
		text.double_sided = false
		text.shaded = true
		text.position = Vector3(-9.3 + side * 0.0035, plate_y, -0.3)
		text.rotation_degrees.y = 90.0 * side   # each face read from its own end of the corridor
		add_child(text)
	var tag_use := Interactable.new("station.k_tag.read", Vector3(0.5, 0.5, 0.6))
	tag_use.position = Vector3(-9.3, 2.3, -0.3)
	add_child(tag_use)
	tag_use.used.connect(func(_p: Node) -> void:
		if Sim.sim.is_available("K4") and not Sim.sim.signals.is_discovered("K4"):   # a clue of night 2 only
			Sim.intent({"type": "signal.observe", "id": "K4"})
		note(tr("station.k_tag.text"), 5.0))
	# The welded door in the archive's west wall, hidden by the last shelf.
	var door := Node3D.new()
	door.name = "KDoor"
	door.position = Vector3(-10.88, 0, -3.3)
	door.set_meta("qa_float_ok", true)   # set in the archive wall; behind it its shaft is a pit
	add_child(door)
	# Meshy (realistic, Auto Split): a steel bulkhead door in its concrete frame, the leaf cut out on
	# its hinges (dev/articulate) and a doorway opened through the block's back. The frame's back sits
	# in the archive's west wall; the leaf's hinges are on its south edge. "Leaf" turns about them
	# (−105° opens it into the archive); "Welds" are the fresh beads Hellem cuts.
	var block := K_DOOR_MODEL.instantiate() as Node3D
	door.set_meta("qa_embed_ok", true)   # the frame's back is set into the wall
	block.position = Vector3(-0.025, 0, 0.054)
	block.rotation_degrees.y = 90.0
	door.add_child(block)
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	leaf.position = K_HINGE
	door.add_child(leaf)
	HingeCreak.attach(door, leaf, door.to_global(K_HINGE + Vector3(0, 1.0, 0)), -4.0, 0.7)   # groans as long as it swings
	var pivot := Console.joint(block, "leaf")
	var held := pivot.global_transform
	pivot.get_parent().remove_child(pivot)
	leaf.add_child(pivot)
	pivot.global_transform = held
	_weld = WeldBar.new()
	door.add_child(_weld)
	_weld.build(leaf)
	_k_handle = Node3D.new()
	_k_handle.name = "Handle"
	_k_handle.position = K_GRIP - K_HINGE
	leaf.add_child(_k_handle)
	var stencil := b.stencil(leaf, "station.k_door", Vector3(0.255, 1.55, 0.0) - K_HINGE, Vector3(1, 0, 0), 44)
	stencil.modulate = Color(0.55, 0.16, 0.12, 0.8)
	# The leaf is solid: it turns with the leaf and pushes the player aside rather than passing
	# through him (its steel spans 37 cm, from 0.39 m behind its hinge line to it).
	var leaf_body := AnimatableBody3D.new()
	leaf_body.name = "LeafBody"
	leaf_body.sync_to_physics = false
	var leaf_shape := CollisionShape3D.new()
	var leaf_box := BoxShape3D.new()
	leaf_box.size = Vector3(0.38, 1.85, 1.0)
	leaf_shape.shape = leaf_box
	leaf_shape.position = Vector3(-0.196, 1.125, -0.508)
	leaf_body.add_child(leaf_shape)
	leaf.add_child(leaf_body)
	if Sim.sim.world.is_flag("k49.open"):   # cut open on night four: it stands open
		_pose_k49_open(door)
	if Sim.sim.mission_data().has("k_network"):
		_build_k_shaft(door)
	if not Sim.sim.signals.is_defined("K5"):
		# Later chapters: the door was found on night four; its shelf already stands pulled out.
		_k_revealed = true
		_shelf_pose(get_node("Shelf2") as Node3D, 1.0)
		return
	var gap := Interactable.new("station.shelf_gap", Vector3(0.7, 1.6, 0.5))
	gap.name = "ShelfGap"
	gap.position = Vector3(-10.3, 1.0, -2.55)
	add_child(gap)
	gap.used.connect(func(_p: Node) -> void:
		Sim.intent({"type": "signal.observe", "id": "K5"}))


## Chapter 4: behind door K-49, the shaft the K cable goes down in, with a ladder; while Hellem cuts
## the welds, sparks and a white-blue flicker at the door.
func _build_k_shaft(door: Node3D) -> void:
	var b := StationBuilder
	var dark := b.paint(Color(0.06, 0.06, 0.06), 0.95)
	var shaft := Node3D.new()
	shaft.name = "KShaft"
	door.add_child(shaft)
	for spec in [[Vector3(0.1, 2.6, 1.2), Vector3(-1.3, 1.3, 0)], [Vector3(1.2, 2.6, 0.1), Vector3(-0.7, 1.3, -0.6)],
			[Vector3(1.2, 2.6, 0.1), Vector3(-0.7, 1.3, 0.6)], [Vector3(1.2, 0.1, 1.2), Vector3(-0.7, 2.65, 0)]]:
		b.box(shaft, spec[0], spec[1], dark).set_meta("qa", "wall")
	# The pit under it, down to line K's level, and its ladder under the doorway: steel stiles that
	# rise a metre above the sill to hold on to, rungs every 30 cm, on brackets off the pit's wall.
	var pit := b.paint(Color(0.035, 0.035, 0.035), 0.95)
	for spec in [[Vector3(1.1, K_PIT, 0.05), Vector3(-0.7, -K_PIT * 0.5, -0.575)], [Vector3(1.1, K_PIT, 0.05), Vector3(-0.7, -K_PIT * 0.5, 0.575)],
			[Vector3(0.085, K_PIT - 0.003, 1.1), Vector3(-0.1575, -(K_PIT + 0.003) * 0.5, 0)],   # (its top just under the archive floor's edge)
			# its far wall, with the way on at the bottom (to line K: Hellem goes on through it, ch. 5)
			[Vector3(0.05, K_PIT, 0.45), Vector3(-1.275, -K_PIT * 0.5, -0.325)],
			[Vector3(0.05, K_PIT - PASSAGE_H, 0.65), Vector3(-1.275, -(K_PIT - PASSAGE_H) * 0.5, PASSAGE_Z)],
			[Vector3(1.1, 0.05, 1.1), Vector3(-0.7, -K_PIT, 0)],
			# the passage: floor, sides, roof and, two metres in, black
			[Vector3(1.8, 0.05, 0.65), Vector3(-2.2, -K_PIT, PASSAGE_Z)],
			[Vector3(1.8, PASSAGE_H, 0.05), Vector3(-2.2, -K_PIT + PASSAGE_H * 0.5, PASSAGE_Z - 0.35)],
			[Vector3(1.8, PASSAGE_H, 0.05), Vector3(-2.2, -K_PIT + PASSAGE_H * 0.5, PASSAGE_Z + 0.35)],
			[Vector3(1.8, 0.05, 0.75), Vector3(-2.2, -K_PIT + PASSAGE_H, PASSAGE_Z)]]:
		b.box(shaft, spec[0], spec[1], pit).set_meta("qa", "wall")
	b.box(shaft, Vector3(0.05, PASSAGE_H, 0.65), Vector3(-3.1, -K_PIT + PASSAGE_H * 0.5, PASSAGE_Z), b.paint(Color.BLACK, 1.0)).set_meta("qa", "wall")
	for z in [-LADDER_HALF, LADDER_HALF]:
		b.pipe(shaft, Vector3(K_LADDER_X, -K_PIT, z), Vector3(K_LADDER_X, 1.0, z), 0.022)
		for y in [-0.15, -1.6]:
			b.pipe(shaft, Vector3(K_LADDER_X, y, z), Vector3(-0.15, y, z), 0.015)
	var rung := -K_PIT + 0.3
	while rung < 0.0:
		b.pipe(shaft, Vector3(K_LADDER_X, rung, -LADDER_HALF), Vector3(K_LADDER_X, rung, LADDER_HALF), 0.014)
		rung += 0.3
	# The K cable going down the west wall, through a cast-iron junction box at chest height (Meshy;
	# the cable under the box is its own part: it is the one that drops when the cable is cut).
	var riser := K_RISER_MODEL.instantiate() as Node3D
	riser.name = "KRiser"
	riser.position = Vector3(-1.174, RISER_Y, -0.3)
	riser.rotation_degrees.y = 90.0   # its front towards the archive
	shaft.add_child(riser)
	_riser_lower = Console.joint(riser, "lower")
	b.pipe(shaft, Vector3(-1.19, RISER_Y + 1.0, -0.3), Vector3(-1.19, 2.6, -0.3), 0.04)
	_riser_run = Node3D.new()
	shaft.add_child(_riser_run)
	b.pipe(_riser_run, Vector3(-1.19, -K_PIT + 0.1, -0.3), Vector3(-1.19, RISER_Y + 0.01, -0.3), 0.04)
	# Insulated cable cutters on a hook on the shaft's back wall, beside the cable box:
	# seen through the doorway with the cable they are for. Their own object, not part of the door.
	var hook := Node3D.new()
	hook.name = "K49Cutters"
	hook.position = door.position
	add_child(hook)
	b.cylinder(hook, 0.008, 0.07, Vector3(-1.215, 1.83, CUTTERS_Z), Vector3(0, 0, 90), b.paint(Color(0.2, 0.2, 0.2), 0.5, 0.6))
	_build_cutting_kit()
	_cutters = _make_cutters()
	_cutters.position = Vector3(-1.225, 1.81, CUTTERS_Z)
	_cutters.rotation_degrees.y = 90.0   # flat against the wall, its face to the doorway
	hook.add_child(_cutters)
	# Line K keeps its own lamp down the shaft, red, like Sala K's: the cable and the ladder show.
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.25, 0.18)
	glow.light_energy = 0.7
	glow.omni_range = 2.6
	glow.light_energy = 0.5
	glow.position = Vector3(-0.75, 0.55, 0.48)   # against the side wall: clear of her as she climbs
	shaft.add_child(glow)
	var deep := OmniLight3D.new()   # and one from the way on at the bottom (line K's own)
	deep.light_color = glow.light_color
	deep.light_energy = 0.4
	deep.omni_range = 2.2
	deep.position = Vector3(-1.8, -K_PIT + 1.5, PASSAGE_Z)
	shaft.add_child(deep)
	# Cutting sparks: thin streaks along their flight, white-hot to orange, gone in half a second.
	_k_sparks = GPUParticles3D.new()
	_k_sparks.amount = 90
	_k_sparks.lifetime = 0.5
	_k_sparks.emitting = false
	_k_sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1, 0.3, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.8
	pm.gravity = Vector3(0, -9.8, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.8))
	fade.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
	fade.add_point(0.4, Color(1.0, 0.7, 0.3))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	_k_sparks.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.0015, 0.02)   # a fine streak (4 mm by 3.5 cm read as a stick in close-up)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(1.6, 1.3, 0.9)   # over-bright: the glow catches them
	quad.material = sm
	_k_sparks.draw_pass_1 = quad
	_k_sparks.position = Vector3(0.06, 1.2, 0.45)
	door.add_child(_k_sparks)
	_k_flash = OmniLight3D.new()
	_k_flash.light_color = Color(0.75, 0.85, 1.0)
	_k_flash.omni_range = 2.5   # (4 m at full glare washed the leaf and frame out to flat white)
	_k_flash.light_energy = 0.0
	_k_flash.light_specular = 0.2   # a broad glow: full specular drew white streaks on her hair and jacket
	_k_flash.position = Vector3(0.3, 1.2, 0.45)
	door.add_child(_k_flash)
	if (Sim.sim.mission_data().get("acts", {}) as Dictionary).has("cut_riser"):
		# Chapter 5: the operator cuts the K cable here himself, insulated cutters off their hook.
		var riser_use := Interactable.new("station.k_riser", Vector3(0.9, 1.4, 0.9))
		riser_use.position = Vector3(-0.7, 1.3, 0)
		door.add_child(riser_use)
		riser_use.used.connect(func(_p: Node) -> void:
			if Sim.sim.act_available("cut_riser"):
				Sim.intent({"type": "act", "id": "cut_riser"})
			elif not Sim.sim.world.is_flag("k49.open"):
				note(tr("station.k49_welded"), 3.0))


func _update_k_door(sim: Simulation) -> void:
	var door := get_node_or_null("KDoor") as Node3D
	if door == null or _k_sparks == null:
		return
	var dt := get_process_delta_time()
	if not _hoses.is_empty() and not RenderingServer.frame_pre_draw.is_connected(_update_hoses):
		RenderingServer.frame_pre_draw.connect(_update_hoses)   # after her skeleton has moved (it lagged a frame)
	_spark_hold = maxf(0.0, _spark_hold - dt)
	# Her torch lit at the door: sparks and the white-hot glare only while its flame is on the bar
	# welded across the gap (measured from the nozzle to the steel: on within its flame's 3.5 cm, off
	# past 4 cm, so the clip's sway does not flicker it); off it, just the flame.
	# Lit by its striker once she has knelt with the nozzle at a bead (a crack and a spit of sparks).
	if _mara and _mara.torch_ready() and not _mara.torch_burning:
		var nozzle := _mara.torch_flame()
		if _bead_gap(door, nozzle) < 0.1:
			_mara.torch_burning = true
			_k_sparks.global_position = nozzle
			_spark_hold = 0.15
			AudioDirector.play_at("click", nozzle, self, -6.0, 0.6)
	var flame := _mara.torch_flame() if _mara and _mara.torch_lit() else Vector3.INF
	var gap := _bead_gap(door, flame)
	_cutting = gap < (0.04 if _cutting else WeldBar.FLAME)   # its flame (3.5 cm) on the steel
	var touching := _cutting
	_k_sparks.emitting = touching or _spark_hold > 0.0
	# Lit, the flame comes up over half a second (with the pop of its lighting); its light sits a
	# hand's width back from the plate, so the plate shows a broad glow, never a blown-out spot.
	if flame != Vector3.INF and _torch_lit_t == 0.0:
		AudioDirector.play_at("thunk", flame, self, -12.0, 2.2)
	_torch_lit_t = _torch_lit_t + get_process_delta_time() if flame != Vector3.INF else 0.0
	var up := clampf(_torch_lit_t / 0.5, 0.0, 1.0)
	if flame != Vector3.INF:
		_k_sparks.global_position = flame
		_k_flash.global_position = flame + Vector3(0.16, 0.06, 0)
	# The glare wavers as the metal melts: a new level every tenth of a second, eased into (a new
	# random level every frame was a strobe); steady with "reduce effects".
	_glare_next -= dt
	if _glare_next <= 0.0:
		_glare_next = 0.1
		_glare_aim = 0.9 if Settings.get_value("access/reduce_effects") else randf_range(0.6, 1.2)
	var want := _glare_aim * 0.5 if touching else 0.22 * up
	_k_flash.light_energy = lerpf(_k_flash.light_energy, want, 1.0 - exp(-14.0 * dt))
	if flame != Vector3.INF and _torch_roar == null:
		_torch_roar = AudioDirector.loop_3d("torch", _k_flash, "SFX", -14.0)
	if _torch_roar:
		# the roar comes up with the flame (half a second from the striker), louder on the metal
		var roar := -80.0 if flame == Vector3.INF else (-6.0 if touching else -14.0 + linear_to_db(maxf(up, 0.05)))
		# onto the metal and off it the roar swells and eases in a tenth of a second, as the glare does
		_torch_roar.volume_db = roar if flame == Vector3.INF else lerpf(_torch_roar.volume_db, roar, 1.0 - exp(-14.0 * dt))
	if sim.world.is_flag("k.cut.riser") and not _riser_cut:
		_cut_riser(door)
	# The flame cuts the bar's kerf where it plays on it, at the pace of the night's clock.
	var game_dt := clampf(sim.clock.time_s - _k_clock, 0.0, 1.0) if _k_clock >= 0.0 else 0.0
	_k_clock = sim.clock.time_s
	if _weld:   # (open, its cut faces go on cooling)
		_weld.burn(flame if not _k49_open else Vector3.INF, game_dt)
	if sim.world.is_flag("k49.open") and not _k49_open:
		_k49_open = true
		# Cut through (her torch did it; should a sliver still hold, it gives now with a clank and
		# its slag). The leaf is free but does not move until Hellem pulls it by its handle.
		if _weld and _weld.snap_rest():
			AudioDirector.play_at("clank", door.to_global(Vector3(WeldBar.FACE_X, WeldBar.Y0, WeldBar.KERF_Z)), self, -4.0, 0.8)
		_leaf_state = "free"
		if _mara and _mara.visible:
			_mara.door_handle = _k_handle
			_mara.door_pull = ""
		else:   # no one to open it (dev): it stays shut
			_leaf_state = "rest"
	_swing_k_leaf(door, dt)


## Door K-49's freed leaf, moved by what moves it: while Hellem's hand pulls its handle it gathers
## way (LEAF_PULL); once she lets go it swings on by itself and its hinges' friction stops it at
## K_OPEN_DEG, short of the hinge knuckles (it groans all the way: HingeCreak).
func _swing_k_leaf(door: Node3D, dt: float) -> void:
	var leaf := door.get_node("Leaf") as Node3D
	var angle := -leaf.rotation_degrees.y
	match _leaf_state:
		"free":
			if _mara and _mara.door_pull == "pull":
				_leaf_state = "pulled"
		"pulled":
			_leaf_speed += LEAF_PULL * dt
			angle += _leaf_speed * dt
			if _mara == null or _mara.door_pull != "pull":
				_leaf_state = "coast"
				_leaf_decel = _leaf_speed * _leaf_speed / (2.0 * maxf(K_OPEN_DEG - angle, 1.0))
		"coast":
			_leaf_speed = maxf(_leaf_speed - _leaf_decel * dt, 0.0)
			angle += _leaf_speed * dt
			if angle >= K_OPEN_DEG or _leaf_speed <= 0.0:
				angle = minf(angle, K_OPEN_DEG)
				_leaf_state = "rest"
				note(tr("station.k49_open"), 4.0)   # open, now that it is
				if _mara:
					_mara.door_handle = null
					_mara.door_pull = ""
		_:
			return
	leaf.rotation_degrees.y = -angle


## Door K-49 as an earlier night left it: cut open, the leaf swung back, the bar cut through.
func _pose_k49_open(door: Node3D) -> void:
	_k49_open = true
	_leaf_state = "rest"
	(door.get_node("Leaf") as Node3D).rotation_degrees.y = -K_OPEN_DEG
	if _weld:
		_weld.pose_cut()


## How far the torch's flame is from the bar welded across door K-49 (INF when unlit); the
## nearest point on it is kept in _bead_point (where it glows).
func _bead_gap(_door: Node3D, flame: Vector3) -> float:
	if flame == Vector3.INF or _k49_open or _weld == null:
		return INF
	var best: float = _weld.gap(flame)
	_bead_point = _weld.last_point   # (the bar's own kerf cells glow where it is cut)
	return best


## Chapter 5: the K cable is cut under its junction box. A flash and sparks at the cut, and the
## cable below drops away down the shaft, swinging out from the wall.
func _cut_riser(door: Node3D) -> void:
	_riser_cut = true
	_k_sparks.position = Vector3(-1.12, RISER_Y + 0.28, -0.3)   # under the box's bottom gland
	_spark_hold = 0.6
	_flicker = maxf(_flicker, 0.5)
	AudioDirector.play_at("relay", door.global_position + Vector3(-1.1, RISER_Y + 0.28, -0.3), self, 0.0, 0.6)
	if _riser_lower:   # (in the model's own units: the import scales it by 2.5)
		var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(_riser_lower, "position", _riser_lower.position + Vector3(0, -0.05, 0.012), 0.35)
		t.parallel().tween_property(_riser_lower, "rotation_degrees:x", 8.0, 0.5).set_ease(Tween.EASE_OUT)
	var drop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(_riser_run, "position:y", -0.12, 0.35)
	drop.parallel().tween_property(_riser_run, "position:x", 0.05, 0.5)
	if _cutters:   # used and dropped on the archive floor at the door (the shaft below is a pit)
		_cutters.position = Vector3(0.6, 0.02, -0.2)   # past the sill, clear of the swung leaf and the shelf
		_cutters.rotation_degrees = Vector3(-90, 114, 0)   # lying flat, handles out into the room


func _build_cutting_kit() -> void:
	var b := StationBuilder
	_kit = GAS_KIT_MODEL.instantiate() as Node3D
	_kit.name = "GasKit"
	_kit.position = KIT_CYLINDERS
	_kit.rotation_degrees.y = 200.0   # its regulators towards the door
	add_child(_kit)
	var case := b.box(self, Vector3(0.52, 0.05, 0.3), KIT_CASE + Vector3(0, 0.025, 0), b.paint(Color(0.24, 0.27, 0.22), 0.55, 0.4), true)
	case.name = "TorchCase"
	case.rotation.y = atan2(-KIT_TORCH_AXIS.z, KIT_TORCH_AXIS.x)   # its length along the torch
	_kit_torch = Node3D.new()
	_kit_torch.name = "KitTorch"
	add_child(_kit_torch)
	var model := MaraActor.TORCH_MODEL.instantiate() as Node3D
	var cut := Kit.section(model, MaraActor.TORCH_GRIP)
	var x := KIT_TORCH_AXIS.normalized()
	var y := Vector3.UP.cross(x).normalized()   # on its side: the bent head sideways, flat on the case
	var basis := Basis(x, y, x.cross(y))
	model.transform = Transform3D(basis * Basis.from_scale(model.scale), KIT_TORCH_GRIP - basis * ((cut["center"] as Vector3) * model.scale))
	_kit_torch.add_child(model)
	for color in [Color(0.55, 0.08, 0.06), Color(0.1, 0.32, 0.14)]:
		var hose := MeshInstance3D.new()
		hose.mesh = ImmediateMesh.new()
		hose.material_override = b.paint(color, 0.7)
		hose.set_meta("qa", "cable")
		hose.set_meta("qa_embed_ok", true)   # it runs into the regulators and the torch, and lies against the case
		add_child(hose)
		_hoses.append(hose)
	if _mara:
		_mara.kit_torch = _kit_torch
	_update_hoses()


## The twin hose: off the regulators, down to the floor, round the torch's case (never across it)
## and up into the torch's hose end, in her hand or on the case. Rebuilt only when the torch moves.
func _update_hoses() -> void:
	if _hoses.is_empty():
		return
	var torch := _kit_torch.get_child(0) as Node3D
	if _mara and _mara._torch and _mara._torch.is_visible_in_tree():
		torch = _mara._torch.get_child(0) as Node3D
	var box := Kit._local_aabb(torch)
	var tail := torch.global_transform * Vector3(box.position.x, (Kit.section(torch, 0.02)["center"] as Vector3).y, 0.0)
	var back := (torch.global_transform.basis * Vector3(-1, 0, 0)).normalized()
	var start := _kit.global_transform * KIT_REGULATOR
	if start.distance_to(_hose_from) < 0.0005 and tail.is_equal_approx(_hoses[0].get_meta("to", Vector3.INF)):
		return
	_hose_from = start
	_hoses[0].set_meta("to", tail)
	var along := KIT_TORCH_AXIS.normalized()
	var across := Vector3.UP.cross(along)
	var flat_back := Vector3(back.x, 0.0, back.z).normalized() if Vector2(back.x, back.z).length() > 0.1 else -along
	# Through: below the regulators, the case's far side, round its end, behind the torch's tail.
	var path: Array[Vector3] = [start, Vector3(start.x, 0.0, start.z) + (KIT_CASE - start) * Vector3(0.2, 0, 0.2),
		KIT_CASE + across * 0.24 - along * 0.05, KIT_CASE + across * 0.2 - along * 0.36,
		Vector3(tail.x, 0.0, tail.z) + flat_back * 0.22, tail]
	var side := across * 0.008
	for i in 2:
		var off := side * (1.0 if i == 0 else -1.0)
		var points: Array[Vector3] = []
		for k in path.size() - 1:
			var a := path[maxi(k - 1, 0)]
			var b := path[k]
			var c := path[k + 1]
			var d := path[mini(k + 2, path.size() - 1)]
			for step in 4:
				var t := float(step) / 4.0
				var q := 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)
				q.y = maxf(q.y, 0.009)   # it lies on the floor, never through it
				points.append(q + off)
		points.append(path[path.size() - 1] + off)
		_hose_mesh(_hoses[i].mesh as ImmediateMesh, points, 0.008)


static func _hose_mesh(mesh: ImmediateMesh, points: Array[Vector3], radius: float) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 6
	var rings: Array = []
	for k in points.size():
		var along := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		var u := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var v := along.cross(u)
		var ring: Array = []
		for j in SIDES:
			var a := TAU * j / SIDES
			ring.append([points[k] + (u * cos(a) + v * sin(a)) * radius, u * cos(a) + v * sin(a)])
		rings.append(ring)
	for k in rings.size() - 1:
		for j in SIDES:
			var j2 := (j + 1) % SIDES
			for c in [[k, j], [k + 1, j], [k + 1, j2], [k, j], [k + 1, j2], [k, j2]]:
				var vert: Array = rings[c[0]][c[1]]
				mesh.surface_set_normal(vert[1])
				mesh.surface_add_vertex(vert[0])
	mesh.surface_end()


## Long-handled insulated cable cutters (Meshy, realistic: olive steel, red rubber grips), held by
## the top of their head: the tool's own up is +Y (head at the origin, handles down), its flat face +Z.
func _make_cutters() -> Node3D:
	var tool := Node3D.new()
	tool.name = "Cutters"
	var model := CUTTERS_MODEL.instantiate() as Node3D
	tool.add_child(model)
	var box := Kit._local_aabb(model)
	model.position = -Vector3(box.get_center().x, box.end.y, box.get_center().z) * model.scale
	for n in model.find_children("*", "MeshInstance3D", true, false):
		n.set_meta("qa", "prop")
	return tool


## The last archive shelf slides out from the wall once the door behind it is known (K5).
func _reveal_k_door() -> void:
	_k_revealed = true
	var gap := get_node_or_null("ShelfGap") as Interactable
	if gap:   # the gap is where the shelf goes
		gap.enabled = false
	var shelf := get_node("Shelf2") as Node3D
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(func(e: float) -> void: _shelf_pose(shelf, e), 0.0, 1.0, 3.2)
	AudioDirector.play_at("chair", shelf.global_position + Vector3(0, 0.5, 0), self, -4.0, 0.55)


## The last archive shelf on its way from the wall (e = 0, in front of door K-49) to the corner
## (e = 1): out into the room first (clear of the door's frame and hinges), then along and round,
## so no corner of it passes through a wall (dev measure: 2 cm at the closest).
func _shelf_pose(shelf: Node3D, e: float) -> void:
	shelf.position = Vector3(lerpf(SHELF_HOME.x, SHELF_OUT.x, e) + 0.55 * sin(PI * e), 0.0,
		lerpf(SHELF_HOME.z, SHELF_OUT.z, smoothstep(0.15, 1.0, e)))
	shelf.rotation_degrees.y = SHELF_OUT_YAW * smoothstep(0.35, 0.9, e)


## The frequency card the operators taped to the wall beside the radio (the station explains
## itself: no on-screen instructions needed to know where to listen).
func _freq_card(pos: Vector3) -> void:
	var card := StationBuilder.box(self, Vector3(0.22, 0.15, 0.003), pos, StationBuilder.paint(UiTheme.PAPER, 0.95))
	card.rotation_degrees.z = -3.0
	card.set_meta("dynamic", true)
	var text := Label3D.new()
	var teo_heard: Variant = Sim.sim.world.flag("carry.teo_heard")   # Teo's frequency, added by hand
	text.text = tr("station.freq_card_teo" if teo_heard != null and int(teo_heard) >= 1 else "station.freq_card")
	text.font = UiTheme.mono()
	text.font_size = 22
	text.pixel_size = 0.0007
	text.modulate = Color(0.12, 0.12, 0.14)
	text.outline_size = 0
	text.shaded = true
	text.position = pos + Vector3(0, 0, 0.003)
	text.rotation_degrees.z = -3.0
	add_child(text)
	for corner in [Vector3(-0.1, 0.065, 0.002), Vector3(0.1, 0.065, 0.002)]:   # two strips of tape
		var tape := StationBuilder.box(self, Vector3(0.05, 0.018, 0.001), pos + corner, StationBuilder.paint(Color(0.85, 0.8, 0.62, 0.9), 0.6))
		tape.set_meta("qa_attach", card)
		tape.set_meta("dynamic", true)


## The service tunnel under the workshop, the lift shaft that reaches it and the one robot.
func _build_robot() -> void:
	var b := StationBuilder
	tunnel = TunnelSet.new()
	tunnel.name = "ServiceTunnel"
	tunnel.embedded = true
	robot = RobotBody.new()
	robot.name = "Robot"
	tunnel.robot = robot
	tunnel.position = DOCK - TunnelSet.DOCK + Vector3(0, -TUNNEL_DEPTH, 0)
	add_child(tunnel)
	# Shaft walls from the tunnel ceiling up to the workshop floor.
	var top := -0.2
	var bottom := -TUNNEL_DEPTH + 2.7
	var h := TunnelSet.SHAFT * 0.5
	var wall := b.surface("concrete_old")
	for spec in [[Vector3(TunnelSet.SHAFT + 0.4, top - bottom, 0.2), Vector3(0, 0, -h - 0.1)], [Vector3(TunnelSet.SHAFT + 0.4, top - bottom, 0.2), Vector3(0, 0, h + 0.1)],
			[Vector3(0.2, top - bottom, TunnelSet.SHAFT), Vector3(-h - 0.1, 0, 0)], [Vector3(0.2, top - bottom, TunnelSet.SHAFT), Vector3(h + 0.1, 0, 0)]]:
		var piece := b.box(self, spec[0], DOCK + spec[1] + Vector3(0, (top + bottom) * 0.5, 0), wall, true)
		piece.set_meta("dynamic", true)
	# The lift: a diamond-plate deck on two cables, flush with the floor when up.
	lift = AnimatableBody3D.new()
	lift.name = "Lift"
	lift.sync_to_physics = false
	lift.position = DOCK
	add_child(lift)
	var deck := b.box(lift, Vector3(TunnelSet.SHAFT - 0.06, 0.08, TunnelSet.SHAFT - 0.06), Vector3(0, -0.04, 0), b.surface("plate"))
	deck.set_meta("dynamic", true)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(TunnelSet.SHAFT - 0.06, 0.08, TunnelSet.SHAFT - 0.06)
	shape.shape = box
	shape.position.y = -0.04
	lift.add_child(shape)
	for x in [-0.5, 0.5]:
		var cable := b.cylinder(self, 0.012, 1.0, DOCK + Vector3(x, 0, 0), Vector3.ZERO, b.surface("pipe"))
		cable.name = "LiftCable"
		cable.set_meta("dynamic", true)
		cable.set_meta("qa_attach", lift)
		cable.visible = false
	# Amber beacon in the shaft, just under the floor: it turns while the lift moves.
	var beacon := Node3D.new()
	beacon.name = "LiftBeacon"
	beacon.position = DOCK + Vector3(0.0, -0.42, -h + 0.025)   # on the wall the robot faces
	add_child(beacon)
	var base := b.cylinder(beacon, 0.045, 0.05, Vector3.ZERO, Vector3(90, 0, 0), b.paint(Color(0.12, 0.12, 0.12), 0.6, 0.4))
	base.set_meta("qa_attach", beacon)
	var glass_mat := b.emissive(UiTheme.AMBER, 0.0)
	var glass := b.cylinder(beacon, 0.038, 0.07, Vector3(0, 0, 0.06), Vector3(90, 0, 0), glass_mat)
	glass.name = "Glass"
	glass.set_meta("qa_attach", beacon)
	var flash := OmniLight3D.new()
	flash.name = "Flash"
	flash.light_color = UiTheme.AMBER
	flash.omni_range = 3.2
	flash.light_energy = 0.0
	flash.position = Vector3(0, 0, 0.14)
	beacon.add_child(flash)
	add_child(robot)
	robot.global_position = DOCK + Vector3(0, 0.02, 0)
	var rc := consoles.get("robot") as RobotConsole
	if rc:
		rc.attach(tunnel, lift)


## Wall-hung CC0 model: `pos` is where its back touches the wall; yaw turns its face.
func _place_on_wall(id: String, pos: Vector3, yaw: float) -> void:
	var node := Kit.scene(id).instantiate() as Node3D
	node.rotation_degrees.y = yaw
	add_child(node)
	node.position = pos
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa", "prop")
	if id == "wall_clock":
		_clock_hands(node)


## The wall clocks keep the mission's time (the player reads the hour, and how close the Eco is,
## off the wall): the CC0 clock's three hands turned about the dial's centre, facing +Z.
var _clocks: Array[Dictionary] = []   # {hour, minute, second: Node3D pivots}


func _clock_hands(clock: Node3D) -> void:
	var body := clock.find_child("wall_clock", true, false) as MeshInstance3D
	if body == null:
		return
	var centre := body.transform * body.get_aabb().get_center()
	var hands := {}
	for part in ["hours", "minute", "second"]:
		var hand := clock.find_child("wall_clock_%s_hand" % part, true, false) as Node3D
		if hand == null:
			return
		var pivot := Node3D.new()
		pivot.position = Vector3(centre.x, centre.y, 0.0)
		hand.get_parent().add_child(pivot)
		var held := hand.transform
		hand.get_parent().remove_child(hand)
		pivot.add_child(hand)
		hand.transform = Transform3D(Basis(), -pivot.position) * held
		# Its tip in the model (the clock ships showing 10:10): the angle clockwise from 12 to undo.
		var tip := Vector3.ZERO
		for v in (hand as MeshInstance3D).mesh.get_faces():
			var q := hand.transform * v
			if Vector2(q.x, q.y).length() > Vector2(tip.x, tip.y).length():
				tip = q
		pivot.set_meta("rest", atan2(tip.x, tip.y))
		hands[part] = pivot
	_clocks.append(hands)


## The second hand as drawn, in turns: while the clock hurries (ClockPacer, up to 400 game seconds a
## real one) it would flash about the dial in 40° leaps, so it never turns faster than one turn a
## real second, always forward, like a clock being set by hand, and catches up within a second once
## the clock is back at its own pace (finishing inspector 15/10).
var _second_turn: float = -1.0
const SECOND_HAND_MAX_TURNS := 1.0


func _second_hand(t: float) -> float:
	var target := fmod(t, 60.0) / 60.0
	if _second_turn < 0.0:
		_second_turn = target
	_second_turn = fmod(_second_turn + minf(fposmod(target - _second_turn, 1.0), SECOND_HAND_MAX_TURNS * get_process_delta_time()), 1.0)
	return _second_turn


func _update_clocks(sim: Simulation) -> void:
	var t := fmod(clock_override if clock_override >= 0.0 else sim.clock.time_s, 43200.0)
	var second := _second_hand(t)
	for c in _clocks:
		for part: String in c:
			var turn: float = {"second": second, "minute": fmod(t, 3600.0) / 3600.0, "hours": t / 43200.0}[part]
			var pivot := c[part] as Node3D
			pivot.rotation.z = float(pivot.get_meta("rest")) - TAU * turn   # +z turns it anticlockwise, seen from the front


## Fills one steel shelf (plank tops at 0.12, 0.62, 1.13, 1.63 m) with archive boxes and binders,
## in the shelf node's own space.
func _stock_shelf(shelf: Node3D, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for level in [0.12, 0.62, 1.13, 1.63]:
		var z := -0.42
		while z < 0.36:
			if rng.randf() < 0.55:
				var box := Kit.place(shelf, "cardboard_box_01", Vector3(0.02, level, z + 0.17), 90.0 + rng.randf_range(-5.0, 5.0), 0.85, "shelf")
				box.position.y = level + 0.002
				z += 0.36
			else:
				for k in rng.randi_range(4, 9):
					var b := Kit.place(shelf, "binder_notebook", Vector3(0, level + 0.12, z), 90.0, 1.0, "shelf")
					b.rotation_degrees = Vector3(0, 90.0, 90.0 + rng.randf_range(-8.0, 8.0))
					b.position.y = level + 0.1
					z += 0.035
				z += 0.06


## Occlusion culling: the station's walls hide whole rooms (and their lights and screens).
## Uses the solid full-height wall pieces (not room boxes, which would cover the door gaps).
func _build_occluders() -> void:
	for body in find_children("*", "StaticBody3D", false, false):
		var shape := (body as Node).get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		var size := (shape.shape as BoxShape3D).size
		if maxf(size.x, size.z) < 1.5 or size.y < 2.0:
			continue   # only full-height walls
		var occ := OccluderInstance3D.new()
		var box := BoxOccluder3D.new()
		box.size = size - Vector3(0.02, 0.02, 0.02)
		occ.occluder = box
		add_child(occ)
		occ.global_transform = (body as Node3D).global_transform


## Opening card of a fresh chapter: number, title, day and time, fading into the station; then
## the chapter's one-line situation as a note.
func _chapter_card() -> void:
	var sim := Sim.sim
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	bg.add_child(box)
	var data := sim.mission_data()
	var lines := [[tr("chapter.number") % int(sim.mission_id.trim_prefix("m")), 28, Color(0.55, 0.56, 0.52)],
		[tr(str(data.get("title_key", ""))).to_upper(), 72, Color(0.85, 0.83, 0.76)],
		[tr("chapter.day") % [int(data.get("day", 3)), MissionClock.format(sim.clock.time_s)], 26, Color(0.55, 0.56, 0.52)]]
	for spec in lines:
		var l := Label.new()
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UiTheme.stencil())
		l.add_theme_font_size_override("font_size", spec[1])
		l.add_theme_color_override("font_color", spec[2])
		box.add_child(l)
	# After its first second, any key, click or button lifts it (audit 15/10: 4.2 s every time the
	# night is played again); it says so, quietly, at the foot.
	var skip := Label.new()
	skip.text = InputHints.format(tr("chapter.skip"))
	skip.add_theme_font_override("font", UiTheme.sans())
	skip.add_theme_font_size_override("font_size", 18)
	skip.add_theme_color_override("font_color", Color(0.45, 0.46, 0.43))
	skip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip.position.y -= 36.0
	skip.modulate.a = 0.0
	bg.add_child(skip)
	var t := create_tween()
	t.tween_interval(2.6)
	t.tween_property(bg, "modulate:a", 0.0, 1.6)
	t.tween_callback(layer.queue_free)
	var intro := "%s.intro" % sim.mission_id
	if tr(intro) != intro:
		t.tween_callback(func() -> void: note(tr(intro), 7.0))
	_card = {"layer": layer, "bg": bg, "tween": t, "intro": intro, "at": Time.get_ticks_msec()}
	skip.create_tween().tween_property(skip, "modulate:a", 1.0, 0.4).set_delay(CARD_SKIP_AFTER)


## The chapter card can be lifted this long after it comes up.
const CARD_SKIP_AFTER := 1.0
var _card: Dictionary = {}


## A key, a click or a button on the chapter card, once it has been up CARD_SKIP_AFTER: it fades in
## 0.3 s (no cut to the room) and the night's opening note comes at once.
func _input(event: InputEvent) -> void:
	if _card.is_empty() or not is_instance_valid(_card["layer"]):
		_card = {}
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()   # the key lifts the card and does nothing else
	if Time.get_ticks_msec() - int(_card["at"]) < CARD_SKIP_AFTER * 1000.0:
		return
	skip_chapter_card()


func skip_chapter_card() -> void:
	if _card.is_empty() or not is_instance_valid(_card["layer"]):
		return
	var card := _card
	_card = {}
	(card["tween"] as Tween).kill()
	var bg := card["bg"] as Control
	var t := create_tween()
	t.tween_property(bg, "modulate:a", 0.0, 0.3)
	t.tween_callback((card["layer"] as Node).queue_free)
	if tr(str(card["intro"])) != str(card["intro"]):
		t.tween_callback(func() -> void: note(tr(str(card["intro"])), 7.0))


## A jolt through the station (breaker trip, the Eco, the blast door): the pendant lamps swing on
## their chains and settle, their light and shadows swinging with them.
func jolt(strength: float) -> void:
	_sway = maxf(_sway, strength)
	_sway_t = 0.0


## The machines move while they run: the generator shivers on its mounts at its load, the docked
## robot's camera head scans slowly, and pendants swing after a jolt.
func _animate_machines(sim: Simulation, delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if _generator:
		var load := float(sim.power.demand()) / float(sim.power.capacity) if PowerConsole.breaker_shown() else 0.15
		var amp := (0.0012 + 0.0016 * load) * _hum_spin   # it shakes as fast as it hums: winding down, both fade
		_generator.position = Vector3(-8.3 + sin(t * 61.0) * amp, sin(t * 47.0) * amp * 0.6, 6.3 + sin(t * 53.0) * amp * 0.7)
	if _sway > 0.001:
		_sway_t += delta
		_sway = maxf(0.0, _sway - delta * 0.12)
		var angle := deg_to_rad(4.5 * _sway) * sin(_sway_t * 3.1)
		for light in _room_lights:
			var pivot := light.get_parent().get_parent() as Node3D
			if pivot and pivot.has_meta("pendant"):
				pivot.rotation = Vector3(angle, 0, angle * 0.6)
	if robot:
		robot.idle_scan = sim.robot.docked and not robot.is_moving()


## Short system note at the top of the screen.
func note(text: String, seconds: float = 3.0) -> void:
	_subtitles.show_note(text, seconds)


func _build_props() -> void:
	var b := StationBuilder
	# Generator in the energy room, with its hum.
	var gen := preload("res://assets/models/station/generator.glb").instantiate() as Node3D
	add_child(gen)
	gen.position = Vector3(-8.3, 0, 6.3)
	_generator = gen
	b.box(self, Vector3(2.1, 1.5, 1.15), Vector3(-8.3, 0.75, 6.3), b.paint(Color.BLACK), true).visible = false
	_hum = AudioDirector.loop_3d("hum", gen, "Ambience", -6.0)
	_hum.position.y = 0.8
	if Sim.sim:   # a night loaded with the generator off starts quiet, not winding down
		_hum_spin = 1.0 if Sim.sim.power.generator_on else 0.0
		var p := Sim.sim.power
		_hum_load = float(p.demand()) / float(p.capacity) if p.breaker_ok else -1.0   # no glide at the start
	# Blast door at the east end of the corridor (elevator side, locked).
	var door := preload("res://assets/models/articulated/blast_door.scn").instantiate() as Node3D   # its wheel turns
	add_child(door)
	door.position = Vector3(11.95, 0.1, 0)
	door.rotation_degrees.y = -90.0
	var door_blocker := StaticBody3D.new()
	var door_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(0.3, 2.2, 1.4)
	door_shape.shape = door_box
	door_blocker.add_child(door_shape)
	door_blocker.position = Vector3(11.95, 1.1, 0)
	door_blocker.name = "DoorBlocker"
	add_child(door_blocker)
	var door_note := Interactable.new("station.blast_door", Vector3(0.3, 2.0, 1.4))
	door_note.name = "BlastDoorNote"
	door_note.position = Vector3(11.8, 1.0, 0)
	add_child(door_note)
	door_note.used.connect(func(_p: Node) -> void: _subtitles.show_note(tr("station.blast_door.locked")))
	_build_robot()
	# Service hatch: a manhole in the workshop floor, next to the dock.
	var hatch := Kit.place(self, "water_manhole_cover", Vector3(9.9, -0.05, 6.75))
	_arrival = MaraArrival.new()
	_arrival.set_meta("qa", "wall")   # the vestibule behind the blast door is structure
	add_child(_arrival)
	_arrival.setup(door, hatch)
	_arrival.bolts_moved.connect(func() -> void: jolt(0.35))   # the blast door's bolts, as they give or go home
	_arrival.leaf_slammed.connect(func() -> void: jolt(0.25))   # and its leaf, slamming into the frame
	# Sector map in the energy room: the clue that sector N2 has no power.
	add_child(SectorMap.new())
	_dress_cc0()
	if Sim.sim.signals.is_defined("K5") or int(Sim.sim.mission_data().get("day", 3)) >= 4:
		_build_chapter2()


func _process(delta: float) -> void:
	if not _perf.is_empty():
		_perf["t"] = float(_perf["t"]) + delta
		if float(_perf["t"]) > 1.5:
			(_perf["frames"] as Array).append(delta)
			var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
			var cpu := RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
			for vp in find_children("*", "SubViewport", true, false):
				gpu += RenderingServer.viewport_get_measured_render_time_gpu((vp as SubViewport).get_viewport_rid())
				cpu += RenderingServer.viewport_get_measured_render_time_cpu((vp as SubViewport).get_viewport_rid())
			(_perf["gpu"] as Array).append(gpu)
			(_perf["cpu"] as Array).append(cpu)
			_perf["draw_calls"] = maxi(int(_perf["draw_calls"]), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if _perf.has("quit_at") and float(_perf["t"]) > float(_perf["quit_at"]):
			_perf.erase("quit_at")
			get_tree().quit()   # _exit_tree prints the summary
	if not Sim.sim:
		return
	var sim := Sim.sim
	_update_lights(sim, delta)
	_animate_machines(sim, delta)
	_update_clocks(sim)
	if not _k_revealed and sim.signals.is_defined("K5") and sim.signals.is_discovered("K5"):
		_reveal_k_door()
	_update_k_door(sim)
	# Ventilation hum follows its load; drips fall now and then on the corridor puddles.
	var vent_on := sim.power.is_powered("ventilation")
	_vent.volume_db = lerpf(_vent.volume_db, -10.0 if vent_on else -60.0, 2.0 * delta)
	_drip_timer -= delta
	if _drip_timer <= 0.0:
		_drip_timer = randf_range(1.5, 5.0)
		AudioDirector.play_at("drip", DRIP_SPOTS[randi() % DRIP_SPOTS.size()], self, -12.0, randf_range(0.85, 1.2))
	var load := float(sim.power.demand()) / float(sim.power.capacity)
	# The generator's hum: switched off it winds down over ~3 s (it hummed on at full), switched on it
	# spins up in ~1.5 s; a trip sheds the load with a quick sag of pitch, not a step.
	var running := sim.power.generator_on
	_hum_spin = move_toward(_hum_spin, 1.0 if running else 0.0, delta / (1.5 if running else 3.0))
	_hum_load = lerpf(_hum_load, load if PowerConsole.breaker_shown() else -1.0, 1.0 - exp(-6.0 * delta))
	var shed := clampf(-_hum_load, 0.0, 1.0)   # 0 on the bus … 1 tripped
	var on_bus := maxf(_hum_load, 0.0)
	_hum.pitch_scale = maxf(0.05, lerpf(0.9 + 0.2 * on_bus, 0.6, shed) * lerpf(0.35, 1.0, _hum_spin))
	_hum.volume_db = lerpf(-8.0 + 6.0 * on_bus, -30.0, shed) + linear_to_db(maxf(_hum_spin, 0.001))
	_autosave_timer += delta * sim.clock.scale
	if _autosave_timer >= 300.0 and not sim.ended:
		_autosave_timer = 0.0
		SaveSystem.save(SaveSystem.AUTO)
	_check_decisions(sim, delta)


## A decision's moment came (its point's conditions began to hold): the night is saved right there,
## for the ending card's "Repeat from the decision". The first look after a start or a load only
## learns what already holds.
func _check_decisions(sim: Simulation, delta: float) -> void:
	_decision_timer -= delta
	if _decisions == null or _decision_timer > 0.0:
		return
	_decision_timer = 0.5
	var due := _decisions.check(sim)
	if due != "":
		SaveSystem.save_decision(due)


## The station's lights, as the power panel shows them, with the Eco's stutter and the old tube.
## Also called on the frame the breaker handle lands (delta 0), so the rooms change on that frame.
func _update_lights(sim: Simulation, delta: float) -> void:
	# The rooms go dark (and come back) as the panel shows it: when the breaker handle or the lights'
	# toggle lands, not on the Simulation's instant (PowerConsole.fed). The contactor that drops them
	# is in the panel, and is heard there.
	var lit := PowerConsole.fed("lights")
	if lit != _lights_on:
		_lights_on = lit
		if _lights_known:   # (a night that loads dark starts dark, without a click)
			AudioDirector.play_at("relay", (consoles["power"] as Node3D).to_global(Vector3(-0.3, 1.45, 0.25)), self, -6.0, 0.9)
	_lights_known = true
	_flicker = maxf(0.0, _flicker - delta)
	# The lights stutter in the Eco and when the ENSAIO speaks: at most three changes a second (a
	# strobe at frame rate is a photosensitivity hazard), and with "reduce effects" not at all: the
	# rooms only dim and come back, slowly.
	var troubled := sim.eco_active or _flicker > 0.0
	var calm := bool(Settings.get_value("access/reduce_effects"))
	_stutter_left -= delta
	var reroll := _stutter_left <= 0.0
	if reroll:
		_stutter_left = STUTTER_EVERY
	_dim = move_toward(_dim, 0.45 if troubled and calm else 1.0, delta * 0.8)
	var switched := false
	for light in _room_lights:
		if reroll:
			light.set_meta("stutter", troubled and not calm and randf() < (0.35 if sim.eco_active else 0.5))
		var on := lit and not bool(light.get_meta("stutter", false)) and epilogue_light > 0.02 and not light.has_meta("off")
		# (The workshop tube used to drop out for one random frame now and then, even on a quiet
		# night: read as a glitch (finishing 15/10). It stutters with the rooms, as above, and only then.)
		if light.visible != on:
			switched = true
		light.visible = on
		if not light.has_meta("base_energy"):
			light.set_meta("base_energy", light.light_energy)
		light.light_energy = float(light.get_meta("base_energy")) * _dim * epilogue_light
		if light.has_meta("follower"):
			(light.get_meta("follower") as Light3D).visible = on
		if light.has_meta("glass"):   # the bulb's glass goes dark with its light (the Eco's stutter, a blackout)
			var glass := light.get_meta("glass") as MeshInstance3D
			if not glass.has_meta("lit_energy"):
				glass.set_meta("lit_energy", (glass.material_override as StandardMaterial3D).emission_energy_multiplier)
			var glass_mat := glass.material_override as StandardMaterial3D
			glass_mat.emission_energy_multiplier = float(glass.get_meta("lit_energy")) * (_dim * epilogue_light if on else 0.0)
			glass_mat.albedo_color = StationBuilder.WARM_BULB if on else Color(0.12, 0.115, 0.1)   # unlit: grey glass
		if light.has_meta("tube"):
			var tube_mat := (light.get_meta("tube") as MeshInstance3D).material_override as StandardMaterial3D
			tube_mat.emission_energy_multiplier = 5.0 if on else 0.2
	_follow_fog_history(switched, delta)


## The volumetric fog keeps most of the last frames' light (temporal reprojection, 0.9 by default):
## a lamp that went out left its halo hanging in the air for ~0.4 s (finishing 15/10). When a room
## light switches, the fog's memory drops for a moment so the halo goes and comes with the bulb
## (within 2-3 frames), then fills back to its smooth, low-noise blend.
const FOG_HISTORY := 0.9
const FOG_HISTORY_SWITCH := 0.2
func _follow_fog_history(switched: bool, delta: float) -> void:
	if switched:
		_env.volumetric_fog_temporal_reprojection_amount = FOG_HISTORY_SWITCH
	elif _env.volumetric_fog_temporal_reprojection_amount < FOG_HISTORY:
		_env.volumetric_fog_temporal_reprojection_amount = move_toward(
			_env.volumetric_fog_temporal_reprojection_amount, FOG_HISTORY, delta * 2.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_save"):
		if SaveSystem.save(SaveSystem.QUICK):
			_subtitles.show_note(tr("ui.saved"))
	elif event.is_action_pressed("quick_load"):
		if SaveSystem.has_save(SaveSystem.QUICK):
			get_tree().reload_current_scene.call_deferred()
			Engine.get_main_loop().set_meta("load_slot", SaveSystem.QUICK)


func _exit_tree() -> void:
	if _perf.is_empty() or (_perf["frames"] as Array).is_empty():
		return
	var frames: Array = _perf["frames"]
	frames.sort()
	var total := 0.0
	for f in frames:
		total += float(f)
	var avg := total / frames.size()
	var p99: float = frames[int(frames.size() * 0.99) - 1]
	var gpu: Array = _perf["gpu"]
	var cpu: Array = _perf["cpu"]
	gpu.sort()
	cpu.sort()
	print("perf: frames=%d avg_ms=%.2f fps=%.1f p99_ms=%.2f gpu_med_ms=%.2f gpu_p95_ms=%.2f cpu_med_ms=%.2f max_draw_calls=%d video_mem_mb=%.0f" % [frames.size(),
		avg * 1000.0, 1.0 / avg, p99 * 1000.0, float(gpu[gpu.size() / 2]), float(gpu[int(gpu.size() * 0.95)]),
		float(cpu[cpu.size() / 2]), int(_perf["draw_calls"]),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


## The clock hurrying by itself through dead time (ClockPacer) is said once per night in full, then
## in a word each time it starts again; the wall clocks' hands and the radio's ▶▶ show it meanwhile.
var _hurry_told: bool = false


func _on_sim_event(event_name: String) -> void:
	match event_name:
		"eco_start":
			jolt(1.0)
			_flicker = 3.0
			AudioDirector.play_sfx("thunk", 0.0, 0.5)
			AudioDirector.play_sfx("eco", -2.0, 1.0, "Ambience")
		"mara_arrived":
			var sim := Sim.sim
			_arrival.arrive(sim.mara.route_id, sim.mara.injured)
			if sim.mara.route_id == "tunnel":
				jolt(0.35)   # the hatch knocked loose (the blast door jolts as its bolts give: bolts_moved)
			if sim.mara.route_id != "tunnel":
				get_node("DoorBlocker").queue_free.call_deferred()
			note(tr("note.mara_here_tunnel" if sim.mara.route_id == "tunnel" else "note.mara_here_door"), 6.0)
		"skip_to_eco":
			note(tr("m01.mara.safe"), 6.0)
		"night_settled":
			note(tr("note.night_settled"), 6.0)
		"hurry_started":
			note(tr("note.hurry" if _hurry_told else "note.hurry_first"), 2.5 if _hurry_told else 6.0)
			_hurry_told = true
		"hurry_ended":   # back to the clock's own pace: the note saying they run goes too
			_subtitles.drop_note(tr("note.hurry_first"))
			_subtitles.drop_note(tr("note.hurry"))
		"se07_reclosed":
			note(tr("note.se07_reclosed"), 5.0)
			AudioDirector.play_sfx("relay", -4.0, 0.8)
		"travel_started":
			note(tr("note.travel"), 4.0)
		"group_travel_started":
			note(tr("note.group_travel"), 4.0)
		"hellem_leaves":
			note(tr("note.hellem_leaves"), 6.0)
		"k_riser_cut":
			note(tr("station.k_riser_cut"), 5.0)
			jolt(0.5)
			AudioDirector.play_sfx("thunk", 0.0, 0.7)
		"ensaio_dying":
			_flicker = 4.0
			jolt(0.8)
			AudioDirector.set_loop("drone", -40.0)
		"d1_sent":
			_flicker = 2.0
			jolt(1.0)
		"claim_won":
			_flicker = maxf(_flicker, 0.4)
		"dead_air":
			AudioDirector.set_loop("drone", -40.0)
			get_tree().create_timer(40.0 / Sim.sim.clock.scale).timeout.connect(func() -> void: AudioDirector.set_loop("drone", -20.0))


func _on_mission_ended(outcome: String) -> void:
	if player.console:
		player.exit_focus()
	SaveSystem.save(SaveSystem.AUTO)
	var results := Sim.sim.campaign_results()
	SaveSystem.record_campaign(Sim.sim.mission_id, results)
	SaveSystem.record_world(Sim.sim.mission_id, Sim.sim.world_snapshot())
	if not play_epilogue(outcome, results):
		_ending.show_outcome(outcome, results)


## The last night's endings are played here first (data/epilogues.json), then their card. False
## when this ending has none.
func play_epilogue(outcome: String, results: Dictionary) -> bool:
	var steps := Epilogue.steps_for(str(Sim.sim.mission_id), outcome)
	if steps.is_empty() or epilogue:
		return false
	epilogue = Epilogue.new(self, steps)
	add_child(epilogue)
	epilogue.finished.connect(func() -> void: _ending.show_outcome(outcome, results))
	return true


## The blast door opens for good: nothing holds the corridor's end any more.
func open_blast_door() -> void:
	for name in ["DoorBlocker", "BlastDoorNote"]:
		var node := get_node_or_null(name)
		if node:
			node.queue_free()
	_arrival.open_door()   # (the station jolts as the bolts give: bolts_moved)


func close_blast_door() -> void:
	_arrival.close_door()


func _apply_dev_args() -> void:
	if Engine.get_main_loop().has_meta("load_slot"):
		var slot := str(Engine.get_main_loop().get_meta("load_slot"))
		Engine.get_main_loop().remove_meta("load_slot")
		if SaveSystem.load_slot(slot) and slot == SaveSystem.DECISION:
			SaveSystem.save(SaveSystem.AUTO)   # "Continue" now resumes this replay, not the night that ended
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() < 2:
			continue
		match parts[0]:
			"view":
				var v := parts[1].split_floats(",")
				player.global_position = Vector3(v[0], v[1], v[2])
				player.rotation_degrees.y = v[3]
				player.head.rotation_degrees.x = v[4] if v.size() > 4 else 0.0
			"advance":
				Sim.sim.advance(float(parts[1]))
			"focus":
				if consoles.has(parts[1]):
					player.enter_focus.call_deferred(consoles[parts[1]])
			"zoom":
				var idx := int(parts[1])
				get_tree().create_timer(0.8).timeout.connect(func() -> void: (consoles["cameras"] as CameraBank)._toggle_zoom(idx))
			"perf":
				_perf = {"t": 0.0, "frames": [], "gpu": [], "cpu": [], "draw_calls": 0}
				if float(parts[1]) > 1.0:   # --perf=<seconds>: measure that long, print and quit
					_perf["quit_at"] = float(parts[1])
				RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
				for vp in find_children("*", "SubViewport", true, false):
					RenderingServer.viewport_set_measure_render_time((vp as SubViewport).get_viewport_rid(), true)
				Engine.max_fps = 0
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			"quality":
				apply_quality(parts[1])
			"arrive":   # dev: play Mara's arrival (door | tunnel | injured)
				var route := "tunnel" if parts[1] == "tunnel" else "walkway"
				_arrival.arrive.call_deferred(route, parts[1] == "injured")
			"tape":   # dev: start a tape on the archive deck (cam01_d1 | cam02_d3 | tx_d4)
				var deck := consoles["tapes"] as TapeDeckConsole
				if parts[1] == "cam02_d3":
					deck._show_set(deck._yard_set)
					deck._set_mode.call_deferred("yard")
			"orbit":   # dev: external camera at x,y,z looking at the player (checks the body and shadow)
				var v := parts[1].split_floats(",")
				var cam := Camera3D.new()
				cam.cull_mask = PlayerBody.others_mask()
				add_child(cam)
				cam.global_position = Vector3(v[0], v[1], v[2])
				cam.look_at.call_deferred(player.global_position + Vector3(0, 1.0, 0), Vector3.UP)
				cam.make_current.call_deferred()

			"cam":   # dev: fixed camera at x,y,z looking at tx,ty,tz (the mouse cannot turn it)
				var v := parts[1].split_floats(",")
				var fixed := Camera3D.new()
				fixed.cull_mask = PlayerBody.others_mask()
				add_child(fixed)
				fixed.global_position = Vector3(v[0], v[1], v[2])
				if v.size() > 6:
					fixed.fov = v[6]   # optional 7th value: field of view (a long lens for close-ups)
				fixed.look_at.call_deferred(Vector3(v[3], v[4], v[5]), Vector3.UP)
				fixed.make_current.call_deferred()
			"robot":   # dev: put the robot at x,z,yaw_deg[,light 0/1/2[,y]] in the tunnel world (check Sala K, the K gallery, targets)
				var v := parts[1].split_floats(",")
				var bot := robot
				var rc := consoles["robot"] as RobotConsole
				rc.lift_state = "down"
				lift.position.y = -TUNNEL_DEPTH
				bot.global_position = tunnel.to_global(Vector3(v[0], v[4] if v.size() > 4 else 0.0, v[1]))   # 5th value: height (the K gallery is at −3)
				bot.rotation_degrees.y = v[2]
				bot.set_light("lamp" if v.size() < 4 or (v[3] > 0.5 and v[3] < 1.5) else ("ir" if v[3] > 1.5 else "off"))   # 4th: 0 off, 1 lamp, 2 infrared
			"read":   # dev: open a document's reading overlay (shift_notes, works_log, plan)
				if consoles.has(parts[1]):
					(consoles[parts[1]] as DocumentProp)._on_used.call_deferred(player)
			"pause":   # dev: open the pause menu (checks its objective line)
				get_tree().create_timer(float(parts[1])).timeout.connect(_pause.open)
			"manual":   # dev: open the station manual on page N (0 = controls)
				_pause.open.call_deferred()
				get_tree().create_timer(0.5).timeout.connect(func() -> void:
					_pause.open_manual()
					_pause._book.show_page(clampi(int(parts[1]), 0, StationManual.PAGES.size() - 1)))
			"press":   # dev: hold input actions (e.g. move_forward,move_left to drive the robot)
				var actions := parts[1].split(",")
				get_tree().process_frame.connect(func() -> void:   # re-pressed: an unfocused window drops them
					for action in actions:
						Input.action_press(action))
			"tune":   # dev: keep turning the radio knob by this step (checks the hand on the knob)
				var step := float(parts[1])
				var timer := Timer.new()
				timer.wait_time = 0.4
				timer.autostart = true
				timer.timeout.connect(func() -> void: (consoles["radio"] as RadioConsole).tune_by(step))
				add_child(timer)
			"click":   # dev: keep clicking at viewport x,y in focus mode (checks the hand tapping screens)
				var v := parts[1].split_floats(",")
				var clicker := Timer.new()
				clicker.wait_time = 0.35
				clicker.autostart = true
				clicker.timeout.connect(func() -> void:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = true
					e.position = Vector2(v[0], v[1])
					get_viewport().warp_mouse(e.position)
					player._forward_pointer(e))
				add_child(clicker)
			"cam03door":   # dev: hold the Linha Norte elevator open (checks the sliding leaf)
				for f in (consoles["cameras"] as CameraBank)._feeds:
					if f["set"] is LinhaNorte:
						(f["set"] as LinhaNorte)._open_until = Time.get_ticks_msec() + int(float(parts[1]) * 1000.0)
			"hellem":   # dev: hold Hellem in a pose (sit:<clip> | stand:<clip> | fall), chapter 2
				if _mara:
					_mara.dev_pose.call_deferred(parts[1])
			"epilogue":   # dev: end the night here with this outcome and play its epilogue (nothing saved)
				Sim.sim.outcome = parts[1]
				Sim.sim.ended = true
				play_epilogue.call_deferred(parts[1], Sim.sim.campaign_results())
			"hellemat":   # dev: Hellem already standing at one of her spots (k49, cameras, panel...)
				if _mara:
					_mara.global_position = MaraActor.SPOTS[parts[1]]["pos"]
					_mara._at = parts[1]
					_mara._face(MaraActor.SPOTS[parts[1]]["face"], true)
			"trust":   # dev: Hellem's trust (some errands need it: chapter 5's descent wants 70)
				Sim.sim.world.add_trust(int(parts[1]) - Sim.sim.world.trust)
			"flag":   # dev: set world flags (a,b,...) as if the story got there (e.g. k49.open)
				for f in parts[1].split(","):
					Sim.sim.world.set_flag(f, true)
			"jolt":   # dev: swing the pendant lamps
				jolt(float(parts[1]))
			"scale":   # dev: 3D render scale (measure ~1080p cost inside a larger window)
				get_viewport().scaling_3d_scale = float(parts[1])
			"qa":
				print_overlaps.call_deferred()
			"probe":   # dev: switch one cost off to measure it (taa, triplanar, decals, lampshadows, fog)
				for what in parts[1].split("+"):
					match what:
						"taa":
							get_viewport().use_taa = false
						"triplanar":
							for key in StationBuilder.SURFACES:
								StationBuilder.surface(key).uv1_triplanar = false
						"decals":
							for d in find_children("*", "Decal", true, false):
								(d as Decal).visible = false
						"lampshadows":
							for l in find_children("*", "OmniLight3D", true, false):
								(l as OmniLight3D).shadow_enabled = false
						"fog":
							_env.volumetric_fog_enabled = false
						"ssao":
							_env.ssao_enabled = false
						"grain":
							_post.set_shader_parameter("grain", 0.0)
						"taa_on":
							get_viewport().use_taa = true
						"sharpen":
							_post.set_shader_parameter("sharpen", 1.0)
						"nobody":
							player.body.visible = false
						"atlas8k":
							get_viewport().positional_shadow_atlas_size = 8192
						"quads":
							var vp := get_viewport()
							vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
							vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
							vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
							vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
						"softshadow":
							RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
							for l in find_children("*", "Light3D", true, false):
								if l.has_meta("base_size"):
									(l as Light3D).light_size = maxf(float(l.get_meta("base_size")), 0.06)
						"sharpen_half":
							_post.set_shader_parameter("sharpen", 0.5)
						"fsr2":
							var vp := get_viewport()
							vp.msaa_3d = Viewport.MSAA_DISABLED
							vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
							vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
							vp.scaling_3d_scale = 1.0
							vp.fsr_sharpness = 0.15
						"msaa4":
							get_viewport().msaa_3d = Viewport.MSAA_4X
						"nofxaa":
							get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
						"ssil":
							_env.ssil_enabled = false
						"sdfgi":
							_env.sdfgi_enabled = false
						"glow":
							_env.glow_enabled = false
						"ssr":
							_env.ssr_enabled = false
			"lights":
				Sim.intent({"type": "power.switch", "load": "lights", "on": parts[1] != "off"})
			"clean":   # dev: no subtitles, notes or interaction prompt on screen (store screenshots, trailer)
				_subtitles.visible = parts[1] == "off"
				player._prompt.modulate.a = 1.0 if parts[1] == "off" else 0.0
			"torch":   # dev: the player's flashlight on (on | off)
				player.light_on = parts[1] != "off"
			"analyze":   # dev: press ANALYZE on the board's note for this fact 1 s in (once --intents found its cards)
				var fact := parts[1]
				get_tree().create_timer(1.0).timeout.connect(func() -> void: (consoles["board"] as SignalBoard)._analyze(fact))
			"freq":   # dev: the receiver tuned to this frequency (MHz)
				(consoles["radio"] as RadioConsole).frequency = float(parts[1])
			"intents":
				for raw in parts[1].split(";"):
					var parsed: Variant = JSON.parse_string(raw)
					if parsed is Dictionary:
						Sim.intent(parsed)
