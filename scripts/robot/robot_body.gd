class_name RobotBody
extends CharacterBody3D
## The maintenance robot: a tracked chassis, a head with camera and headlight and a three-jawed arm
## on a swivel (Meshy parts). Tank controls; commands arrive late when the signal is weak; it
## stalls in deep water and when the battery or signal dies.
## The little round lamp beside the lens is the light (Allan): off, the white headlight, or the
## infrared illuminator (it glows a dull red and the feed goes to night vision).

## Each sound the robot makes, in the frame it happens (the jaws' click as they touch, the fist's knock
## on a spoke, the hull hitting a wall), for whoever listens on its behalf (the robot console's
## speaker, once it connects here). With nobody connected the robot plays it where it is.
signal noise(name: String, volume_db: float, pitch: float)

const SPEED := 1.4
const TURN := 1.6
## The tracks take up and shed speed with the robot's weight: it never starts or stops dead.
const ACCEL := 1.2               # m/s², pulling away
const BRAKE := 2.0               # m/s², stopping (the tracks bite harder than the motors pull)
const YAW_ACCEL := 3.0           # rad/s², turning
## The pan-tilt head turns like a motor does, never jumping from still to full speed.
const HEAD_SPEED := Vector2(1.5, 1.1)    # rad/s: pan, tilt
const HEAD_ACCEL := Vector2(3.5, 3.0)    # rad/s²
const HEAD_GAIN := 4.0                   # 1/s: how hard it closes on where it should look

var camera: Camera3D
var headlight: SpotLight3D
var infrared: SpotLight3D
## "off", "lamp" (white headlight) or "ir" (infrared: the robot console shows night vision).
var light_mode: String = "off"
## A target in front (valve, junction box, window): the pan-tilt head tips up or down to frame it.
var aim: Vector3 = Vector3.INF
var _iris: float = 1.0          # the lamps' auto-iris: 1 far from anything, down to ~0.05 at a wall
var _ahead: float = 3.0         # metres to whatever the lens faces (settling as the iris does)
var _lamp_cap: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var head: Node3D
var _queue: Array = []        # [{t, drive, turn}]
var _drive: float = 0.0
var _turn: float = 0.0
var _speed: float = 0.0          # m/s along its heading (negative: backing up)
var _yaw_rate: float = 0.0       # rad/s (positive: turning left)
var _trail: PackedVector3Array = []
var returning: bool = false
const TRACK_R := 0.07   # the tracks' rounded rails (collision)
## Going home: how long it has made no headway towards the next point of its trail (stuck on
## something), and how many points it has skipped to get free.
var _stuck: float = 0.0
var _unstick: float = 0.0
var tunnel: Node3D             # the TunnelSet the robot drives in (for the flooded stretch)
## Riding the lift: the lift sets the height and the robot does not drive.
var carried: bool = false
## Docked and idle: the camera head scans slowly round the workshop.
var idle_scan: bool = false
var _scan_t: float = 0.0
## How hard the arm's motors work, 0..1 (its fastest joint against that joint's top speed): the
## robot console's speaker whines with it.
var motor_level: float = 0.0


## Articulated from Meshy Auto Split (dev/articulate): the chassis's road wheels, return rollers and
## sprockets turn as it drives; the arm bends at shoulder, elbow and wrist and its three jaws close.
const CHASSIS := preload("res://assets/models/articulated/robot_chassis.scn")
const HEAD := preload("res://assets/models/robot/head.glb")
const ARM := preload("res://assets/models/articulated/robot_arm.scn")
const REPEATER := preload("res://assets/models/robot/repeater.glb")
const MASTER_TAPE := preload("res://assets/models/props/master_tape.glb")
## Chassis model metres (before its 0.22 import scale): the radius of each kind of wheel.
const WHEEL_R := {"wheel": 0.2, "roller": 0.1, "sprocket": 0.15}
const CHASSIS_SCALE := 0.22
const ARM_JOINTS := ["lower_arm", "upper_arm", "wrist", "jaw_a", "jaw_b", "jaw_c"]
## The arm is solved like a crane: the turret turns its plane towards the target, the shoulder and
## elbow put the wrist where the jaws can reach it, the wrist sets the jaws' angle. Its links, rest
## angles and the grip between the jaws are measured on the model when the robot is built.
const ARM_SCALE := 0.40          # reach ~0.95 m, to get at valves and panels from where the camera sees the work
const DECK_Y := 0.369            # the deck's flat top (measured)
## The swivel, on the deck's right edge (clear of the lens): a ring on the deck and a post that rises
## between the shoulder's two side plates to their pin. The pin stands PIVOT_H over the deck so the
## plates clear the ring however far the shoulder leans (they sank 4.8 cm into the deck: a black hole
## in the picture).
const TURRET_AT := Vector3(0.17, DECK_Y, 0.17)
const PIVOT_H := 0.075
const RING_H := 0.012
const REACH := 0.88              # metres: the robot works with the thing within 84% of this of the swivel
const ARM_LAYER := 1 << 12       # render layer 13: lit by everything but the robot's own lamps
## Where things are put down: this far out from the swivel (the jaws pointing down cannot come nearer:
## ELBOW_RANGE), ahead of it on the right, where the turret has turned half a turn from the rack's
## repeater, so a case taken off the rack stands square to the robot there too (_floor_spot).
const FLOOR_REACH := 0.51
## The jaws: open (the tips ~14 cm apart, to go round a handle), shut (the fingertips together, a fist),
## or closed onto whatever is there (each jaw stops where it touches it: _grasp). Pass JAWS_OPEN,
## JAWS_SHUT or three angles wherever the arm moves.
const JAWS_OPEN := -1.0
const JAWS_SHUT := -2.0
const OPEN_R := 0.066
## Shut: closed together until the fingertips are 1.5–2.5 mm apart (measured on the model; closing on
## a radius the tips stopped 3–4 cm apart).
const SHUT_DEG := [31.0, 26.5, 26.5]
const TOUCH_GAP := 0.0015         # metres: a jaw closing on something stops this short of it
## Each joint's top speed and acceleration (turret, shoulder, elbow, wrist, the three jaws): the arm
## winds up into a move, cruises and slows onto the mark, like the heavy thing it is.
const JOINT_SPEED := [90.0, 70.0, 70.0, 120.0, 160.0, 160.0, 160.0]   # degrees/s
const JOINT_ACCEL := [240.0, 200.0, 240.0, 360.0, 400.0, 400.0, 400.0]   # degrees/s²
## How far the elbow and wrist bend (degrees from the model's rest), measured on the model so no part
## of the arm goes into another (2 mm voxels; with the two dents of _build_arm): straightened further
## the upper arm's block runs into the lower arm (5–36 mm), folded further into it from the other side,
## and past these the jaws reach the upper arm's block. The wrist turns on a ball (WRIST_BALL) in
## place of the model's neck, which swept 4–28 mm into the block at any bend.
const ELBOW_RANGE := Vector2(-117.0, 0.0)
const WRIST_RANGE := Vector2(-62.0, 88.0)
const TURRET_RANGE := Vector2(-250.0, 330.0)   # (its cable: a turn and a half; a load goes round the back: _round_the_back)
const WRIST_BALL := 0.05          # metres: the wrist's ball joint (its centre on the wrist's pin)
## Tipping the jaws from the angle asked, in this order, when that angle would put the arm into the
## hull, the head, the lens's space or a wall (low on a wheel's rim the wrist went into the hull).
const TOOL_TRIES := [0.0, 10.0, 20.0, -10.0, 30.0, -20.0, 45.0, -30.0, -45.0, 60.0, -60.0]
const FOLLOW_GAIN := 1.5         # following something that moves (a rim, a cover): quicker
const FOLLOW_K := 10.0           # 1/s: how hard a following joint closes on where the target is
const LENS_CLEAR := 0.15         # metres: no part of the arm comes nearer the lens
## Stowed (turret, shoulder, elbow, wrist; degrees): stood up over the swivel, the upper arm level
## over the deck behind the camera head and the jaws turned up, 1.0 m tall. It no longer folds down
## onto the deck: folded that far the upper arm's block went into the lower arm and the jaws into the
## block (ELBOW_RANGE, WRIST_RANGE). Searched over the joints' ranges: the stow that keeps every part
## out of the camera head's reach and out of the picture (any pan and tilt the head has while it is
## stowed), off the deck, and sticks out least past the hull's footprint (3 cm, at the turret's side).
const STOW := [40.0, 34.0, -41.0, -62.0]
## Measured on head.glb (bright texels on the front; head space, the model turned to face −Z):
## the round lamp beside the lens, its radius and how far its glass stands out; the lens centre.
const LAMP_AT := Vector3(-0.0303, 0.162, -0.0788)
const LAMP_R := 0.0116
const LAMP_DOME := 0.0042
const LENS_AT := Vector3(0.0151, 0.1441, -0.0806)
const HEADLIGHT_ENERGY := 4.5
const INFRARED_ENERGY := 0.9
const IRIS_FULL_AT := 3.0         # metres: at this distance or more the lamps run at full power
## The arm's own fill: it gives the arm about what the lamp (or the infrared wash) gives the wall in
## front, times this (both through the same iris), so the arm reads as part of the picture: neither a
## white blot beside the lens nor a black cut-out against a lit wall.
const FILL_MATCH := {"lamp": 0.75, "ir": 4.0}

var arm: Node3D
var _arm_joints: Array[Node3D] = []
## The joints (degrees): turret yaw, shoulder, elbow, wrist, jaws a, b, c. Where each is going, where
## it is and how fast it turns.
var _arm_target: Array = []
var _q := PackedFloat64Array()
var _qd := PackedFloat64Array()
var _vlim := PackedFloat64Array()    # this move's limits (joints that set off together arrive together)
var _alim := PackedFloat64Array()
var _t_prev := PackedFloat64Array()  # last frame's targets (how fast a followed target moves)
var _follow: bool = false
var _turret: Node3D
var _holding: String = ""
var _gripped: bool = false        # the jaws are closed on something
var _steps: Array = []           # the arm's work still to do (see _run_steps)
var _step := {}
var _step_t: float = 0.0
var _wheels: Array = []          # [pivot, radius m, side (+1 right / −1 left)]
var _last_xf: Transform3D
var _held: Node3D                # what the gripper holds (a repeater, the master tape), between the jaws
var _approach := {}              # driving up to a fixture: {at, then, t, still, reach}
var _arm_fill: OmniLight3D       # a weak light of the arm's own (the robot's lamps do not light it)
var _motor: AudioStreamPlayer3D
var _head_box: AABB              # the camera head (head space)
## Measured on the arm (model units, the arm root's own space, at rest): the pins, the links and
## their rest angles in the arm's plane, each jaw's pivot, tip and closing axis, the grip.
var _shoulder := Vector2.ZERO
var _elbow_m := Vector3.ZERO
var _wrist_m := Vector3.ZERO
var _links: Array = [0.0, 0.0, 0.0]      # shoulder→elbow, elbow→wrist, wrist→grip
var _rest_deg: Array = [0.0, 0.0, 0.0]   # their directions at rest
var _jaw_pivot: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _jaw_tip: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _jaw_axis: Array = [Vector3.UP, Vector3.UP, Vector3.UP]
var _jaw_pts: Array = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]   # fingertips
var _grip_dir := Vector3.LEFT    # wrist → between the tips
var _grip_m := Vector3.ZERO      # the grip: between the tips closed on a rim
var _jaw_cache := {}
var _sh_range := Vector2(-30.0, 90.0)   # how far the shoulder leans either way
var _pts: Array = []             # sample points of the lower arm, upper arm and wrist+jaws, from their pins
var solve_error: float = 0.0     # dev: how far the last solved pose leaves the grip from its (guarded) target
var guard_shift: float = 0.0     # dev: how far the guard moved the last target
var solve_tool: float = 0.0      # the tool angle the last solve settled on
var solve_branch: float = 1.0    # and the elbow (1 up, −1 down)
var solve_clean: bool = true     # and it keeps out of the hull, the head, the lens's space, walls
var _last_pose: Array = [0.0, 0.0, 0.0, 0.0]
var _falling_short: bool = false
var _head_poses: Array = []      # the camera head over its pan and tilt (robot space -> head space)
var _held_box := AABB()          # what is held (its own frame, metres)
var _model_xf_rest_wrist := Transform3D()   # the wrist's pivot at rest (model space)
var _closer: bool = false        # driven up nearer once already for this piece of work
## What the jaws touch: each jaw as a few convex pieces along its length (metres, in its pivot's own
## frame; and grown 4 mm, to see something coming), and the things near the work, each mesh in a
## physics space of its own (they have no colliders, and a moving part is queried where it is now).
var _jaw_rest: Array = [Transform3D(), Transform3D(), Transform3D()]   # each jaw's pivot at rest (model)
var _jaw_shapes: Array = [[], [], []]
var _jaw_fat: Array = [[], [], []]
var _jaw_lever: Array = [0.1, 0.1, 0.1]   # metres from each jaw's hinge to its fingertip
var _touch := {}                 # MeshInstance3D id -> [mesh instance, space, body, shape]
var _touch_query := PhysicsShapeQueryParameters3D.new()
var _touching: Array = [false, false, false]   # which jaws the grip under way closes onto something
var _clicked: bool = false       # the grip under way has made its sound
var _grip_jaws: Array = [0.0, 0.0, 0.0]   # the jaws as the last grip closed them
var _grip_open: Array = [0.0, 0.0, 0.0]   # and as they were opened to go round it
var _strain: float = 0.0         # 0..1: the arm pushing against something that has not given yet
var _head_v := Vector2.ZERO      # the head's pan and tilt speeds (rad/s)
var _was_on_wall: bool = false
var _arm_shape: CollisionShape3D  # the stowed arm's own collider
## Fitted for Line K (a mission whose K network gives it repeaters to lay): a steel rack bolted over
## the deck's rear edge and out behind the hull on two struts, where the next repeater rides square to
## the robot while the Simulation says it carries any. Not on the deck: there the 26 cm case met the
## camera head tipping up, the swivel's cable loop and the deck's post (measured), and overhung its
## edges. RACK_PLATE: the tray (robot space; its front 2 cm rest on the deck), CARGO_AT the case's
## handle over it (at the tray's top).
const RACK_PLATE := AABB(Vector3(-0.282, DECK_Y + 0.003, 0.172), Vector3(0.282, 0.008, 0.276))
const RACK_SKIRT := 0.016         # its edges turned down (sheet steel)
const RACK_STRUTS := [-0.16, -0.035]   # x of the two struts down to the hull's rear face
const CARGO_AT := Vector3(-0.14, DECK_Y + 0.011, 0.3487)
const CARGO_CASE := AABB(Vector3(-0.13, 0.0, -0.094), Vector3(0.26, 0.19, 0.188))   # its case (below the handle)
## Carried between the rack and the floor it swings round behind the swivel (the other way it passed
## over the camera head): the jaws over this point (robot space, deck height) on the way.
const BEHIND := Vector3(0.17, DECK_Y, 0.58)
var _cargo: Node3D
var _cargo_busy: bool = false     # the arm is taking it off or setting one there: the rack shows what it does
var _cargo_shown: bool = false    # the rack has shown what it carries since the mission began
var _rack: Node3D
var _rack_shape: CollisionShape3D
var _floor_spot := Vector3(0.68, 0.0, 0.17)


## Assembled from three Meshy parts (the robot is not a humanoid, so no rig): the tracked chassis
## (long axis on the model's X, turned to face −Z), the camera head on its pan-tilt neck and the
## manipulator arm on its swivel. Head and arm are animated by code.
func _ready() -> void:
	# Before its tunnel each frame: what the arm moves (a handwheel, a shutter, a repeater set down)
	# shows in the same frame as the arm that moves it, and the feed's camera reads this frame's head.
	process_priority = -1
	# The hull's box stops 12 cm above the ground; under it each track is a rounded rail (a capsule
	# along the track) whose bottom is the robot's origin. A square box's lower edges caught on every
	# lip and on the kink at the foot of a ramp (Allan: it stalled at the lift and would not climb);
	# the round ends ride up over them like a track's front idler does.
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.30, 0.62)
	shape.shape = box
	shape.position.y = 0.12 + 0.15   # the hull stays level on the K ramp (16°): its ends clear it by 3 cm
	add_child(shape)
	for side: float in [-1.0, 1.0]:
		var track := CollisionShape3D.new()
		var rail := CapsuleShape3D.new()
		rail.radius = TRACK_R
		rail.height = 0.62
		track.shape = rail
		track.rotation_degrees.x = 90.0   # its long axis along the robot (Z)
		track.position = Vector3(side * 0.18, TRACK_R, 0.0)
		add_child(track)
	floor_snap_length = 0.12
	floor_max_angle = deg_to_rad(40.0)
	floor_constant_speed = true
	floor_block_on_wall = false
	var chassis := CHASSIS.instantiate() as Node3D
	chassis.rotation_degrees.y = 90.0
	add_child(chassis)
	for pivot in chassis.find_children("pivot_*", "Node3D", true, false):
		var kind := str(pivot.name).trim_prefix("pivot_").get_slice("_", 0)
		# Each turns about its own middle; a road wheel only its round part (_split_wheel).
		var centre := Vector3.ZERO
		if kind == "wheel":
			centre = _split_wheel(pivot as Node3D, float(WHEEL_R["wheel"]) * 1.02)
		# The chassis model's +Z side is the robot's right (the model is turned 90° to face −Z).
		_wheels.append([pivot, float(WHEEL_R.get(kind, 0.15)) * CHASSIS_SCALE, signf((pivot as Node3D).position.z + 0.0001), centre])
	head = Node3D.new()
	head.position = Vector3(0, 0.41, -0.04)
	add_child(head)
	var head_model := HEAD.instantiate() as Node3D
	head_model.rotation_degrees.y = 180.0
	head.add_child(head_model)
	var first := true
	for mi in head_model.find_children("*", "MeshInstance3D", true, false):
		var b := _relative_xf(mi as Node3D, head) * (mi as MeshInstance3D).get_aabb()
		_head_box = b if first else _head_box.merge(b)
		first = false
	_build_arm()
	_cargo = Node3D.new()
	_cargo.name = "Cargo"
	add_child(_cargo)
	_cargo.add_child(REPEATER.instantiate())
	var grip_rack := CARGO_AT + _grip_at("repeater")
	var rack_yaw := float(_in_arm_plane(grip_rack)[0])
	var away := atan2(TURRET_AT.x - grip_rack.x, TURRET_AT.z - grip_rack.z)
	for i in 6:   # the floor spot's bearing, until the turret's turn there from the rack is half a turn
		_floor_spot = Vector3(TURRET_AT.x + FLOOR_REACH * sin(away), 0.0, TURRET_AT.z + FLOOR_REACH * cos(away))
		var grip_floor := Vector3(_floor_spot.x, _grip_at("repeater").y, _floor_spot.z)
		away -= deg_to_rad(wrapf(float(_in_arm_plane(grip_floor)[0]) - rack_yaw - 180.0, -180.0, 180.0))
	_cargo.basis = Basis(Vector3.UP, PI)   # square on the rack, and so on the floor
	_cargo.position = CARGO_AT - _cargo.basis * Vector3(_grip_at("repeater").x, 0.0, _grip_at("repeater").z)   # its handle over CARGO_AT
	_cargo.visible = false
	_build_rack(chassis)
	# Stowed, the arm stands a metre tall over the deck: it collides too (driving up to a raised
	# shutter, the hull went under it and the arm into it). Working it is out of the box and the
	# guard keeps it out of things (_guard).
	var stowed := AABB()
	var first_pt := true
	for p in _arm_points(STOW):
		stowed = AABB(p, Vector3.ZERO) if first_pt else stowed.expand(p)
		first_pt = false
	_arm_shape = CollisionShape3D.new()
	_arm_shape.name = "ArmStowed"
	var arm_box := BoxShape3D.new()
	arm_box.size = stowed.size + Vector3(0.04, 0.02, 0.04)
	_arm_shape.shape = arm_box
	_arm_shape.position = stowed.get_center()
	add_child(_arm_shape)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.05
	camera.position = LENS_AT + Vector3(0, 0, -0.025)   # in the lens, just ahead of its hood
	camera.current = false   # the robot console's feed renders through its own camera at this mount
	head.add_child(camera)
	# The lamp's glass: a shallow cap over the printed lamp, lit when the lamp is on.
	_lamp_cap = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = LAMP_R
	dome.height = LAMP_R * 2.0
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	_lamp_cap.mesh = dome
	_lamp_cap.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90.0)).scaled(Vector3(1.0, 1.0, LAMP_DOME / LAMP_R)), LAMP_AT)
	_lamp_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.85, 0.86, 0.84)
	_lamp_mat.roughness = 0.25
	_lamp_mat.emission_enabled = true
	_lamp_cap.material_override = _lamp_mat
	head.add_child(_lamp_cap)
	var beam_at := LAMP_AT + Vector3(0, 0, -LAMP_DOME - 0.004)
	headlight = SpotLight3D.new()
	headlight.light_color = Color(0.95, 0.97, 1.0)
	headlight.light_energy = HEADLIGHT_ENERGY
	headlight.spot_range = 12.0
	headlight.spot_angle = 32.0
	headlight.shadow_enabled = true
	headlight.position = beam_at
	headlight.light_cull_mask = 0xFFFFF & ~ARM_LAYER
	head.add_child(headlight)
	# Infrared: a wide, weak wash (a dull red to the eye; the robot console amplifies it).
	infrared = SpotLight3D.new()
	infrared.light_color = Color(1.0, 0.42, 0.36)
	infrared.light_energy = INFRARED_ENERGY
	infrared.spot_range = 8.0
	infrared.spot_angle = 52.0
	infrared.spot_attenuation = 0.6
	infrared.shadow_enabled = true
	infrared.position = beam_at
	infrared.light_cull_mask = 0xFFFFF & ~ARM_LAYER
	head.add_child(infrared)
	# Only the arm: its joints and jaws read without blowing out. Up over the head and back from the
	# lens (beside it, the elbow burned out white in the picture); it dims with the lamps' iris and
	# as the arm comes near it.
	_arm_fill = OmniLight3D.new()
	_arm_fill.light_cull_mask = ARM_LAYER
	_arm_fill.omni_range = 1.4
	_arm_fill.omni_attenuation = 2.0
	_arm_fill.light_energy = 0.0
	_arm_fill.position = beam_at + Vector3(0.0, 0.14, 0.12)
	head.add_child(_arm_fill)
	for tilt in [-25.0, -10.0, 0.0, 12.0]:   # where the head can be while it carries nothing past it
		for pan in [-0.7, -0.35, 0.0, 0.35, 0.7]:   # (robot space -> head space; tipped further back it
			# only looks up at what is in front, and _turn_head stops it short of the arm)
			_head_poses.append(Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt), pan, 0.0)), head.position).affine_inverse())
	set_light("off")


func _build_arm() -> void:
	var steel := StationBuilder.paint(Color(0.16, 0.16, 0.15), 0.45, 0.8)
	var ring := StationBuilder.cylinder(self, 0.052, RING_H, TURRET_AT + Vector3(0, RING_H * 0.5, 0), Vector3.ZERO, steel)
	ring.name = "ArmCollar"
	_turret = Node3D.new()   # turns the arm about the swivel
	_turret.name = "ArmTurret"
	_turret.position = TURRET_AT
	add_child(_turret)
	arm = ARM.instantiate() as Node3D
	arm.scale = Vector3.ONE * ARM_SCALE
	arm.rotation_degrees.y = -90.0
	_turret.add_child(arm)
	var base := arm.get_node_or_null("Body")   # the model's round base: not used on this robot
	if base:
		base.visible = false
	for j in ARM_JOINTS:
		_arm_joints.append(Console.joint(arm, j))
	# Where the elbow folds the model's parts run into each other a little (2 mm voxels, over its whole
	# range): the cable down the lower arm's back presses 8 mm into the upper arm's side, and one
	# point of the lower arm's inner corner as much into the block. Each is eased out of the way.
	_dent(_arm_joints[0].get_node_or_null("pivot_back_cable/back_cable"), Vector3(0.59, 0.968, -0.215), 0.06, Vector3(0.0, 0.0, 0.028))
	_dent(_arm_joints[0].get_node_or_null("pivot_back_cable/back_cable"), Vector3(0.608, 0.968, -0.224), 0.05, Vector3(0.006, -0.02, -0.006))
	_dent(_arm_joints[0].get_node_or_null("lower_arm"), Vector3(0.4937, 1.2064, -0.0415), 0.03, Vector3(-0.022, -0.007, -0.016))
	_measure_arm()
	arm.position = Vector3(0, PIVOT_H - _shoulder.y * ARM_SCALE, -_shoulder.x * ARM_SCALE)   # the shoulder's pin on the post
	# The post rises from the ring between the shoulder's side plates (a 6 cm gap) to the pin.
	var post_h := PIVOT_H + 0.014 - RING_H
	StationBuilder.box(_turret, Vector3(0.05, post_h, 0.06), Vector3(0, RING_H + post_h * 0.5, 0), steel).name = "ArmPost"
	StationBuilder.cylinder(_turret, 0.013, 0.2, Vector3(0, PIVOT_H, 0), Vector3(0, 0, 90), steel).name = "ArmPin"
	# The robot's own lamps do not light its arm: a hand's breadth from the lamp it burned out to a
	# white blot across the picture. A weak fill of its own (_arm_fill) shows its shape instead.
	for mi in arm.find_children("*", "MeshInstance3D", true, false) + _turret.find_children("Arm*", "MeshInstance3D", false, false):
		(mi as MeshInstance3D).layers = ARM_LAYER
	_q.resize(7)   # (packed arrays are values: each resized on its own)
	_qd.resize(7)
	_vlim.resize(7)
	_alim.resize(7)
	_t_prev.resize(7)
	_build_jaw_shapes()
	var start := STOW.duplicate()
	start.append_array(_jaws(JAWS_SHUT))
	_arm_target = start
	for i in 7:
		_q[i] = float(start[i])
		_t_prev[i] = _q[i]
		_vlim[i] = JOINT_SPEED[i]
		_alim[i] = JOINT_ACCEL[i]
	_held = Node3D.new()   # between the jaws, hanging from the wrist (placed with the arm at rest)
	_held.name = "Held"
	_arm_joints[2].add_child(_held)
	_held.position = _model_xf(_arm_joints[2]).affine_inverse() * _grip_m
	_held.visible = false
	_apply_pose()


## The arm's geometry, measured on the articulated model at rest: the pins and links in the arm's
## plane, the three jaws (each one's tip, and the axis that swings it straight in at the grip's line:
## the model's own hinge axes closed them past each other, the tips 9–11 cm apart and 8 cm off the
## grip), the grip between the closed tips, and how far the shoulder leans before its side plates
## would reach the ring on the deck.
func _measure_arm() -> void:
	var sh := _model_xf(_arm_joints[0]).origin
	_elbow_m = _model_xf(_arm_joints[1]).origin
	var wrist_xf := _model_xf(_arm_joints[2])
	_model_xf_rest_wrist = wrist_xf
	_wrist_m = wrist_xf.origin
	_shoulder = Vector2(sh.x, sh.y)
	var el := _elbow_m
	var wr := _wrist_m
	_links = [Vector2(el.x - sh.x, el.y - sh.y).length(), Vector2(wr.x - el.x, wr.y - el.y).length(), 0.0]
	_rest_deg = [rad_to_deg(atan2(el.y - sh.y, el.x - sh.x)), rad_to_deg(atan2(wr.y - el.y, wr.x - el.x)), 0.0]
	for i in 3:   # each tip: the jaw's point farthest from the wrist's pin, and the fingertip round it
		var pivot := _arm_joints[3 + i]
		_jaw_rest[i] = _model_xf(pivot)
		_jaw_pivot[i] = _model_xf(pivot).origin
		var jaw := _segment_points(pivot, [])
		var far := -1.0
		for p in jaw:
			if p.distance_to(wr) > far:
				far = p.distance_to(wr)
				_jaw_tip[i] = p
		var fingertip := PackedVector3Array()
		for p in jaw:
			if p.distance_to(wr) > far - 0.1:   # its last 4 cm
				fingertip.append(p)
		_jaw_pts[i] = _thin(fingertip, Vector3.ZERO, 0.02)
	var tips: Vector3 = (_jaw_tip[0] + _jaw_tip[1] + _jaw_tip[2]) / 3.0
	_grip_dir = (tips - wr).normalized()
	var to_wrist := wrist_xf.basis.inverse()   # a jaw turns in its parent's (the wrist's) space
	for i in 3:
		var tip: Vector3 = _jaw_tip[i]
		var pivot_at: Vector3 = _jaw_pivot[i]
		var foot := wr + _grip_dir * (tip - wr).dot(_grip_dir)
		_jaw_axis[i] = (tip - pivot_at).cross(foot - pivot_at).normalized()   # positive closes
		_arm_joints[3 + i].set_meta("axis", to_wrist * (_jaw_axis[i] as Vector3))
	for n in 3:   # the grip: between the tips closed on a 2.8 cm bar (its line moves a little as they close)
		_jaw_cache.clear()
		var closed := _jaws(0.014)
		var c := Vector3.ZERO
		for i in 3:
			c += _contact(i, float(closed[i]))
		_grip_m = c / 3.0
		_grip_dir = (_grip_m - wr).normalized()
	_jaw_cache.clear()
	var to_grip := _grip_m - wr
	_links[2] = Vector2(to_grip.x, to_grip.y).length()
	_rest_deg[2] = rad_to_deg(atan2(to_grip.y, to_grip.x))
	# The lower arm's outline about the shoulder's pin (its side plates and the cable down its back):
	# the lowest it comes, leaning each way a degree at a time, against the ring's top.
	var lower := _segment_points(_arm_joints[0], [_arm_joints[1]])
	var outline := PackedVector2Array()
	for p in lower:
		outline.append(Vector2(p.x - sh.x, p.y - sh.y))
	outline = Geometry2D.convex_hull(outline)
	var floor_m := (RING_H + 0.004 - PIVOT_H) / ARM_SCALE
	for dir in [1, -1]:
		var deg := 0
		while absi(deg) < 170 and _lowest(outline, deg + dir) >= floor_m:
			deg += dir
		if dir > 0:
			_sh_range.y = deg
		else:
			_sh_range.x = deg
	# Points to test poses with (against the hull, the camera head and its lens), each from its pin.
	_fit_wrist_ball()
	_pts = [_thin(lower, sh, 0.05), _thin(_segment_points(_arm_joints[1], [_arm_joints[2]]), el, 0.05), _thin(_segment_points(_arm_joints[2], []), wr, 0.05)]


## Moves the vertices of `mi` within `radius` of `at` (both model space) by `by` (model space), all of it
## at `at` and less further out (a smooth dent; a mesh shared with other copies is copied first).
func _dent(mi: MeshInstance3D, at: Vector3, radius: float, by: Vector3) -> void:
	if mi == null or mi.mesh == null:
		return
	var to_mesh := _model_xf(mi).affine_inverse()
	var local_at := to_mesh * at
	var local_by := to_mesh.basis * by
	var local_r := radius * (to_mesh.basis * Vector3.RIGHT).length()
	var dented := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in verts.size():
			var d := verts[k].distance_to(local_at) / local_r
			if d < 1.0:
				verts[k] += local_by * pow(1.0 - d * d, 2.0)
		arrays[Mesh.ARRAY_VERTEX] = verts
		dented.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		dented.surface_set_material(s, mi.mesh.surface_get_material(s))
	mi.mesh = dented


## The wrist turns on a ball: the model's neck (a ringed stub between the upper arm's block and the
## wrist's housing, its pin inside the block) is cut away within WRIST_BALL of the pin and a steel ball
## on the upper arm's end, round the pin, takes its place: the wrist's housing turns about it and it
## is the same at any bend (the neck swept 4–28 mm into the block whichever way the wrist bent).
func _fit_wrist_ball() -> void:
	var pivot := _arm_joints[2]
	var mi := pivot.get_node_or_null("wrist") as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var cut := WRIST_BALL / ARM_SCALE
	var to_pin := _relative_xf(mi, pivot)   # the pin is the pivot's origin
	var trimmed := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if index.is_empty():
			index.resize(verts.size())
			for k in verts.size():
				index[k] = k
		var keep := PackedInt32Array()
		for t in range(0, index.size(), 3):   # (whole triangles outside the ball: none of it reaches in)
			if (to_pin * verts[index[t]]).length() >= cut and (to_pin * verts[index[t + 1]]).length() >= cut \
					and (to_pin * verts[index[t + 2]]).length() >= cut:
				keep.append_array([index[t], index[t + 1], index[t + 2]])
		trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _compact(arrays, keep))
		trimmed.surface_set_material(s, mi.mesh.surface_get_material(s))
	mi.mesh = trimmed
	var ball := MeshInstance3D.new()
	ball.name = "WristBall"
	var sphere := SphereMesh.new()
	sphere.radius = cut
	sphere.height = cut * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	ball.mesh = sphere
	ball.material_override = StationBuilder.paint(Color(0.34, 0.33, 0.31), 0.62, 0.75)   # worn steel
	ball.position = _relative_xf(pivot, _arm_joints[1]).origin   # the upper arm's: round, it is the same at any bend
	_arm_joints[1].add_child(ball)


## Each jaw as four convex pieces along its length (pivot frame, metres; the arm's scale taken out),
## and the same grown 4 mm: what the jaws touch is tested against these (_touches).
func _build_jaw_shapes() -> void:
	for i in 3:
		var pivot := _arm_joints[3 + i]
		var pts := PackedVector3Array()
		for mi in pivot.find_children("*", "MeshInstance3D", true, false):
			var xf := _relative_xf(mi as Node3D, pivot)
			for v in (mi as MeshInstance3D).mesh.get_faces():
				pts.append(xf * v * ARM_SCALE)
		var tip: Vector3 = ((_jaw_rest[i] as Transform3D).affine_inverse() * (_jaw_tip[i] as Vector3)) * ARM_SCALE
		_jaw_lever[i] = tip.length()
		var along := tip.normalized()
		var lo := INF
		var hi := -INF
		for p in pts:
			lo = minf(lo, p.dot(along))
			hi = maxf(hi, p.dot(along))
		var pieces := 4
		var step := (hi - lo) / pieces
		_jaw_shapes[i] = []
		_jaw_fat[i] = []
		for k in pieces:
			var a := lo + k * step - 0.003
			var b := lo + (k + 1) * step + 0.003
			var part := PackedVector3Array()
			var centre := Vector3.ZERO
			for p in pts:
				var t := p.dot(along)
				if t >= a and t <= b:
					part.append(p)
					centre += p
			if part.size() < 4:
				continue
			centre /= part.size()
			var shape := ConvexPolygonShape3D.new()
			shape.points = part
			(_jaw_shapes[i] as Array).append(shape)
			var grown := PackedVector3Array()
			for p in part:
				grown.append(p + (p - centre).normalized() * 0.004)
			var fat := ConvexPolygonShape3D.new()
			fat.points = grown
			(_jaw_fat[i] as Array).append(fat)


## The repeater rack (RACK_PLATE): the tray, its edges turned down on three sides, bolted through its
## front strip to the deck, and two square struts from under its back down to the hull's rear face,
## each ending on a foot plate laid on that face where a line from the tray meets it (the hull's own
## triangles). Steel as the swivel's ring. Shown while the mission gives the robot repeaters (_process),
## with its collider (_rack_shape: the tray, and the case on it while it rides there).
func _build_rack(chassis: Node3D) -> void:
	_rack = Node3D.new()
	_rack.name = "Rack"
	_rack.visible = false
	add_child(_rack)
	# Dark worn steel (CC0 metal027), mapped on the rack itself: in world space its grain slid over
	# the steel as the robot drove.
	var steel := (StationBuilder.surface("pipe") as StandardMaterial3D).duplicate() as StandardMaterial3D
	steel.uv1_world_triplanar = false
	steel.uv1_scale = Vector3.ONE / 0.35
	steel.albedo_color = Color(1.25, 1.22, 1.12)
	steel.metallic = 0.45
	var plate := RACK_PLATE
	var top := plate.end.y
	StationBuilder.box(_rack, plate.size, plate.get_center(), steel).name = "Tray"
	var t := 0.003   # the turned-down edges' sheet
	var drop := Vector3(0, -RACK_SKIRT * 0.5 + plate.size.y * 0.5, 0)
	StationBuilder.box(_rack, Vector3(t, RACK_SKIRT, plate.size.z - 0.03), Vector3(plate.position.x + t * 0.5, plate.get_center().y, plate.get_center().z + 0.015) + drop, steel)
	StationBuilder.box(_rack, Vector3(t, RACK_SKIRT, plate.size.z - 0.03), Vector3(plate.end.x - t * 0.5, plate.get_center().y, plate.get_center().z + 0.015) + drop, steel)
	StationBuilder.box(_rack, Vector3(plate.size.x, RACK_SKIRT, t), Vector3(plate.get_center().x, plate.get_center().y, plate.end.z - t * 0.5) + drop, steel)
	for x in [-0.19, -0.11, -0.03]:   # bolt heads along the front strip, over the deck
		StationBuilder.cylinder(_rack, 0.0065, 0.004, Vector3(x, top + 0.002, plate.position.z + 0.009), Vector3.ZERO, steel).name = "Bolt"
	# The hull's faces (robot space), the wheels and tracks' turning parts left out.
	var tris := PackedVector3Array()
	for mi in chassis.find_children("*", "MeshInstance3D", true, false):
		var n: Node = mi
		var turning := false
		while n != chassis:
			if str(n.name).begins_with("pivot_"):
				turning = true
			n = n.get_parent()
		if turning or (mi as MeshInstance3D).mesh == null:
			continue
		var xf := _relative_xf(mi as Node3D, self)
		for v in (mi as MeshInstance3D).mesh.get_faces():
			tris.append(xf * v)
	var tube := 0.02
	for x: float in RACK_STRUTS:
		var dir := Vector3(0.0, -0.75, -0.66).normalized()
		# Welded under the tray: its end's upper edge (half the tube across, tipped with the strut)
		# just inside the tray's 8 mm, so nothing shows through the top the case stands on.
		var lift := tube * 0.5 * absf(dir.z)
		var from := Vector3(x, plate.end.y - lift - 0.001, plate.end.z - 0.045)
		var hit := Vector3.INF
		var normal := Vector3.BACK
		for k in range(0, tris.size(), 3):
			var h: Variant = Geometry3D.segment_intersects_triangle(from, from + dir * 0.5, tris[k], tris[k + 1], tris[k + 2])
			if h != null and from.distance_to(h) < from.distance_to(hit):
				hit = h
				normal = (tris[k + 1] - tris[k]).cross(tris[k + 2] - tris[k]).normalized()
		if not hit.is_finite():
			continue
		if normal.dot(dir) > 0.0:
			normal = -normal
		var foot_t := 0.005
		var foot := Transform3D(Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.BACK), hit + normal * foot_t * 0.5)
		var pad := StationBuilder.box(_rack, Vector3(0.045, 0.045, foot_t), Vector3.ZERO, steel)
		pad.transform = foot
		pad.name = "StrutFoot"
		var end := hit + normal * foot_t * 0.5   # the strut runs into its foot plate's middle
		var bar := StationBuilder.box(_rack, Vector3(tube, tube, from.distance_to(end)), Vector3.ZERO, steel)
		bar.transform = Transform3D(Basis.looking_at(end - from, Vector3.RIGHT), (from + end) * 0.5)
		bar.name = "Strut"
	_rack_shape = CollisionShape3D.new()
	_rack_shape.name = "RackShape"
	_rack_shape.shape = BoxShape3D.new()
	_rack_shape.disabled = true
	add_child(_rack_shape)


## The rack is fitted when the mission's K network gives the robot repeaters (whether or not any are
## left on it).
func _rack_fitted() -> bool:
	if Sim.sim == null:
		return false
	var k: Variant = Sim.sim.get("_k")
	return k is Dictionary and int((k as Dictionary).get("repeaters", 0)) > 0


## The rack and its collider: the tray and struts, and up over the case while one rides there.
func _show_rack() -> void:
	var fitted := _rack_fitted()
	if _rack.visible != fitted:
		_rack.visible = fitted
	var top := RACK_PLATE.end.y + (0.33 if _cargo.visible else 0.0)
	var box := AABB(Vector3(RACK_PLATE.position.x, DECK_Y - 0.13, RACK_PLATE.position.z), Vector3(RACK_PLATE.size.x, 0.0, RACK_PLATE.size.z))
	box.size.y = top - box.position.y
	var shape := _rack_shape.shape as BoxShape3D
	if not shape.size.is_equal_approx(box.size) or _rack_shape.disabled == fitted:
		shape.size = box.size
		_rack_shape.position = box.get_center()
		_rack_shape.set_deferred("disabled", not fitted)


## A road wheel as Meshy cut it carries bits of the track and the hull round its rim (out to 1.5 times
## its radius): turning, they swung under it into the floor (5–12 mm). What lies past `radius` of its
## axle (model units) stays put with the hull; the round wheel turns about its own middle, which is
## returned (the pivot's space).
func _split_wheel(pivot: Node3D, radius: float) -> Vector3:
	var mi := pivot.get_node_or_null(str(pivot.name).trim_prefix("pivot_")) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return Vector3.ZERO
	var axis := (pivot.basis.inverse() * (pivot.get_meta("axis") as Vector3)).normalized()
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if index.is_empty():
		index.resize(verts.size())
		for k in verts.size():
			index[k] = k
	var hub := Vector3.ZERO   # the pivot's origin, then the round part's own middle
	var inner := PackedInt32Array()
	var outer := PackedInt32Array()
	for n in 2:
		inner.clear()
		outer.clear()
		var box := AABB()
		var first := true
		for t in range(0, index.size(), 3):
			var c := mi.transform * ((verts[index[t]] + verts[index[t + 1]] + verts[index[t + 2]]) / 3.0) - hub
			if (c - axis * c.dot(axis)).length() <= radius:
				inner.append_array([index[t], index[t + 1], index[t + 2]])
				for k in 3:
					var v := mi.transform * verts[index[t + k]]
					box = AABB(v, Vector3.ZERO) if first else box.expand(v)
					first = false
			else:
				outer.append_array([index[t], index[t + 1], index[t + 2]])
		var mid := box.get_center()
		hub = mid - axis * (mid - hub).dot(axis) if n == 0 else hub
	if outer.is_empty():
		return hub
	var material := mi.get_active_material(0)
	var meshes: Array[ArrayMesh] = []
	for list in [inner, outer]:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _compact(arrays, list))
		m.surface_set_material(0, material)
		meshes.append(m)
	mi.mesh = meshes[0]
	var rest := MeshInstance3D.new()
	rest.name = str(mi.name) + "_rim"
	rest.mesh = meshes[1]
	rest.material_override = mi.material_override
	rest.transform = pivot.transform * mi.transform
	pivot.get_parent().add_child(rest)
	return hub


## A surface's arrays keeping only the triangles in `index` and the vertices they use (a mesh cut in
## two keeps no stray vertices of the other part).
static func _compact(arrays: Array, index: PackedInt32Array) -> Array:
	var remap := {}
	var order := PackedInt32Array()
	var out_index := PackedInt32Array()
	for i in index:
		if not remap.has(i):
			remap[i] = order.size()
			order.append(i)
		out_index.append(remap[i])
	var out := arrays.duplicate()
	for slot in out.size():
		var a = arrays[slot]
		if slot == Mesh.ARRAY_INDEX or a == null:
			continue
		var per := 1
		if slot == Mesh.ARRAY_TANGENT or slot == Mesh.ARRAY_BONES or slot == Mesh.ARRAY_WEIGHTS:
			per = 4
		var count: int = (a as Variant).size() if a is Array or typeof(a) >= TYPE_PACKED_BYTE_ARRAY else 0
		if count == 0:
			continue
		var verts: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if count != verts * per:
			continue
		var b = a.duplicate()
		b.resize(order.size() * per)
		for n in order.size():
			for k in per:
				b[n * per + k] = a[order[n] * per + k]
		out[slot] = b
	out[Mesh.ARRAY_INDEX] = out_index
	return out


static func _lowest(outline: PackedVector2Array, deg: float) -> float:
	var s := sin(deg_to_rad(deg))
	var c := cos(deg_to_rad(deg))
	var low := INF
	for p in outline:
		low = minf(low, p.x * s + p.y * c)
	return low


## One point per `cell` cube (arm model units; 0.08: 3 cm), relative to `from`.
static func _thin(points: PackedVector3Array, from: Vector3, cell: float = 0.08) -> PackedVector3Array:
	var cells := {}
	for p in points:
		var key := Vector3i((p / cell).floor())
		if not cells.has(key):
			cells[key] = p - from
	var out := PackedVector3Array()
	for k in cells:
		out.append(cells[k])
	return out


## Vertices (arm model space, at rest) of the meshes under `pivot`, leaving out those under `skip`.
func _segment_points(pivot: Node3D, skip: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		var n: Node = mi
		var skipped := false
		while n != pivot:
			if n in skip:
				skipped = true
			n = n.get_parent()
		if skipped or (mi as MeshInstance3D).mesh == null:
			continue
		var xf := _model_xf(mi as Node3D)
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	return out


func _model_xf(n: Node3D) -> Transform3D:
	return _relative_xf(n, arm)


static func _relative_xf(n: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## The three jaws' angles: JAWS_OPEN, JAWS_SHUT, three angles as they are, or a radius (metres from the
## grip's line to each tip).
func _jaws(jaws: Variant) -> Array:
	if jaws is Array:
		return (jaws as Array).duplicate()
	if jaws is String:   # "grip": as the last grip closed them
		return _grip_jaws.duplicate()
	var radius := float(jaws)
	if radius == JAWS_SHUT:
		return SHUT_DEG.duplicate()
	var r := snappedf(OPEN_R if radius < 0.0 else radius, 0.0005)
	if not _jaw_cache.has(r):
		_jaw_cache[r] = [_jaw_angle(0, r / ARM_SCALE), _jaw_angle(1, r / ARM_SCALE), _jaw_angle(2, r / ARM_SCALE)]
	return (_jaw_cache[r] as Array).duplicate()


## The angle that brings jaw `i`'s fingertip `r` (model units) from the grip's line, coming from
## open: its distance falls as it closes, down to where the tip would cross the line.
func _jaw_angle(i: int, r: float) -> float:
	var closest := 0.0
	var least := INF
	for deg in range(-60, 61):
		var d := _off_line(i, deg)
		if d < least:
			least = d
			closest = deg
	if r <= least:
		return closest
	var lo := -60.0
	if _off_line(i, lo) <= r:
		return lo
	var hi := closest
	for k in 30:
		var mid := (lo + hi) * 0.5
		if _off_line(i, mid) > r:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## How near jaw `i`'s fingertip comes to the grip's line at `deg` (model units).
func _off_line(i: int, deg: float) -> float:
	var t := _contact(i, deg) - _wrist_m
	return (t - _grip_dir * t.dot(_grip_dir)).length()


## The point of jaw `i`'s fingertip nearest the grip's line (model, the wrist at rest) at `deg`:
## where it touches a bar along the line.
func _contact(i: int, deg: float) -> Vector3:
	var pivot_at: Vector3 = _jaw_pivot[i]
	var turn := Basis(_jaw_axis[i], deg_to_rad(deg))
	var best := Vector3.ZERO
	var least := INF
	for p: Vector3 in _jaw_pts[i]:
		var q := pivot_at + turn * (p - pivot_at)
		var t := q - _wrist_m
		var d := (t - _grip_dir * t.dot(_grip_dir)).length_squared()
		if d < least:
			least = d
			best = q
	return best


## Off, the white headlight, or the infrared illuminator; the lamp's glass shows which.
func set_light(mode: String) -> void:
	light_mode = mode if mode in ["off", "lamp", "ir"] else "off"
	headlight.visible = light_mode == "lamp"
	infrared.visible = light_mode == "ir"
	if _arm_fill:
		_arm_fill.light_color = Color(1.0, 0.45, 0.4) if light_mode == "ir" else Color(0.95, 0.97, 1.0)
		_arm_fill.light_energy = 0.0   # set each frame (_light_arm)
	match light_mode:
		"lamp":
			_lamp_mat.emission = Color(0.95, 0.97, 1.0)
			_lamp_mat.emission_energy_multiplier = 9.0
		"ir":
			_lamp_mat.emission = Color(0.55, 0.04, 0.03)
			_lamp_mat.emission_energy_multiplier = 1.6
		_:
			_lamp_mat.emission = Color.BLACK
			_lamp_mat.emission_energy_multiplier = 0.0


# ---------------------------------------------------------------- what the jaws touch

## A turn of `deg` about the arm plane's normal through `pin` (model space).
static func _hinge(pin: Vector3, deg: float) -> Transform3D:
	var b := Basis(Vector3.BACK, deg_to_rad(deg))
	return Transform3D(b, pin - b * pin)


static func _rigid(xf: Transform3D) -> Transform3D:
	return Transform3D(xf.basis.orthonormalized(), xf.origin)


## Where jaw `i`'s pivot is in pose `q` (world, with the arm's scale), as _apply_pose would put it.
func _jaw_xf(q: Array, i: int) -> Transform3D:
	var pivot: Vector3 = _jaw_pivot[i]
	var turn := Basis(_jaw_axis[i] as Vector3, deg_to_rad(float(q[4 + i])))
	var model := _hinge(Vector3(_shoulder.x, _shoulder.y, 0.0), float(q[1])) * _hinge(_elbow_m, float(q[2])) \
		* _hinge(_wrist_m, float(q[3])) * Transform3D(turn, pivot - turn * pivot) * (_jaw_rest[i] as Transform3D)
	return global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[0]))), TURRET_AT) * arm.transform * model


## The things round a work point (world) the jaws may touch and the arm must keep out of: every mesh
## within `radius` that is not the robot's own nor a wall or a floor (those have colliders).
func _meshes_near(at: Vector3, radius: float) -> Array:
	for id in _touch.keys():   # what has gone since (a repeater rebuilt, a prop freed)
		if not is_instance_valid(_touch[id][0]):
			_free_touch(id)
	var root: Node = tunnel if tunnel else get_parent()
	if root == null:
		return []
	var ball := AABB(at - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	var out := []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or is_ancestor_of(mi):
			continue
		var box := mi.global_transform * mi.get_aabb()
		if box.get_longest_axis_size() < 2.5 and box.intersects(ball):
			out.append(mi)
	return out


func _touch_of(mi: MeshInstance3D) -> Array:
	var id := mi.get_instance_id()
	if not _touch.has(id):
		var faces := mi.mesh.get_faces()
		var scale := mi.global_transform.basis.get_scale()
		for k in faces.size():
			faces[k] = faces[k] * scale
		var space := PhysicsServer3D.space_create()
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		var shape := PhysicsServer3D.concave_polygon_shape_create()
		PhysicsServer3D.shape_set_data(shape, {"faces": faces, "backface_collision": true})
		PhysicsServer3D.body_add_shape(body, shape)
		PhysicsServer3D.body_set_space(body, space)
		_touch[id] = [mi, space, body, shape]
	return _touch[id]


func _free_touch(id: int) -> void:
	var e: Array = _touch[id]
	PhysicsServer3D.free_rid(e[2])
	PhysicsServer3D.free_rid(e[3])
	PhysicsServer3D.free_rid(e[1])
	_touch.erase(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for id in _touch.keys():
			_free_touch(id)


## Whether jaw `i` at `xf` (world, as _jaw_xf gives it) touches any of `meshes`; `moved` puts a mesh
## somewhere else for the test (mesh -> its world transform: a wheel turned further); `fat`: with the
## jaw grown 4 mm (something about to touch it).
func _touches(i: int, xf: Transform3D, meshes: Array, moved: Dictionary = {}, fat: bool = false) -> bool:
	var jaw := _rigid(xf)
	for m in meshes:
		if not is_instance_valid(m):
			continue
		var mi := m as MeshInstance3D
		var at: Transform3D = moved.get(mi, mi.global_transform)
		if not (at * mi.get_aabb()).grow(0.25).has_point(jaw.origin):
			continue
		var e := _touch_of(mi)
		var state := PhysicsServer3D.space_get_direct_state(e[1])
		_touch_query.transform = _rigid(at).affine_inverse() * jaw
		for shape in (_jaw_fat[i] if fat else _jaw_shapes[i]):
			_touch_query.shape = shape
			if not state.intersect_shape(_touch_query, 1).is_empty():
				return true
	return false


## Jaw `i` closing from `from` towards `to` (degrees) with the arm in pose `q`: the angle where it
## first touches one of `meshes`, a hair (TOUCH_GAP) short of it, and whether it touched; `to` when
## nothing is in its way.
func _close_on(q: Array, i: int, from: float, to: float, meshes: Array, moved: Dictionary = {}) -> Array:
	var pose := q.duplicate()
	var dir := signf(to - from)
	var a := from
	while (to - a) * dir > 0.001:
		var b := a + dir * minf(2.0, absf(to - a))
		pose[4 + i] = b
		if _touches(i, _jaw_xf(pose, i), meshes, moved):
			var lo := a
			var hi := b
			for k in 7:
				pose[4 + i] = (lo + hi) * 0.5
				if _touches(i, _jaw_xf(pose, i), meshes, moved):
					hi = pose[4 + i]
				else:
					lo = pose[4 + i]
			return [lo - dir * rad_to_deg(TOUCH_GAP / float(_jaw_lever[i])), true]
		a = b
	return [to, false]


## Jaw `i`'s angle opened from `from` until it is clear of `meshes` in pose `q` (it went round a
## handle into the handle).
func _open_clear(q: Array, i: int, from: float, meshes: Array) -> float:
	var pose := q.duplicate()
	var a := from
	pose[4 + i] = a
	while a > -55.0 and _touches(i, _jaw_xf(pose, i), meshes, {}, true):
		a -= 3.0
		pose[4 + i] = a
	return a


## How the jaws take hold of what is at `at` (robot space) pointing `tool`: the arm's pose there, each
## jaw opened clear of it all the way in from `back` (robot space, from where the jaws come in) and
## each closed onto it (stopping where it touches; a jaw that meets nothing shuts), and which touched.
func _grasp(at: Vector3, tool: float, meshes: Array, back: Vector3, branch: float = 0.0) -> Dictionary:
	var pose := _solve(at, tool, JAWS_OPEN, false, false, branch).slice(0, 4)
	var open := _jaws(JAWS_OPEN)
	for n in 4:   # the way in: open enough at each point of it
		var p := _solve(at.lerp(back, n / 3.0), tool, JAWS_OPEN, false, false, branch).slice(0, 4)
		for i in 3:
			open[i] = _open_clear(p + open, i, float(open[i]), meshes)
	var shut := []
	var touch := []
	for i in 3:
		var r := _close_on(pose + open, i, float(open[i]), float(SHUT_DEG[i]), meshes)
		shut.append(r[0])
		touch.append(r[1])
	var watch := [[], [], []]   # per jaw, what it is not already by (what may come round into it)
	for i in 3:
		var xf := _jaw_xf(pose + shut, i)
		for m in meshes:
			if not _touches(i, xf, [m], {}, true):
				(watch[i] as Array).append(m)
	return {"pose": pose, "open": open, "shut": shut, "touch": touch, "watch": watch}


func _pose_now() -> Array:
	var q := []
	for i in 7:
		q.append(_q[i])
	return q


# ---------------------------------------------------------------- what the arm does

## The arm works something in front (a rack, a fuse box, a projector): it reaches in with the jaws
## open, closes them onto whatever is there (each jaw stops where it touches; they click only if one
## does), holds a moment, lets go, draws back and folds.
func reach() -> void:
	var at := to_local(aim) if aim.is_finite() else Vector3(0.0, 0.62, -1.0)
	at.x += 0.12   # keep the arm on the right, clear of the camera head
	if _turned_to(at, func() -> void: reach()):
		return
	var steps := _take(at, 180.0, _meshes_near(to_global(at), 0.3))
	steps.append_array([{"wait": 0.5}, {"release": true}, {"retreat": 0.06}, {"retreat": 0.15, "free": true}])
	_run(steps)


## Dev and later work: the jaws to a point (robot space), pointing `tool` degrees in the arm's plane
## (180 straight out, 270 straight down), and they stay there. A point the arm cannot reach without
## going into the camera head, its lens's space or the hull (left of the head) turns the robot first.
func reach_to(at: Vector3, tool: float = 180.0, jaws: Variant = JAWS_OPEN) -> void:
	if _turned_to(at, func() -> void: reach_to(to_local(_turn_target), tool, jaws), tool):
		return
	_run([{"at": at, "tool": tool, "r": jaws}], false)


## When no clean pose reaches `at` (robot space) the robot turns on the spot to put it right of the
## swivel (WORK_BEARING), as it does driving up to work, and then `again`; true if it turns.
var _turn_target := Vector3.INF
func _turned_to(at: Vector3, again: Callable, tool: float = 180.0) -> bool:
	_solve(at, tool)
	if solve_clean or _closer:
		_closer = false
		return false
	_closer = true
	_turn_target = to_global(at)
	var local := at - TURRET_AT
	approach(_turn_target, again, Vector2(local.x, local.z).length())
	return true


## Folds the arm away (the turret clear of the head while it turns).
func stow() -> void:
	_run([], true)


## The arm is doing something, or the robot is driving up to do it.
func is_working() -> bool:
	return not _steps.is_empty() or not _step.is_empty() or not _approach.is_empty()


## The way the jaws take hold of something at `at` (robot space), pointing `tool` (tipped where the
## head, its lens or the hull are in the way): in along the jaws' own line from 9 cm back, each jaw
## opened clear of it, then each closed onto it, stopping where it touches (_grasp). `then` the
## moment the jaws are on it.
func _take(at: Vector3, tool: float, meshes: Array, then: Callable = Callable(), branch: float = 0.0) -> Array:
	var t := tool
	if branch == 0.0:   # (a move planned already keeps its tool and elbow: _reach_all)
		_solve(at, tool)
		t = solve_tool
		branch = solve_branch
	var back := at - _tool_dir(at, t) * 0.09
	var g := _grasp(at, t, meshes, back, branch)
	var way_in := _solve(back, t, JAWS_OPEN, false, false, branch).slice(0, 4)
	return [{"pose": way_in + (g["open"] as Array)}, {"pose": (g["pose"] as Array) + (g["open"] as Array)},
		{"grip": g["shut"], "touch": g["touch"], "open": g["open"], "then": then, "watch": g["watch"], "tool": t, "branch": branch}]


## The jaws' line (robot space, from the wrist out through the grip) at `at` pointing `tool`.
func _tool_dir(at: Vector3, tool: float) -> Vector3:
	var yaw := deg_to_rad(float(_in_arm_plane(at)[0]))
	return Basis(Vector3.UP, yaw) * Vector3(0.0, sin(deg_to_rad(tool)), cos(deg_to_rad(tool)))


## The tool angle of a pose (degrees in the arm's plane).
func _tool_of(q: Array) -> float:
	return float(_rest_deg[2]) + float(q[1]) + float(q[2]) + float(q[3])


## Puts down what it carries ahead on its right (a repeater; _floor_spot): the jaws, pointing down,
## take it by its handle off the rack where it rides (_cargo; they close onto the handle, the click as
## they touch it), lift it clear, swing it round behind the swivel hanging square under them, lower it
## until it stands on the floor, open off its handle and, the frame they are clear of it, let it go
## (`release` gets where it stands, in world space: the one on the floor shows in that same frame);
## the arm draws up and folds back. With nothing on the rack it shows in the jaws over the spot (see
## docs).
func place(kind: String, release: Callable = Callable()) -> void:
	var floor_y := _floor_under(_floor_spot)
	var spot := Vector3(_floor_spot.x, floor_y + _grip_at(kind).y + 0.003, _floor_spot.z)
	var over := spot + Vector3(0, 0.3, 0)
	var q_spot := _solve(spot, 270.0, JAWS_OPEN, false, false)
	var steps: Array = []
	if kind == "repeater" and _rack_fitted() and not _cargo.visible:
		_cargo.visible = true   # (set down twice where it stands: the next one off the rack too)
	if kind == "repeater" and _cargo.visible:
		_cargo_busy = true
		var handle := _cargo.position + _cargo.basis * _grip_at(kind)
		steps = _take(handle, 270.0, _cargo.find_children("*", "MeshInstance3D", true, false), func() -> void:
			_cargo.visible = false   # the same one, in the jaws now
			_hold(kind, _pose_now(), _cargo.global_basis.orthonormalized()))
		steps.append({"retreat": 0.15, "up": true})   # up off the rack
		steps.append({"at": BEHIND + Vector3(0, 0.15, 0) + Vector3(0, _grip_at(kind).y, 0), "tool": 270.0, "r": "grip", "fixed": true})   # round behind the swivel, clear of the head
		steps.append({"at": over, "tool": 270.0, "r": "grip", "fixed": true})
	else:
		steps = [{"at": over, "tool": 270.0, "r": JAWS_OPEN, "fixed": true},
			{"call": func() -> void: _hold(kind, q_spot)},
			{"grip": "held"}]
	steps.append({"path": func(k: float) -> Vector3: return over.lerp(spot, k), "tool": 270.0, "r": "grip", "seconds": 1.2})
	steps.append({"release": true, "clear": true, "then": func() -> void:
		var stands := (_held.get_child(0) as Node3D).global_position if _held.get_child_count() > 0 else _held.global_position
		_hold("")
		if release.is_valid():
			release.call(Vector3(stands.x, global_position.y + floor_y, stands.z))})
	steps.append({"retreat": 0.2, "up": true})
	steps.append({"call": func() -> void: _cargo_busy = false})
	_run(steps)


## Picks something up (a repeater beside it on the right, or the master tape off a desk ahead): the
## jaws open over it, go down, close onto it (`grasp` is called as they touch it: it leaves its
## place, and the one in the jaws stands exactly as it stood), lift it; a repeater goes onto the
## rack (or, the rack taken, into the load, which nothing shows yet: see docs); `keep` holds on to it.
func pick(kind: String, grasp: Callable = Callable(), keep: bool = false) -> void:
	var at: Vector3
	var tool := 270.0
	var meshes: Array = []
	var stands: Variant = null
	if kind == "repeater":
		var near := _repeater_near(to_global(_floor_spot))
		if not near.is_empty():
			at = to_local(near[0])
			meshes = near[1]
			stands = near[2]
		else:
			at = Vector3(_floor_spot.x, _floor_under(_floor_spot) + _grip_at("repeater").y, _floor_spot.z)
	else:
		# The tape is taken from the right of the desk ahead: in front of the lens its 38 cm case
		# filled the whole picture.
		at = (to_local(aim) + Vector3(0.3, 0.08, 0)) if aim.is_finite() else Vector3(0.3, 0.85, -1.0)
		tool = 180.0
		meshes = _meshes_near(to_global(at), 0.3)
	var to_deck := kind == "repeater" and not keep and not _cargo.visible and _rack_fitted()
	if to_deck:
		_cargo_busy = true
	var steps := _take(at, tool, meshes, func() -> void:
		_hold(kind, _pose_now(), stands)
		if grasp.is_valid():
			grasp.call())
	steps.append({"retreat": 0.12, "up": true})
	if to_deck:   # onto the rack where it rides, set down on it as it hangs
		var handle := CARGO_AT + _grip_at(kind) + Vector3(0, 0.003, 0)
		_solve(handle, 270.0, JAWS_OPEN, false, false)
		var bend := solve_branch
		var over := handle + _lift_dir(handle, 270.0, 0.08, bend) * 0.08   # (down onto it as it came off)
		steps.append({"at": BEHIND + Vector3(0, 0.15, 0) + Vector3(0, _grip_at(kind).y, 0), "tool": 270.0, "r": "grip", "fixed": true})
		steps.append({"at": over, "tool": 270.0, "r": "grip", "fixed": true, "branch": bend})
		steps.append({"path": func(k: float) -> Vector3: return over.lerp(handle, k), "tool": 270.0, "r": "grip", "seconds": 1.0})
		steps.append({"release": true, "clear": true, "then": func() -> void:
			var model := _held.get_child(0) as Node3D
			if model:
				_cargo.global_transform = Transform3D(model.global_basis.orthonormalized(), model.global_position)
				_cargo.position.y = RACK_PLATE.end.y   # (let go 3 mm over the tray: it settles onto it)
			_cargo.visible = true
			_hold("")})
		steps.append({"retreat": 0.2, "up": true})
		steps.append({"call": func() -> void: _cargo_busy = false})
	elif not keep:
		steps.append({"call": func() -> void: _hold("")})
	_run(steps)


## Something stays in the jaws while it is carried (the master tape rides home in them).
func carry(kind: String) -> void:
	if _steps.is_empty() and _step.is_empty() and kind != _holding:
		_hold(kind, _pose_now())
		_set_jaws(_held_jaws()[0] if kind != "" else _jaws(JAWS_SHUT))
		_gripped = kind != ""


## The floor's height under a robot-space point (robot space; 0 when there is none to see).
func _floor_under(at: Vector3) -> float:
	if not is_inside_tree():
		return 0.0
	var from := to_global(Vector3(at.x, 0.3, at.z))
	var down := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.0)
	down.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(down)
	return to_local(hit["position"]).y if not hit.is_empty() else 0.0


## A repeater standing near `at` (world): where its handle is (world) and its meshes; empty if none.
func _repeater_near(at: Vector3) -> Array:
	var probe := REPEATER.instantiate() as Node3D
	var mesh := (probe.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	probe.free()
	for m in _meshes_near(at, 0.6):
		if (m as MeshInstance3D).mesh == mesh:
			var root := (m as Node3D).get_parent_node_3d()
			return [root.global_transform * (HANDLE_AT["repeater"] as Vector3), [m], root.global_basis.orthonormalized()]
	return []


## Turns a handwheel the way an arm with no roll at the wrist can (gripping the rim, the rim turned
## inside the jaws and went through them): the jaws shut into a fist, go in between two spokes behind
## one and push it round, `stroke` degrees at most each time and `strokes` × `stroke` in all, coming
## out, round and in behind the next spoke between pushes. The first push is stiff: the arm strains
## against the seated valve until it gives with a jolt; the rest run freer. `turned` gets the degrees
## as the wheel goes (positive: anticlockwise looking down the axis), as far as the fist has really
## pushed the spoke, and the wheel turns with it in that same frame.
## The fist's grip point stands 1 cm out of the wheel's mid-plane: the long jaw's fingertip reaches
## 1 cm into the spokes' depth while the jaws' broad bodies stay in front of the rim and hub (deeper,
## they caught the rim between the spokes).
const FIST_DEPTH := 0.01
const FIST_BACK := 0.022          # metres: how far behind the spoke the fist goes in
const PUSH_WINDOW := 75.0         # degrees either side of the shoulder's side of the wheel
func crank(centre: Vector3, axis: Vector3, radius: float, strokes: int, stroke: float, turned: Callable, _grip_r: float = 0.0) -> void:
	var s0 := _in_plane(to_global(TURRET_AT) - centre, axis).normalized()
	var rp := [radius * 0.7]   # how far out from the hub the fist goes in (settled below)
	var fist := func(phi: float, out: float = 0.0) -> Vector3:
		return to_local(centre + axis * (FIST_DEPTH + out) + Basis(axis, deg_to_rad(phi)) * s0 * float(rp[0]))
	var along: Array = []
	for n in 7:
		along.append(fist.call(lerpf(-PUSH_WINDOW, PUSH_WINDOW, n / 6.0)))
	var front := 180.0 if absf(axis.y) < 0.7 else 270.0   # a standing wheel is worked from the front
	if _drove_closer(centre, along, front, func() -> void: crank(centre, axis, radius, strokes, stroke, turned)):
		return
	var how := _reach_all(along, front)
	if how.is_empty():
		how = [front, 1.0]
	var tool := float(how[0])
	var meshes := _meshes_near(centre, radius + 0.3)
	var wheel: Array = []         # the meshes that turn with the wheel (under a joint pinned on its axis)
	var pivot: Node3D = null
	for m in meshes:
		var p := _joint_of(m as Node3D)
		if p and _in_plane(p.global_position - centre, axis).length() < 0.02:
			wheel.append(m)
			pivot = p
	var branch := float(how[1])
	var still: Array = meshes.filter(func(m) -> bool: return not wheel.has(m))
	var depth := [FIST_DEPTH]
	var fist_q := func(phi: float) -> Array:
		var at := to_local(centre + axis * float(depth[0]) + Basis(axis, deg_to_rad(phi)) * s0 * float(rp[0]))
		return _pose_for(at, tool, branch) + _jaws(JAWS_SHUT)
	# The fist against the wheel turned `beta` further, and against what stands still round it.
	var touching := func(phi: float, beta: float) -> bool:
		var q: Array = fist_q.call(phi)
		var moved := {}
		var turn := Basis(axis, deg_to_rad(beta))
		for m in wheel:
			moved[m] = Transform3D(turn, centre - turn * centre) * (m as Node3D).global_transform
		for i in 3:
			if _touches(i, _jaw_xf(q, i), wheel, moved):
				return true
		return false
	var blocked := func(phi: float) -> bool:   # what no turn takes away (rim, hub) or never turns (the valve)
		var q: Array = fist_q.call(phi)
		for i in 3:
			if _touches(i, _jaw_xf(q, i), still):
				return true
		return touching.call(phi, 0.0) and touching.call(phi, 40.0) and touching.call(phi, -40.0)
	# Where in the wheel the fist goes in: between hub and rim and a centimetre into the spokes' depth,
	# or as near that as keeps it clear of the rim, the hub and the valve all round the window.
	var found := false
	for dz in [FIST_DEPTH, FIST_DEPTH + 0.004, FIST_DEPTH + 0.008]:
		for r in [radius * 0.7, radius * 0.65, radius * 0.6, radius * 0.75, radius * 0.55]:
			depth[0] = dz
			rp[0] = r
			found = true
			var phi := -PUSH_WINDOW
			while found and phi <= PUSH_WINDOW:
				found = not blocked.call(phi)
				phi += 2.0
			if found:
				break
		if found:
			break
	fist = func(phi: float, out: float = 0.0) -> Vector3:
		return to_local(centre + axis * (float(depth[0]) + out) + Basis(axis, deg_to_rad(phi)) * s0 * float(rp[0]))
	var r_push := float(rp[0])
	# Where the fist touches the trailing side of a spoke, between a clear angle and a touching one.
	var edge := func(clear: float, hit: float, beta: float) -> float:
		for k in 8:
			var mid := (clear + hit) * 0.5
			if touching.call(mid, beta):
				hit = mid
			else:
				clear = mid
		return clear - rad_to_deg(TOUCH_GAP / r_push)
	# Stepping the fist on from `from` (clear) with the wheel turned `beta`: where it meets the spoke.
	var meet := func(from: float, beta: float) -> float:
		var phi := from
		while phi < PUSH_WINDOW + 20.0:
			if touching.call(phi + 1.0, beta):
				return edge.call(phi, phi + 1.0, beta)
			phi += 1.0
		return NAN
	var back := rad_to_deg(FIST_BACK / r_push)
	# The fist's way straight in to `phi` (and back out): how far out in front it can start, the arm
	# reaching every point of the way exactly and the jaws clear of the wheel and the valve all along
	# it (-1: no way in). Out at arm's length the start fell short of the line, and the fist cut
	# across from where it was to the spoke, through the rim.
	var way_in := func(phi: float) -> float:
		var best := -1.0
		for out in [0.015, 0.03, 0.05, 0.07, 0.09, 0.12, 0.15, 0.18]:
			var at: Vector3 = fist.call(phi, out)
			var pose := _pose_for(at, tool, branch)
			if (_fk(pose)[3] as Vector3).distance_to(at) > 0.003:
				break
			var q: Array = pose + _jaws(JAWS_SHUT)
			for i in 3:
				if _touches(i, _jaw_xf(q, i), meshes):
					return best
			best = out
		return best if best >= 0.05 else -1.0
	var total := strokes * stroke
	var done := [0.0]   # how far the wheel has really turned in all
	# Each push is planned when it begins, against the wheel as it stands then (spokes are where the
	# last push really left them).
	var plan := [Callable()]
	plan[0] = func(first: bool) -> Array:
		var steps: Array = []
		var phi := -PUSH_WINDOW
		var contact := NAN
		while total - float(done[0]) > 0.5 and phi < PUSH_WINDOW - 10.0:
			if not touching.call(phi, 0.0) and not touching.call(phi - back, 0.0):   # room behind a spoke
				var c: float = meet.call(phi, 0.0)
				if is_nan(c) or float(way_in.call(c - back)) > 0.0:   # and a clear way straight in behind it
					contact = c
					break
				phi = c   # (no way in behind that one: on past it to the next)
			phi += 2.0
		if is_nan(contact):   # done (or no spoke to push within reach of here): well clear before folding
			return [{"retreat": 0.15, "free": true}]
		var push := minf(stroke, minf(PUSH_WINDOW - contact, total - float(done[0])))
		var table: Array = [[0.0, contact]]     # [wheel degrees, the fist's angle touching the spoke there]
		for n in range(1, 7):
			var b := push * n / 6.0
			var at: float = meet.call(float(table[n - 1][1]), b)
			if is_nan(at):
				break
			table.append([b, at])
		push = float(table[table.size() - 1][0])
		if push < 5.0:
			return [{"retreat": 0.15, "free": true}]
		var start := contact - back
		var met := [false]   # the fist has met the spoke
		# The spoke goes as far as the fist really pushes it, frame by frame: the least turn that takes
		# the spoke out of the fist as it is now (a hair ahead of it), and the wheel turns that much now.
		var push_effect := func(_grip: Vector3) -> void:
			var q := _pose_now()
			var gap := rad_to_deg(2.0 * TOUCH_GAP / r_push)   # (the spoke kept 3 mm ahead of the fist)
			var in_fist := func(extra: float) -> bool:
				var moved := {}
				var turn := Basis(axis, deg_to_rad(extra))
				for m in wheel:
					moved[m] = Transform3D(turn, centre - turn * centre) * (m as Node3D).global_transform
				for i in 3:
					if _touches(i, _jaw_xf(q, i), wheel, moved):
						return true
				return false
			var left := total - float(done[0])   # (never past the turns asked for in all)
			if left <= 0.0 or not in_fist.call(gap) or in_fist.call(14.0):
				return   # the spoke is a gap ahead already (or what touches no turn takes away)
			var lo := 0.0   # (the fist in the spoke)
			var hi := 14.0  # (clear of it)
			for k in 8:
				var mid := (lo + hi) * 0.5
				if in_fist.call(mid):
					lo = mid
				else:
					hi = mid
			hi = minf(hi + gap, left)   # and the gap ahead of the fist
			if not met[0]:
				met[0] = true   # the knock of the fist meeting the spoke, in that frame
				_noise("thunk", -20.0, 1.9, to_global(_fk(_q)[3]))
			done[0] = float(done[0]) + hi
			turned.call(hi)
			if pivot:
				Console.drive_joint(pivot, float(pivot.get_meta("angle", 0.0)) + hi, 1.0, 1000.0)
		var plain := {"tool": tool, "r": JAWS_SHUT, "branch": branch, "unguarded": true}
		var out_in := maxf(float(way_in.call(start)), 0.05)
		steps.append(plain.merged({"at": fist.call(start, out_in), "fixed": true}))   # well out in front
		steps.append(plain.merged({"path": func(k: float) -> Vector3: return fist.call(start, out_in * (1.0 - k)), "seconds": 0.7}))   # straight in
		steps.append(plain.merged({"path": func(k: float) -> Vector3: return fist.call(lerpf(start, contact, k)), "seconds": 0.45, "effect": push_effect}))
		if first:
			steps.append({"strain": 0.8})
		steps.append(plain.merged({"path": func(k: float) -> Vector3: return fist.call(_table_at(table, push * k)), "effect": push_effect,
			"seconds": 1.7 if first else maxf(0.8, push / 120.0 * 0.9), "ease": "give" if first else ""}))
		var end_phi: float = table[table.size() - 1][1]
		steps.append(plain.merged({"path": func(k: float) -> Vector3: return fist.call(end_phi - back * k), "seconds": 0.35}))
		var out_out := maxf(float(way_in.call(end_phi - back)), 0.05)
		steps.append(plain.merged({"path": func(k: float) -> Vector3: return fist.call(end_phi - back, out_out * k), "seconds": 0.7}))   # straight out
		var before := float(done[0])
		steps.append({"call": func() -> void:   # the next push, unless this one moved nothing (stuck)
			_steps = ((plan[0] as Callable).call(false) if float(done[0]) - before > 2.0 else [{"retreat": 0.15, "free": true}]) + _steps})
		return steps
	_run((plan[0] as Callable).call(true))


## The fist's angle at `b` wheel degrees along a push (linear between the table's rows), and back.
static func _table_at(table: Array, b: float) -> float:
	for n in range(1, table.size()):
		if b <= float(table[n][0]) or n == table.size() - 1:
			var t := inverse_lerp(float(table[n - 1][0]), float(table[n][0]), b)
			return lerpf(float(table[n - 1][1]), float(table[n][1]), t)
	return float(table[0][1])


static func _table_inverse(table: Array, phi: float) -> float:
	if phi <= float(table[0][1]):
		return 0.0
	for n in range(1, table.size()):
		if phi <= float(table[n][1]) or n == table.size() - 1:
			var t := inverse_lerp(float(table[n - 1][1]), float(table[n][1]), phi)
			return lerpf(float(table[n - 1][0]), float(table[n][0]), t)
	return float(table[table.size() - 1][0])


## The articulated joint (Console's pivot) a mesh turns with, if any.
static func _joint_of(n: Node3D) -> Node3D:
	var p := n.get_parent()
	while p is Node3D:
		if (p as Node3D).has_meta("axis") and str(p.name).begins_with("pivot_"):
			return p
		p = p.get_parent()
	return null


## When some of `points` (robot space) are out of the arm's reach from here, the robot drives up as
## much nearer `at` (world) as it needs (once) and then `again` (the same work); true if it does.
func _drove_closer(at: Vector3, points: Array, tool: float, again: Callable) -> bool:
	var short := _shortfall(points, tool)
	if short <= 0.02 or _closer:
		_closer = false
		return false
	_closer = true
	var local := to_local(at) - TURRET_AT
	approach(at, again, maxf(Vector2(local.x, local.z).length() - short, 0.35))
	return true


static func _in_plane(v: Vector3, axis: Vector3) -> Vector3:
	return v - axis * v.dot(axis)


## Pulls something along a path with the jaws (a cover swung open, a shutter lifted): takes hold of
## what is at `handle.call(0.0)` (world space), the jaws closing onto what is really there, then draws
## it along `handle.call(k)`, k 0 → 1, over `seconds`; `moved.call(k)` moves the thing as far as the
## jaws have really taken it. They let go short of the end (a shutter's counterweight takes it from
## HANDOVER: held on, it pulled the handle up out of the jaws), draw back clear, and only then is the
## rest handed over (`moved.call(1.0)`). Should the thing come round into the jaws on its way, they let
## go there and draw back.
const HANDOVER := 0.95
func pull(handle: Callable, moved: Callable, seconds: float, _grip_r: float = 0.0) -> void:
	var at := func(k: float) -> Vector3: return to_local(handle.call(k))
	var along: Array = []
	for n in 9:
		along.append(at.call(HANDOVER * n / 8.0))
	if _drove_closer(handle.call(0.0), along, 180.0, func() -> void: pull(handle, moved, seconds)):
		return
	var how := _reach_all(along, 180.0)
	if how.is_empty():
		how = [180.0, 0.0]
	var meshes := _meshes_near(handle.call(0.0), 0.4)
	var steps := _take(at.call(0.0), float(how[0]), meshes, Callable(), float(how[1]))
	var grip: Dictionary = steps[2]
	if not (grip["touch"] as Array).has(true):
		_press(at.call(0.0), float(grip["tool"]), float(grip["branch"]), meshes, moved, seconds)
		return
	var got := [0.0]
	steps.append({"path": func(k: float) -> Vector3: return at.call(k * HANDOVER), "tool": grip["tool"], "r": grip["grip"], "branch": grip["branch"],
		"seconds": seconds * HANDOVER, "watch": grip["watch"], "effect": func(g: Vector3) -> void:
			var k := minf(_nearest_k(at, g, float(got[0])), HANDOVER)
			if k > float(got[0]):
				got[0] = k
				moved.call(k)})
	steps.append({"release": true, "clear": true})
	steps.append({"retreat": 0.08})
	steps.append({"call": func() -> void: moved.call(1.0)})
	steps.append({"retreat": 0.15, "free": true})
	_run(steps)


## Nothing to take hold of where the handle should be (VS-N1's cover has no handle on the model): a
## push latch. The jaws, shut, press the face behind it until they touch (the latch's click in that
## frame), hold, draw well back, and only then does the thing swing open by its own spring
## (`moved.call(k)` over `seconds`, easing out): nothing moves before it is pressed, and nothing the
## jaws do not touch moves with them.
func _press(at: Vector3, tool: float, branch: float, meshes: Array, moved: Callable, seconds: float) -> void:
	var dir := _tool_dir(at, tool)
	var touching := func(d: float) -> bool:
		var q := _pose_for(at + dir * d, tool, branch) + _jaws(JAWS_SHUT)
		for i in 3:
			if _touches(i, _jaw_xf(q, i), meshes):
				return true
		return false
	var lo := -0.05   # (clear)
	var hi := 0.06    # (in the face)
	if touching.call(lo) or not touching.call(hi):
		return   # nowhere to press from here
	for k in 10:
		var mid := (lo + hi) * 0.5
		if touching.call(mid):
			hi = mid
		else:
			lo = mid
	var on := at + dir * (lo - TOUCH_GAP)
	var plain := {"tool": tool, "r": JAWS_SHUT, "branch": branch, "unguarded": true}
	_run([plain.merged({"at": on - dir * 0.09, "fixed": true}),
		plain.merged({"path": func(k: float) -> Vector3: return on - dir * 0.09 * (1.0 - k), "seconds": 0.8}),
		{"call": func() -> void: _noise("click", -12.0, 0.6, to_global(_fk(_q)[3]))},   # the latch gives
		{"wait": 0.3},
		plain.merged({"path": func(k: float) -> Vector3: return on - dir * 0.18 * k, "seconds": 0.9}),
		{"spring": seconds, "effect": moved},
		{"retreat": 0.1, "free": true}])


## How far along `path` (k 0..1) the point nearest `p` is, from `from` on.
static func _nearest_k(path: Callable, p: Vector3, from: float) -> float:
	var best := from
	var least := INF
	for n in 41:
		var k := minf(1.0, from + 0.3 * n / 40.0)
		var d := p.distance_squared_to(path.call(k))
		if d < least:
			least = d
			best = k
	return best


## What the jaws hold, by kind: where its grip is on the model (a repeater by the middle of its
## handle bar, the tape by its top).
const HANDLE_AT := {"repeater": Vector3(0.0, 0.33, -0.012), "tape": Vector3(0.0, 0.03, 0.0)}   # (the model's own units)
var _grips := {}


## Where the grip of `kind` is from the base of the model as it is placed (its scene scales it: the
## repeater stands 0.65 of its model).
func _grip_at(kind: String) -> Vector3:
	if not _grips.has(kind):
		var model := (REPEATER if kind == "repeater" else MASTER_TAPE).instantiate() as Node3D
		_grips[kind] = model.transform * (HANDLE_AT[kind] as Vector3)
		model.free()
	return _grips[kind]
var _held_basis := Basis()        # what is held, in the wrist's frame (it turns with the jaws)


## Shows `kind` in the jaws, its grip between them, standing as it will when the arm is in pose
## `square`: upright and square to the robot (as it is set down), or as `stands` (as it stood where
## it was picked up).
func _hold(kind: String, square: Array = [], stands: Variant = null) -> void:
	_holding = kind
	for c in _held.get_children():
		c.queue_free()
	_held.visible = kind != ""
	if kind == "":
		return
	if square.size() >= 4:   # as it will stand (or stood: `stands`, world) with the arm in that pose
		var world: Basis = stands if stands is Basis else global_basis.orthonormalized()
		_held_basis = _rigid(_wrist_xf(square)).basis.inverse() * world
	var model := (REPEATER if kind == "repeater" else MASTER_TAPE).instantiate() as Node3D
	_held.add_child(model)
	model.position -= _grip_at(kind)   # (its grip on the jaws' grip)
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b := _relative_xf(mi as Node3D, _held) * (mi as MeshInstance3D).get_aabb()
		_held_box = b if first else _held_box.merge(b)
		first = false
	_place_held()


## The wrist's own transform (world, with the arm's scale) in pose `q`.
func _wrist_xf(q: Array) -> Transform3D:
	var model := _hinge(Vector3(_shoulder.x, _shoulder.y, 0.0), float(q[1])) * _hinge(_elbow_m, float(q[2])) \
		* _hinge(_wrist_m, float(q[3])) * _model_xf_rest_wrist
	return global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[0]))), TURRET_AT) * arm.transform * model


## What is held goes with the wrist, rigidly: its grip between the jaws, turned as the jaws turn.
func _place_held() -> void:
	if _held.visible:
		_held.global_basis = _rigid(_arm_joints[2].global_transform).basis * _held_basis


## The jaws closed onto what they hold (each where it touches its grip), from open: the angles and
## which touched.
func _held_jaws() -> Array:
	var meshes := _held.find_children("*", "MeshInstance3D", true, false)
	var q := _pose_now().slice(0, 4) + _jaws(JAWS_OPEN)
	var out := []
	var touch := []
	for i in 3:
		var r := _close_on(q, i, _open_clear(q, i, float(q[4 + i]), meshes), float(SHUT_DEG[i]), meshes)
		out.append(r[0])
		touch.append(r[1])
	return [out, touch]


# ---------------------------------------------------------------- the arm's moves, step by step

## Runs the arm's work: `steps` one after another, each waiting for the arm to get there. Out of the
## stowed fold (or swinging far round) it first lifts the arm into the tuck over the swivel, so it
## turns clear of the camera head; `stow_after` folds it away at the end, then `on_done`.
##   {at: robot-space point, tool: degrees, r: jaws, fixed}  go there (r left out: the jaws as they
##       are; fixed: the jaws keep `tool`, no tipping)
##   {pose: [turret, shoulder, elbow, wrist(, jaws)]}  go to joint angles
##   {grip: jaw angles, touch: [bool] × 3, then: Callable}  close the jaws (onto what _grasp found);
##       the click in the frame the first one that touches gets there, `then` once they are all on
##   {release: true, jaws, clear, then}  open them (to `jaws`, or open); `then` there and then, or
##       with `clear` in the frame they have come off what they held
##   {path: Callable(k) -> robot-space point, tool, r, seconds, ease, effect: Callable(grip), watch}
##       draw the jaws along a path, `effect` each frame with where the grip really is; it ends early
##       should anything in `watch` (per jaw) come within 4 mm of a jaw
##   {retreat: metres, up: bool}  draw the jaws straight back along their line (or straight up)
##   {strain: seconds}  push without moving: the motors work against something that has not given
##   {wait: seconds}  {call: Callable}  {stow: true}
func _run(steps: Array, stow_after: bool = true, on_done: Callable = Callable()) -> void:
	var plan: Array = []
	var yaw := NAN
	for s in steps:
		if (s as Dictionary).has("at"):
			yaw = float(_solve(s["at"], float(s["tool"]))[0])
			break
		if (s as Dictionary).has("pose"):
			yaw = float(s["pose"][0])
			break
	if not is_nan(yaw) and (_folded() or absf(yaw - _q[0]) > 45.0):
		if not _tucked():
			plan.append({"pose": _tuck(_q[0]), "fold": true})
		plan.append({"pose": _tuck(yaw), "fold": true})
	plan.append_array(steps)
	if stow_after:
		plan.append({"stow": true})
	if on_done.is_valid():
		plan.append({"call": on_done})
	_steps = plan
	_step = {}
	_follow = false
	_strain = 0.0


## The tuck: standing up over the swivel (lower arm upright, the rest as near straight up as the
## elbow goes), turned to `yaw`: the arm turns round in it clear of the camera head and inside the
## hull's footprint.
func _tuck(yaw: float) -> Array:
	var t1 := 90.0 - float(_rest_deg[0])
	var t2 := _into(ELBOW_RANGE, 95.0 - float(_rest_deg[1]) - t1)
	var t3 := _into(WRIST_RANGE, 90.0 - float(_rest_deg[2]) - t1 - t2)
	return [yaw, t1, t2, t3]


func _tucked() -> bool:
	var t := _tuck(_q[0])
	for i in range(1, 4):
		if absf(_q[i] - float(t[i])) > 5.0:
			return false
	return true


## `deg` as the joint with this range reaches it (the turn the other way round when that is inside
## it), or the nearer end when it falls in the joint's gap.
static func _into(limits: Vector2, deg: float) -> float:
	var a := limits.x + fposmod(deg - limits.x, 360.0)
	if a > limits.y:
		a = limits.y if a - limits.y < limits.x + 360.0 - a else limits.x
	return a


## Stowed, or on its way in or out of the fold.
func _folded() -> bool:
	for i in 4:
		if absf(_q[i] - float(STOW[i])) > 35.0:
			return false
	return true


func _is_stowed() -> bool:
	for i in 4:
		if absf(_q[i] - float(STOW[i])) > 5.0:
			return false
	return true


## Folding away: first straight back out of whatever the jaws are among (they swept through a wheel
## folding from 7 cm off it), up into the tuck, round, and down into the fold.
func _stow_plan() -> Array:
	if _is_stowed():
		return []
	var plan: Array = []
	var grip: Vector3 = _fk(_q)[3]
	if not _folded() and not _meshes_near(to_global(grip), 0.15).is_empty():
		plan.append({"retreat": 0.06})
		plan.append({"retreat": 0.15, "free": true})
	var fold := STOW.duplicate()
	fold.append_array(_held_jaws()[0] if _holding != "" else _jaws(JAWS_SHUT))
	if not _folded():
		plan.append({"pose": _tuck(_q[0]), "fold": true})
		plan.append({"pose": _tuck(float(STOW[0])), "fold": true})
	plan.append({"pose": fold, "fold": true})
	return plan


func _run_steps(delta: float) -> void:
	if not _step.is_empty():
		_step_t += delta
	for n in 16:   # steps that take no time pass in the same frame
		if _step.is_empty():
			if _steps.is_empty():
				return
			_step = _steps.pop_front()
			_step_t = 0.0
			_begin(_step)
		if not _step_done(_step):
			return
		_step = {}


func _begin(step: Dictionary) -> void:
	if step.has("stow"):
		var plan := _stow_plan()
		plan.append_array(_steps)
		_steps = plan
	elif step.has("call"):
		(step["call"] as Callable).call()
	elif step.has("at") or step.has("pose"):
		var pose: Array
		if step.has("at"):
			pose = _solve(step["at"], float(step["tool"]), step.get("r", JAWS_OPEN), not step.get("unguarded", false), not step.get("fixed", false), float(step.get("branch", 0.0)))
			if not step.has("r"):
				pose = pose.slice(0, 4) + _arm_target.slice(4)
		else:
			pose = (step["pose"] as Array).duplicate()
			if pose.size() < 7:
				pose.append_array(_arm_target.slice(pose.size()))
		if _holding == "repeater" and step.has("at"):   # (carried between the rack and the floor)
			pose[0] = _round_the_back(float(pose[0]))
		if not step.get("fold", false) and _holding == "" and _transit_hits(pose):
			# Straight there (joint by joint) the arm would pass the lens or the head: up through the
			# tuck instead, and round to it from there.
			step["pose"] = pose
			step.erase("at")
			step["fold"] = false
			_steps = [{"pose": _tuck(_q[0]), "fold": true}, {"pose": _tuck(float(pose[0])), "fold": true}, step] + _steps
			_set_target(_tuck(_q[0]) + _arm_target.slice(4))
			step["detour"] = true
		else:
			_set_target(pose)
	elif step.has("grip"):
		_gripped = false
		_clicked = false
		if str(step["grip"]) == "held":   # onto what has just been put in them
			var held := _held_jaws()
			step["grip"] = held[0]
			step["touch"] = held[1]
		_touching = (step.get("touch", [false, false, false]) as Array).duplicate()
		_grip_jaws = _jaws(step["grip"])
		_grip_open = _jaws(step.get("open", JAWS_OPEN))
		_set_jaws(_grip_jaws)
	elif step.has("release"):
		step["from"] = _arm_target.slice(4)
		var held := _gripped
		_gripped = false
		var open := _jaws(step.get("jaws", _grip_open))
		for i in 3:   # each opens from where it closed (one that went round wide opens wider still)
			open[i] = minf(float(open[i]), float(step["from"][i]) - 6.0)
		_set_jaws(open)
		if held:
			_noise("click", -18.0, 0.55, to_global(_fk(_q)[3]))
		if step.has("then") and not step.get("clear", false):
			_then(step)
	elif step.has("retreat"):
		var q := _pose_now()
		var joints := _fk(q)
		var from: Vector3 = joints[3]
		var dir := Vector3.UP if step.get("up", false) else ((joints[3] as Vector3) - (joints[2] as Vector3)).normalized() * -1.0
		var dist := float(step["retreat"])
		var branch := _branch_of(q)
		if step.get("up", false):
			dir = _lift_dir(from, _tool_of(q), dist, branch)
		if step.get("free", false):   # well clear already: the jaws may tip on their way back
			step["at"] = from + dir * dist
			step["tool"] = _tool_of(q)
			_set_target(_solve(step["at"], float(step["tool"]), _arm_target.slice(4)))
		else:   # straight back out of what the jaws were in
			step["path"] = func(k: float) -> Vector3: return from + dir * dist * k
			step["tool"] = _tool_of(q)
			step["r"] = _arm_target.slice(4)
			step["seconds"] = 0.3 + dist / 0.25
			step["branch"] = branch
			_follow = true
	elif step.has("path"):
		if not step.has("branch"):   # the elbow stays bent the way it is (the other way round, the
			step["branch"] = _branch_of(_pose_now())   # jaws swung far off the path to get there)
		_follow = true


func _step_done(step: Dictionary) -> bool:
	if step.has("stow") or step.has("call"):
		return true
	if step.has("wait"):
		return _step_t >= float(step["wait"])
	if step.has("spring"):   # something swinging on by its own spring, eased out
		var u := clampf(_step_t / maxf(float(step["spring"]), 0.01), 0.0, 1.0)
		(step["effect"] as Callable).call(1.0 - pow(1.0 - u, 3.0))
		return u >= 1.0
	if step.has("strain"):
		var seconds := float(step["strain"])
		_strain = clampf(minf(_step_t / 0.25, (seconds - _step_t) / 0.05), 0.0, 1.0)
		return _step_t >= seconds
	if step.get("detour", false):
		step.erase("detour")
		return true
	if step.has("at") or step.has("pose"):
		return _arrived(0, 7) or _step_t > 6.0
	if step.has("grip"):
		if not _clicked:   # the jaws' sound in the frame the first one that touches gets there
			for i in 3:
				if _touching[i] and absf(_q[4 + i] - float(_arm_target[4 + i])) < 0.01:
					_clicked = true
					_noise("click", -12.0, 0.75, to_global(_fk(_q)[3]))
					break
		if not (_arrived(4, 7) or _step_t > 2.0):
			return false
		_gripped = _touching.has(true)
		if step.has("then"):
			_then(step)
		return true
	if step.has("release"):
		var clear := true
		for i in 3:
			if _q[4 + i] > float(step["from"][i]) - 1.5:
				clear = false
		if step.get("clear", false) and clear and not step.get("cleared", false):
			step["cleared"] = true   # the frame the jaws have come off it
			if step.has("then"):
				_then(step)
		return (_arrived(4, 7) or _step_t > 2.0) and (clear or not step.get("clear", false))
	if step.has("path"):
		if not step.has("time"):
			step["time"] = _path_time(step)
		var seconds := float(step["time"])
		var k := clampf(_step_t / seconds, 0.0, 1.0)
		if step.has("frozen"):   # braking to a stop where it is (what the jaws hold still goes with them)
			k = float(step["frozen"])
			if _arrived(0, 4) or _step_t > float(step["frozen_at"]) + 1.5:
				return true
		elif step.has("watch") and k < 1.0 and _coming_round(step):
			step["frozen"] = k
			step["frozen_at"] = _step_t
			step["let_go"] = true   # (and what came round stops where it is: the jaws no longer move it)
		elif step.get("short", 0.0) > 0.01 and k < 1.0:   # the arm cannot follow its path further: it stops
			step["frozen"] = float(step.get("last_k", 0.0))
			step["frozen_at"] = _step_t
			k = float(step["frozen"])
		var pose := _solve((step["path"] as Callable).call(_ease(str(step.get("ease", "")), k)), float(step["tool"]), step["r"], not step.get("unguarded", false), false, float(step.get("branch", 0.0)))
		step["branch"] = solve_branch   # the elbow stays the way it started: no flip halfway along
		if solve_error > 0.01 and not step.has("frozen"):
			step["short"] = solve_error   # (checked next frame: this frame's target is the last it can reach)
			pose = _arm_target.duplicate()
		else:
			step["last_k"] = k
		_set_target(pose, true)
		if k >= 1.0 and (_arrived(0, 4) or _step_t > seconds + 1.0):
			_set_target(_arm_target)   # settles at the end with a pose's limits
			return true
	return false


## Which way the jaws can draw straight up `dist` from `at` (robot space) pointing `tool`, the elbow
## bent `branch`: straight up where the arm can; near the swivel the jaws pointing down cannot rise
## far (WRIST_RANGE), so up and out from it (lifting a repeater off the rack, the arm went the other
## way round instead, down through the rack).
func _lift_dir(at: Vector3, tool: float, dist: float, branch: float) -> Vector3:
	var out := Vector3(at.x - TURRET_AT.x, 0.0, at.z - TURRET_AT.z).normalized()
	var best := Vector3.UP
	var least := INF
	for lean: float in [0.0, 0.3, 0.6, 1.0, 1.5]:
		var dir := (Vector3.UP + out * lean).normalized()
		var worst := 0.0
		for f in [0.5, 1.0]:
			_solve(at + dir * dist * f, tool, JAWS_OPEN, true, false, branch)
			worst = maxf(worst, solve_error)
		if worst < 0.003:
			return dir
		if worst < least:   # (none all the way: the one that comes nearest)
			least = worst
			best = dir
	return best


## The turret's yaw for `yaw` (a pose's) such that what the jaws hold swings round the back to it,
## never past the camera head's side (taken off the floor and swung to the rack the short way, the
## repeater went through the hull over the lens): the nearest turn that does not pass the head.
func _round_the_back(yaw: float) -> float:
	var head_yaw := float(_in_arm_plane(head.position)[0])
	var best := yaw
	var near := INF
	for b: float in [yaw - 360.0, yaw, yaw + 360.0]:
		if b < TURRET_RANGE.x or b > TURRET_RANGE.y:
			continue
		var past := false
		for k: int in [-2, -1, 0, 1, 2]:
			var h := head_yaw + 360.0 * k
			if (h - _q[0]) * (h - b) < 0.0:   # (between where the turret is and `b`)
				past = true
		if not past and absf(b - _q[0]) < near:
			near = absf(b - _q[0])
			best = b
	return best


## Which way the elbow is bent in pose `q`: the branch of _two_link that puts the grip where `q` does.
func _branch_of(q: Array) -> float:
	var grip: Vector3 = _fk(q)[3]
	var tool := _tool_of(q)
	var best := 1.0
	var near := INF
	for b in [1.0, -1.0]:
		var p := _pose_for(grip, tool, b)
		var d := absf(float(p[1]) - float(q[1])) + absf(float(p[2]) - float(q[2]))
		if d < near:
			near = d
			best = b
	return best


func _then(step: Dictionary) -> void:
	var then: Callable = step.get("then", Callable())
	if then.is_valid():
		then.call()


## Something not carried along with the jaws (it moves against them: a cover swinging round) has
## come within 4 mm of one. What moves with the grip (a shutter's plate behind its handle) is not.
func _coming_round(step: Dictionary) -> bool:
	var wrist := _rigid(_arm_joints[2].global_transform)
	if not step.has("carried"):
		var rel := {}
		for list in step["watch"]:
			for m in list:
				if is_instance_valid(m):
					rel[m] = wrist.affine_inverse() * _rigid((m as Node3D).global_transform)
		step["carried"] = rel
		return false
	var q := _pose_now()
	var last: Dictionary = step.get("last", {})
	var ahead := {}   # where each is going: two frames on at the pace it moved this last one
	for list in step["watch"]:
		for m in list:
			if is_instance_valid(m) and not ahead.has(m):
				var now := (m as Node3D).global_transform
				var moved: Transform3D = now * (last[m] as Transform3D).affine_inverse() if last.has(m) else Transform3D()
				ahead[m] = moved * moved * now
				last[m] = now
	step["last"] = last
	for i in 3:
		var near: Array = []
		for m in step["watch"][i]:
			if not is_instance_valid(m):
				continue
			var was: Transform3D = step["carried"].get(m, Transform3D())
			var now := wrist.affine_inverse() * _rigid((m as Node3D).global_transform)
			var turned := rad_to_deg(acos(clampf((was.basis.inverse() * now.basis).get_rotation_quaternion().w, -1.0, 1.0)) * 2.0)
			if was.origin.distance_to(now.origin) > 0.01 or turned > 5.0:
				near.append(m)
		if not near.is_empty() and (_touches(i, _jaw_xf(q, i), near, {}, true) or _touches(i, _jaw_xf(q, i), near, ahead, true)):
			return true
	return false


## Moving joint by joint from where the arm is to `pose`, would it pass the lens's space, the camera
## head or the hull on the way?
func _transit_hits(pose: Array) -> bool:
	if _tucked():
		return false
	# Against what it starts and ends at (closing on a case, the jaws are in its box at both ends:
	# that is not passing anything, and it went up through the tuck and back down for 6 cm).
	var now := _pose_now().slice(0, 4)
	_pose_cost(now, _fk(now)[3])
	var ends := _penalty
	_pose_cost(pose.slice(0, 4), _fk(pose)[3])
	ends = maxf(ends, _penalty)
	for f in [0.2, 0.4, 0.55, 0.7, 0.85, 0.95]:
		var q: Array = []
		for i in 4:
			q.append(lerpf(_q[i], float(pose[i]), f))
		_pose_cost(q, _fk(q)[3])
		if _penalty > ends + 0.0001:
			return true
	return false


## How a path is drawn over its time (u 0..1 -> k 0..1): eased in and out; "give": a seized valve
## letting go, a jolt through the first few degrees, a catch, then the rest of the turn.
static func _ease(kind: String, u: float) -> float:
	if kind == "give":
		const JOLT := 0.06
		if u < 0.1:
			return JOLT * sin(u / 0.1 * PI * 0.5)
		return JOLT + (1.0 - JOLT) * (0.5 - 0.5 * cos(PI * (u - 0.1) / 0.9))
	return 0.5 - 0.5 * cos(PI * u)


## How long drawing the jaws along a path takes: as asked, or longer where some joint would have to
## turn or speed up faster than it comfortably can along the eased draw (sampled in time); a joint
## that could not keep up lagged behind the others and the jaws left the path (the fist going in
## straight to a handwheel's spokes swung 1 cm into them). A "give" keeps its jolt: there the jaws
## push what gives, which moves only as far as they really push it.
func _path_time(step: Dictionary) -> float:
	var path := step["path"] as Callable
	var kind := str(step.get("ease", ""))
	var only := float(step.get("branch", 0.0))
	const N := 24
	var poses: Array = []
	for n in N + 1:
		var pose := _solve(path.call(_ease(kind, float(n) / N)), float(step["tool"]), step["r"], not step.get("unguarded", false), false, only)
		only = solve_branch
		poses.append(pose)
	var asked := float(step["seconds"])
	var seconds := asked
	var h := 1.0 / N
	for n in range(1, N):
		for i in 4:
			var a := float(poses[n - 1][i])
			var b := float(poses[n][i])
			var c := float(poses[n + 1][i])
			seconds = maxf(seconds, absf(c - a) / (2.0 * h) / (0.6 * float(JOINT_SPEED[i])))   # degrees per unit of time
			if kind != "give":
				seconds = maxf(seconds, sqrt(absf(c - 2.0 * b + a) / (h * h) / (0.6 * float(JOINT_ACCEL[i]))))
	return minf(seconds, maxf(asked * 4.0, 4.0))


## A path's effect, with where the grip really is this frame (the thing moves with the jaws).
func _step_effects() -> void:
	if _step.has("path") and _step.has("effect") and not _step.get("let_go", false):
		(_step["effect"] as Callable).call(_fk(_q)[3])


# ---------------------------------------------------------------- joints

## Sets where the joints go. A pose is one movement: each joint's speed and acceleration are scaled
## so they all set off and arrive together, and a joint already moving keeps enough to stop on the
## mark. `follow`: the target moves every frame (the jaws on a rim), tracked at the full limits.
func _set_target(pose: Array, follow: bool = false) -> void:
	var goal := pose.duplicate()
	_follow = follow
	if not follow:
		for group in [[0, 1, 2, 3], [4, 5, 6]]:
			var times := {}
			var longest := 0.0
			for i in group:
				var dist := absf(float(goal[i]) - _q[i])
				var v: float = JOINT_SPEED[i]
				var a: float = JOINT_ACCEL[i]
				times[i] = dist / v + v / a if dist >= v * v / a else 2.0 * sqrt(dist / a)
				longest = maxf(longest, float(times[i]))
			for i in group:
				var k := float(times[i]) / longest if longest > 0.0 else 1.0
				_vlim[i] = float(JOINT_SPEED[i]) * maxf(k, 0.05)
				_alim[i] = float(JOINT_ACCEL[i]) * maxf(k * k, 0.15)
				var e := float(goal[i]) - _q[i]
				if absf(_qd[i]) > 1.0:   # moving: enough to stop in time (or at once, going the wrong way)
					var need := _qd[i] * _qd[i] / (2.0 * maxf(absf(e), 0.5)) if signf(e) == signf(_qd[i]) else INF
					_alim[i] = minf(float(JOINT_ACCEL[i]), maxf(_alim[i], need))
	_arm_target = goal


func _set_jaws(angles: Array) -> void:
	var pose := _arm_target.slice(0, 4)
	pose.append_array(angles)
	var follow := _follow
	_set_target(pose, false)
	_follow = follow


## Trapezoidal moves: each joint speeds up at its acceleration, cruises at its top speed and brakes
## onto the mark, so the jaws never jump from one speed to another between frames. Following a target
## that moves every frame it runs at the target's own speed plus a spring onto it (the time-optimal
## brake hunted round a moving mark). No joint turns past its stops.
func _drive_arm(delta: float) -> void:
	if delta <= 0.0:
		return
	for i in 7:
		var goal := float(_arm_target[i])
		var e := goal - _q[i]
		var amax := _alim[i]
		var want := 0.0
		if _follow:
			var vmax := float(JOINT_SPEED[i]) * FOLLOW_GAIN
			amax = float(JOINT_ACCEL[i]) * FOLLOW_GAIN
			want = clampf((goal - _t_prev[i]) / delta + e * FOLLOW_K, -vmax, vmax)
		else:
			var stop := amax * delta * (sqrt(0.25 + 2.0 * absf(e) / (amax * delta * delta)) - 0.5)   # still stops on the mark
			want = signf(e) * minf(_vlim[i], stop)
		_t_prev[i] = goal
		var stops := _stops(i)   # and never into a stop: slowed in time, not stopped dead by it
		var room := (stops.y - _q[i]) if want > 0.0 else (_q[i] - stops.x)
		want = signf(want) * minf(absf(want), sqrt(2.0 * amax * maxf(room, 0.0)))
		var v := move_toward(_qd[i], want, amax * delta)
		var arriving := signf(goal - (_q[i] + v * delta)) != signf(e)   # this frame's step would pass the mark
		if not _follow and (absf(e) < 0.02 or arriving) and absf(v) <= amax * delta * 1.5:
			_q[i] = goal
			_qd[i] = 0.0
			continue
		_qd[i] = v
		_q[i] += v * delta
		if i >= 4 and e > 0.0 and _q[i] > goal:   # jaws closing stop on what they close on
			_q[i] = goal
			_qd[i] = 0.0
		if _q[i] < stops.x or _q[i] > stops.y:
			_q[i] = clampf(_q[i], stops.x, stops.y)
			_qd[i] = 0.0


func _stops(i: int) -> Vector2:
	match i:
		0:
			return TURRET_RANGE
		1:
			return _sh_range
		2:
			return ELBOW_RANGE
		3:
			return WRIST_RANGE
	return Vector2(-60.0, 60.0)


func _arrived(from: int, to: int) -> bool:
	for i in range(from, to):
		if absf(float(_arm_target[i]) - _q[i]) > 0.3 or absf(_qd[i]) > 3.0:
			return false
	return true


func _apply_pose() -> void:
	_turret.rotation.y = deg_to_rad(_q[0])
	for i in 6:
		Console.drive_joint(_arm_joints[i], _q[i + 1], 1.0, 1000.0)


# ---------------------------------------------------------------- solving a pose

## Joint angles that put the grip at `at` (robot space), the jaws pointing `tool` degrees in the
## arm's plane (180 straight out, 270 straight down) and `jaws` as in JAWS_OPEN / JAWS_SHUT / angles:
## turret yaw, shoulder, elbow, wrist, the three jaws. Of the two ways to bend the elbow, the one that
## keeps the arm off the deck, out of the hull, the camera head, its lens's space and walls, and what
## it holds out of the robot; where neither is clean at `tool` (`search`), the jaws tip a little
## (TOOL_TRIES) until one is. `solve_clean`: the pose found touches none of those.
func _solve(at: Vector3, tool: float, jaws: Variant = JAWS_OPEN, guard: bool = true, search: bool = true, only: float = 0.0) -> Array:
	if guard:
		var asked := at
		at = _guard(at)
		guard_shift = asked.distance_to(at)
	var plane := _in_arm_plane(at)
	var g: Vector2 = plane[1]
	var best: Array = []
	var best_cost := INF
	var best_penalty := INF
	solve_tool = tool
	for off in (TOOL_TRIES if search else [0.0]):
		var t := tool + float(off)
		var w := g - float(_links[2]) * Vector2(cos(deg_to_rad(t)), sin(deg_to_rad(t)))
		for branch in ([only] if only != 0.0 else [1.0, -1.0]):
			var pose: Array = [plane[0]]
			pose.append_array(_two_link(w, t, branch))
			var cost := _pose_cost(pose, at) + absf(float(off)) * 0.004
			var penalty := _penalty
			for i in 4:   # and stays near the pose it is in (no flipping between solutions)
				cost += absf(float(pose[i]) - _q[i]) * 0.001
			if cost < best_cost:
				best_cost = cost
				best_penalty = penalty
				best = pose
				solve_tool = t
				solve_branch = branch
		if best_cost < 0.25 and best_penalty <= 0.0001:
			break
	if best_penalty > 0.0001 and search and not _falling_short:
		# No clean pose reaches it (too far, or only past the lens or the head): the jaws go as far
		# towards it as they cleanly can, along the line from the shoulder.
		_falling_short = true
		var pin := TURRET_AT + Vector3(0.0, PIVOT_H, 0.0)
		for f in [0.9, 0.8, 0.7, 0.6, 0.5]:
			var short := _solve(pin + (at - pin) * f, tool, jaws, false, true, only)
			if solve_clean:
				_falling_short = false
				solve_error = (_fk(short)[3] as Vector3).distance_to(at)
				solve_clean = false   # (it is short of the target)
				return short
		_falling_short = false
	solve_error = (_fk(best)[3] as Vector3).distance_to(at)
	solve_clean = best_penalty <= 0.0001 and solve_error < 0.01
	_last_pose = best.duplicate()
	best.append_array(_jaws(jaws))
	return best


## The arm's joints (turret, shoulder, elbow, wrist) that put the grip at `at` pointing `tool`, the
## elbow bent `branch`, with nothing weighed (a pose already chosen, followed a little further).
func _pose_for(at: Vector3, tool: float, branch: float) -> Array:
	var plane := _in_arm_plane(at)
	var w: Vector2 = plane[1] - float(_links[2]) * Vector2(cos(deg_to_rad(tool)), sin(deg_to_rad(tool)))
	var pose: Array = [plane[0]]
	pose.append_array(_two_link(w, tool, branch))
	return pose


## The turret's yaw towards `at` (robot space) and where the grip must be in the arm's plane (model).
func _in_arm_plane(at: Vector3) -> Array:
	var flat := Vector2(at.x - TURRET_AT.x, at.z - TURRET_AT.z)
	var side := -_grip_m.z * ARM_SCALE   # the grip stands this far off the arm's plane
	var d := sqrt(maxf(flat.length_squared() - side * side, 0.0))
	var yaw := rad_to_deg(atan2(flat.x, flat.y) - atan2(side, -d))
	yaw = _q[0] + wrapf(yaw - _q[0], -180.0, 180.0)
	if yaw > TURRET_RANGE.y or yaw < TURRET_RANGE.x:   # its cable: no more than a turn and a bit
		yaw -= 360.0 * signf(yaw)
	return [yaw, Vector2(_shoulder.x - d / ARM_SCALE, _shoulder.y + (at.y - TURRET_AT.y - PIVOT_H) / ARM_SCALE)]


## The grip can be put exactly at `at` (robot space) with `tool` or a tip of it, the elbow over the deck.
func _reachable(at: Vector3, tool: float) -> bool:
	var plane := _in_arm_plane(at)
	for off in TOOL_TRIES:
		var t := tool + float(off)
		var w: Vector2 = plane[1] - float(_links[2]) * Vector2(cos(deg_to_rad(t)), sin(deg_to_rad(t)))
		for branch in [1.0, -1.0]:
			var pose: Array = [plane[0]]
			pose.append_array(_two_link(w, t, branch))
			var joints := _fk(pose)
			if (joints[3] as Vector3).distance_to(at) < 0.004 and (joints[1] as Vector3).y > DECK_Y + 0.08:
				return true
	return false


## How much nearer the robot has to drive for the jaws to reach every one of `points` (robot space)
## in one go (_reach_all); 0 when they all are in reach already (or nearer would not help).
func _shortfall(points: Array, tool: float) -> float:
	for n in 26:
		var shifted: Array = []
		for p in points:
			shifted.append((p as Vector3) + Vector3(0, 0, n * 0.02))
		if not _reach_all(shifted, tool).is_empty():
			return n * 0.02 + (0.06 if n > 0 else 0.0)   # and a little more: not at full stretch
	return 0.0


## The tool angle (`tool`, or tipped as _solve tips it) and the elbow's bend at which the jaws reach
## every point of a move (robot space) exactly and cleanly from here: they keep their angle on what
## they hold and the elbow never flips halfway (the arm could not follow a path past where its
## elbow straightened out, and the jaws went through what they held). [] if there is none.
func _reach_all(points: Array, tool: float) -> Array:
	for off in TOOL_TRIES:
		var t := tool + float(off)
		for branch in [1.0, -1.0]:
			var all := true
			for p in points:
				_solve(p, t, JAWS_OPEN, true, false, branch)
				if solve_error > 0.004 or not solve_clean or (_fk(_last_pose)[1] as Vector3).y < DECK_Y + 0.08:
					all = false
					break
			if all:
				return [t, branch]
	return []


## The tool angle a move keeps (_reach_all), or `tool` when nothing reaches it all from here.
func _tool_for(points: Array, tool: float) -> float:
	var how := _reach_all(points, tool)
	return tool if how.is_empty() else float(how[0])


## Shoulder, elbow and wrist that put the wrist's pin at `w` (arm plane, model units), the elbow up
## (`branch` 1) or down (−1). A shoulder that would have to lean past its plates' limit stops there
## and the upper arm points at `w` as best it can.
func _two_link(w: Vector2, tool: float, branch: float) -> Array:
	var l1 := float(_links[0])
	var l2 := float(_links[1])
	var d := w - _shoulder
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.001)
	var a1 := atan2(d.y, d.x) - branch * acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var t1 := wrapf(rad_to_deg(a1) - float(_rest_deg[0]), -180.0, 180.0)
	if t1 < _sh_range.x or t1 > _sh_range.y:
		t1 = clampf(t1, _sh_range.x, _sh_range.y)
		a1 = deg_to_rad(t1 + float(_rest_deg[0]))
	var elbow := _shoulder + l1 * Vector2(cos(a1), sin(a1))
	var a2 := atan2(w.y - elbow.y, w.x - elbow.x)
	var t2 := _into(ELBOW_RANGE, rad_to_deg(a2) - float(_rest_deg[1]) - t1)
	var t3 := clampf(_into(WRIST_RANGE, tool - float(_rest_deg[2]) - t1 - t2), WRIST_RANGE.x, _wrist_max(t2))
	return [t1, t2, t3]


## How far the wrist may bend the jaws back with the elbow folded this far (folded right in, the
## jaws reach the lower arm; measured on the model, 2 mm voxels).
static func _wrist_max(elbow: float) -> float:
	if elbow <= -13.0:
		return WRIST_RANGE.y
	if elbow <= -7.0:
		return lerpf(WRIST_RANGE.y, 63.0, inverse_lerp(-13.0, -7.0, elbow))
	return lerpf(63.0, 49.0, inverse_lerp(-7.0, 0.0, elbow))


## How bad a pose is: the grip short of the target, the elbow under 8 cm over the deck; and, what
## no pose may do (`_penalty`, heavily weighted): any part of the arm in the hull, in the camera head
## or nearer its lens than LENS_CLEAR (the head and its lens wherever the pan-tilt head can take them:
## it turns to frame the work after the pose is chosen), the elbow or wrist in a wall, and what the
## jaws hold in the hull, the head or across the arm.
var _penalty: float = 0.0
func _pose_cost(q: Array, at: Vector3) -> float:
	var joints := _fk(q)
	var cost := (joints[3] as Vector3).distance_to(at) * 200.0
	cost += maxf(0.0, DECK_Y + 0.08 - (joints[1] as Vector3).y) * 100.0
	var penalty := 0.0
	var pts := _arm_points(q)
	var view := _head_views(joints[3])   # the head as it will be, framing the jaws (and a little either way)
	for p in pts:
		if p.distance_to(head.position) < 0.36:
			var near := INF
			for xf: Transform3D in view:
				near = minf(near, p.distance_to(xf * camera.position))
			penalty += maxf(0.0, LENS_CLEAR + 0.006 - near) * 50.0   # (6 mm for the points' 2 cm spacing)
			for xf: Transform3D in view:
				if _head_box.grow(0.015).has_point(xf.affine_inverse() * p):
					penalty += 0.5
					break
		if p.y < DECK_Y + 0.008 and absf(p.x) < 0.26 and absf(p.z) < 0.32:
			penalty += (DECK_Y + 0.008 - p.y) * 100.0 + 0.05
		if _cargo.visible and CARGO_CASE.grow(0.01).has_point(_cargo.transform.affine_inverse() * p):
			penalty += 0.3   # (the repeater riding on the rack: the arm keeps out of its case)
		if _rack.visible and RACK_PLATE.grow(0.01).has_point(p):
			penalty += 0.3
	if _held.visible and _holding != "":
		penalty += _held_penalty(q, pts)
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var query := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.06
		query.shape = ball
		query.exclude = [get_rid()]
		for p in [joints[1], (joints[1] + joints[2]) * 0.5, joints[2]]:
			query.transform = Transform3D(Basis(), to_global(p))
			if not space.intersect_shape(query, 1).is_empty():
				penalty += 2.0
	_penalty = penalty
	return cost + penalty * 200.0   # (it rather falls short: 1 cm into the lens's space weighs as 50 cm short)


## The camera head's poses (robot space) while the arm works at `at` (robot space): turned to frame
## it as _process turns it, and a little either way of that (it eases there, and follows the jaws).
func _head_views(at: Vector3) -> Array:
	var cam := head.position + camera.position
	var pan := clampf(atan2(-at.x, -at.z) * 0.85, -0.7, 0.7)
	var tilt := clampf(atan2(at.y - cam.y, Vector2(at.x, at.z).length()), deg_to_rad(-25.0), deg_to_rad(35.0))
	var out := []
	for dp in [-0.15, 0.0, 0.15]:
		for dt in [-0.14, 0.0, 0.14]:
			out.append(Transform3D(Basis.from_euler(Vector3(clampf(tilt + dt, deg_to_rad(-25.0), deg_to_rad(35.0)), clampf(pan + dp, -0.7, 0.7), 0.0)), head.position))
	return out


## What the jaws hold, in pose `q`: its box in the hull or the camera head, or the arm (but the
## jaws round its grip) in its box.
func _held_penalty(q: Array, pts: PackedVector3Array) -> float:
	var held := _rigid(_wrist_xf(q)) * Transform3D(_held_basis, _held.position * ARM_SCALE)
	var box := _held_box
	var penalty := 0.0
	for c in 8:
		var corner := to_local(held * (box.position + box.size * Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1)))
		if corner.y < DECK_Y + 0.01 and absf(corner.x) < 0.27 and absf(corner.z) < 0.33:
			penalty += 0.5
		if _rack.visible and RACK_PLATE.grow(0.01).has_point(corner):
			penalty += 0.5
		for xf in _head_poses:
			if _head_box.grow(0.02).has_point(xf * corner):
				penalty += 0.5
				break
	var inv := held.affine_inverse() * global_transform
	var n0: int = (_pts[0] as PackedVector3Array).size()
	var n1: int = (_pts[1] as PackedVector3Array).size()
	for k in n0 + n1:   # the lower and upper arm (the wrist and jaws are round its grip)
		if box.grow(0.01).has_point(inv * pts[k]):
			penalty += 0.2
	return penalty


## Where the shoulder's pin, the elbow, the wrist and the grip are (robot space) in a pose.
func _fk(q: Array) -> Array:
	var r1 := Basis(Vector3.BACK, deg_to_rad(float(q[1])))
	var r12 := Basis(Vector3.BACK, deg_to_rad(float(q[1]) + float(q[2])))
	var r123 := Basis(Vector3.BACK, deg_to_rad(float(q[1]) + float(q[2]) + float(q[3])))
	var sh := Vector3(_shoulder.x, _shoulder.y, 0.0)
	var el := sh + r1 * (_elbow_m - sh)
	var wr := el + r12 * (_wrist_m - _elbow_m)
	var gp := wr + r123 * (_grip_m - _wrist_m)
	var yaw := Basis(Vector3.UP, deg_to_rad(float(q[0])))
	return [_to_robot(yaw, sh), _to_robot(yaw, el), _to_robot(yaw, wr), _to_robot(yaw, gp)]


## The arm's sample points in a pose (robot space).
func _arm_points(q: Array) -> PackedVector3Array:
	var r1 := Basis(Vector3.BACK, deg_to_rad(float(q[1])))
	var r12 := Basis(Vector3.BACK, deg_to_rad(float(q[1]) + float(q[2])))
	var r123 := Basis(Vector3.BACK, deg_to_rad(float(q[1]) + float(q[2]) + float(q[3])))
	var sh := Vector3(_shoulder.x, _shoulder.y, 0.0)
	var el := sh + r1 * (_elbow_m - sh)
	var wr := el + r12 * (_wrist_m - _elbow_m)
	var yaw := Basis(Vector3.UP, deg_to_rad(float(q[0])))
	var out := PackedVector3Array()
	for p: Vector3 in (_pts[0] as PackedVector3Array):
		out.append(_to_robot(yaw, sh + r1 * p))
	for p: Vector3 in (_pts[1] as PackedVector3Array):
		out.append(_to_robot(yaw, el + r12 * p))
	for p: Vector3 in (_pts[2] as PackedVector3Array):
		out.append(_to_robot(yaw, wr + r123 * p))
	return out


func _to_robot(yaw: Basis, m: Vector3) -> Vector3:
	return TURRET_AT + yaw * Vector3(-m.z * ARM_SCALE, PIVOT_H + (m.y - _shoulder.y) * ARM_SCALE, (m.x - _shoulder.x) * ARM_SCALE)


## Keeps the jaws out of things (Allan: the arm must not pass through anything): nothing is aimed
## into the robot's own hull or camera head; a ball the size of the closed jaws swept from the
## shoulder out to the point stops short where it would touch a wall, a panel or a pipe; and the
## jaws stay 4 cm over the floor.
func _guard(at: Vector3) -> Vector3:
	if absf(at.x) < 0.14 and at.z > -0.24 and at.z < 0.1 and at.y < 0.74:
		at.x = 0.14   # the camera head's column: keep to its right
	if absf(at.x) < 0.29 and absf(at.z) < 0.35 and at.y < DECK_Y + 0.08:
		at.y = DECK_Y + 0.08   # the hull
	if not is_inside_tree():
		return at
	var space := get_world_3d().direct_space_state
	var from := to_global(TURRET_AT + Vector3(0, PIVOT_H + 0.12, 0))
	var to := to_global(at)
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.035
	query.shape = ball
	query.transform = Transform3D(Basis(), from)
	query.motion = to - from
	query.exclude = [get_rid()]
	var safe := space.cast_motion(query)
	if safe.size() == 2 and float(safe[0]) < 1.0 and float(safe[0]) > 0.0:
		at = to_local(from + (to - from) * float(safe[0]))
	var down := PhysicsRayQueryParameters3D.create(to_global(at) + Vector3.UP * 0.3, to_global(at) + Vector3.DOWN * 1.0)
	down.exclude = [get_rid()]
	var floor_hit := space.intersect_ray(down)
	if not floor_hit.is_empty():
		at.y = maxf(at.y, to_local(floor_hit["position"]).y + 0.04)
	return at


# ---------------------------------------------------------------- driving

## Works a fixture with the jaws (Allan: you must see the arm do it): drives up and turns to face
## `at` (world space) until it is within the arm's reach, then runs `then`. The player's driving is
## ignored meanwhile; it gives up after 6 s or when something blocks the way. `stand_off`: how far
## from the swivel it stops (horizontally).
func approach(at: Vector3, then: Callable, stand_off: float = REACH * 0.84) -> void:
	_approach = {"at": at, "then": then, "t": 0.0, "still": 0.0, "reach": stand_off}


## The thing worked sits this far right of straight ahead of the swivel when the robot stops: the arm
## (on the right) comes in from the side of the picture, its upper arm a hand's breadth clear of the
## lens instead of across it.
const WORK_BEARING := 0.4   # radians


## Easing into it: it turns and rolls only as fast as it can still stop on the spot.
func _drive_up(delta: float) -> void:
	var a := _approach
	a["t"] = float(a["t"]) + delta
	var local := to_local(a["at"]) - TURRET_AT
	var yaw_err := atan2(-local.x, -local.z) + WORK_BEARING
	var gap := Vector2(local.x, local.z).length() - float(a["reach"])
	var settled := absf(_speed) < 0.03 and absf(_yaw_rate) < 0.05
	if settled and ((gap <= 0.0 and absf(yaw_err) < 0.1) or float(a["t"]) > 6.0 or float(a["still"]) > 0.5):
		_drive = 0.0
		_turn = 0.0
		_speed = 0.0
		_yaw_rate = 0.0
		velocity = Vector3.ZERO
		_approach = {}
		(a["then"] as Callable).call()
		return
	var want_turn := signf(yaw_err) * minf(0.7 * TURN, minf(2.0 * absf(yaw_err) * TURN, sqrt(2.0 * YAW_ACCEL * absf(yaw_err)) * 0.9))
	_yaw_rate = move_toward(_yaw_rate, want_turn, YAW_ACCEL * delta)
	rotate_y(_yaw_rate * delta)
	_turn = -_yaw_rate / TURN
	var want := 0.0
	if gap > 0.0 and absf(yaw_err) < 0.5:
		want = minf(0.45 * SPEED, sqrt(2.0 * BRAKE * gap) * 0.9)
	_speed = move_toward(_speed, want, (ACCEL if want > _speed else BRAKE) * delta)
	_drive = _speed / SPEED
	var before := global_position
	_roll()
	var moved := before.distance_to(global_position) > absf(_speed) * delta * 0.3 or want == 0.0
	a["still"] = 0.0 if moved else float(a["still"]) + delta


## Moves at `_speed` along its heading; against a wall it stalls (it keeps only what it really made),
## and the knock goes through it (_bump).
func _roll() -> void:
	var fwd := -global_transform.basis.z
	velocity = fwd * _speed
	velocity.y = -2.0
	move_and_slide()
	var walled := is_on_wall()
	if walled:
		var made := get_real_velocity().dot(fwd)
		if absf(made) < absf(_speed):
			if not _was_on_wall and absf(_speed) - absf(made) > 0.12:
				_bump(absf(_speed) - absf(made), signf(_speed))
			_speed = made
	_was_on_wall = walled


## Running into a wall at `lost` m/s (`dir` 1 going forward): the hull stops dead but what rides on it
## does not. The camera head nods into the knock and the arm swings on its joints, both caught by
## their motors; the hull knocks, louder the harder it hit.
func _bump(lost: float, dir: float) -> void:
	_head_v.y -= dir * lost * 1.6
	_head_v.x += (randf() - 0.5) * lost * 0.6
	_qd[0] += (randf() - 0.5) * lost * 40.0
	_qd[1] -= dir * lost * 30.0
	_qd[2] += dir * lost * 20.0
	_noise("thunk", linear_to_db(clampf(lost / 1.2, 0.15, 1.0)) - 4.0, 0.65 + randf() * 0.1, global_position + (-global_transform.basis.z * dir * 0.3) + Vector3(0, 0.2, 0))


## Queues a command; it takes effect after `latency` seconds.
func command(drive: float, turn: float, latency: float) -> void:
	_queue.append({"t": Time.get_ticks_msec() / 1000.0 + latency, "drive": drive, "turn": turn})


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while not _queue.is_empty() and float(_queue[0]["t"]) <= now:
		var c: Dictionary = _queue.pop_front()
		_drive = c["drive"]
		_turn = c["turn"]
	if carried:
		velocity = Vector3.ZERO
		_speed = 0.0
		_yaw_rate = 0.0
		return
	if not _approach.is_empty():
		_queue.clear()
		_drive_up(delta)
		return
	if returning and _follow_trail(delta):
		return
	var local := tunnel.to_local(global_position) if tunnel else global_position
	var in_water := local.x > TunnelSet.WATER_X and local.z < -38.0 and local.y > -1.0
	if tunnel is TunnelSet and (tunnel as TunnelSet).line_k:
		in_water = in_water or (tunnel as TunnelSet).line_k.in_water(local)
	var want := _drive * SPEED * (0.15 if in_water else 1.0)
	var speeding_up := absf(want) > absf(_speed) and (signf(want) == signf(_speed) or absf(_speed) < 0.01)
	_speed = move_toward(_speed, want, (ACCEL if speeding_up else BRAKE) * delta)
	_yaw_rate = move_toward(_yaw_rate, -_turn * TURN, YAW_ACCEL * delta)
	rotate_y(_yaw_rate * delta)
	_roll()
	if absf(_speed) > 0.01 and (_trail.is_empty() or _trail[_trail.size() - 1].distance_to(global_position) > 0.5):
		_trail.append(global_position)


func stop() -> void:
	_queue.clear()
	_drive = 0.0
	_turn = 0.0


func is_moving() -> bool:
	return absf(_drive) > 0.01 or absf(_turn) > 0.01 or returning or absf(_speed) > 0.01 or absf(_yaw_rate) > 0.01


func start_return() -> void:
	stop()
	returning = true
	_stuck = 0.0
	_unstick = 0.0


## The operator takes the levers back (R again, or driving): it stops where it is.
func cancel_return() -> void:
	returning = false
	_stuck = 0.0
	_unstick = 0.0
	stop()


## Backs up along its trail: its tail swings round to the next point and it reverses onto it, easing
## off into the last one. False when the trail is done (it drives as usual from then on).
func _follow_trail(delta: float) -> bool:
	while not _trail.is_empty():
		var to := _trail[_trail.size() - 1] - global_position
		to.y = 0.0
		if to.length() >= 0.3:
			break
		_trail.remove_at(_trail.size() - 1)
	if _trail.is_empty():
		returning = false
		return false
	var to := _trail[_trail.size() - 1] - global_position
	to.y = 0.0
	var err := global_transform.basis.z.signed_angle_to(to, Vector3.UP)
	_yaw_rate = move_toward(_yaw_rate, clampf(err * 2.5, -0.8 * TURN, 0.8 * TURN), YAW_ACCEL * delta)
	rotate_y(_yaw_rate * delta)
	var want := -SPEED * clampf(cos(err) * 2.0 - 1.0, 0.0, 1.0)   # reverses once its tail is round
	if _trail.size() == 1:
		want *= clampf(to.length() / 0.8, 0.25, 1.0)
	if _unstick > 0.0:
		# Stuck: pull forward a little (off what it caught on), then try again.
		_unstick -= delta
		want = 0.35 * SPEED
	_speed = move_toward(_speed, want, (ACCEL if absf(want) > absf(_speed) else BRAKE) * delta)
	var before := global_position
	_roll()
	# No headway while it means to move: after 1.2 s it backs off 0.5 s and, if that fails too, gives
	# up the point it cannot reach for the next one (the lift's centre is always the last).
	var made := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if _unstick <= 0.0 and absf(want) > 0.2 and made < absf(want) * delta * 0.25:
		_stuck += delta
		if _stuck > 1.2:
			_stuck = 0.0
			_unstick = 0.5
			if _trail.size() > 1:
				_trail.remove_at(_trail.size() - 1)
	elif made > 0.0:
		_stuck = maxf(0.0, _stuck - delta)
	return true


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	# The camera head pans slightly into turns, like a pan-tilt unit tracking; on the dock it scans.
	var target := -_turn * 0.35
	# Folding the arm in or out over the deck behind it, the head looks straight ahead (tipped or
	# turned it would meet the arm).
	var folding: bool = _step.get("fold", false)
	var look := Vector3.INF if folding else aim
	var share := 0.35   # partly: the arm comes in from the right
	if not _folded() and not folding:
		# The arm out (at work, or held out there): the head frames the jaws and what they work (the
		# operator sees it done), the jaws themselves when the two would not fit in the picture (a
		# shutter lifted high).
		var grip := to_global(_fk(_q)[3])
		look = grip
		if aim.is_finite():
			var from := camera.global_position
			for n in 5:
				look = aim.lerp(grip, 0.6 + n * 0.1)
				if (look - from).angle_to(grip - from) < deg_to_rad(22.0):
					break
		share = 0.85
	if look.is_finite():   # the pan-tilt head turns towards what is being worked, to frame it
		var to_look := to_local(look)
		var pan_max := 0.6 if _folded() else 0.7
		target = clampf(atan2(-to_look.x, -to_look.z) * share, -pan_max, pan_max)
	if idle_scan:
		_scan_t += delta
		target = sin(_scan_t * 0.35) * 0.5 * clampf(sin(_scan_t * 0.11) * 2.0, 0.0, 1.0)
	var tilt := 0.0
	if look.is_finite():
		# With the arm folded behind it the head looks up less: tipped far back its top would meet it.
		var up := 18.0 if _folded() else 35.0
		var to := look - camera.global_position
		tilt = clampf(atan2(to.y, Vector2(to.x, to.z).length()), deg_to_rad(-25.0), deg_to_rad(up))
	_turn_head(Vector2(target, tilt), delta)
	_auto_iris(delta)
	_drive_arm(delta)
	_run_steps(delta)
	_apply_pose()
	_step_effects()
	_place_held()
	_light_arm()
	_motor_sound()
	_turn_wheels()
	var stowed := _is_stowed()
	if _arm_shape.disabled == stowed:
		_arm_shape.set_deferred("disabled", not stowed)
	if not _cargo_busy and not is_working():
		# The next one comes up onto the rack (from the load, which nothing shows: see docs) while the
		# robot drives, out of its camera's sight: one set down and taken back up where it stands goes
		# back onto the rack itself, and none turns up on it the moment one has been taken off.
		var carry := _carried() > 0 and _rack_fitted()
		if carry != _cargo.visible and (not carry or not _cargo_shown or is_moving()):
			_cargo.visible = carry
		_cargo_shown = _cargo_shown or carry
	_show_rack()


## How many repeaters the robot carries (the Simulation's count).
func _carried() -> int:
	return Sim.sim.repeaters_left if Sim.sim != null else 0


## The pan-tilt head's motors: it speeds up and slows down onto where it should look (pan, tilt in
## radians), never from still to full speed in a frame (it jumped 20 px in the feed when what it
## looked at changed), and settles without overshooting.
func _turn_head(want: Vector2, delta: float) -> void:
	if delta <= 0.0:
		return
	var at := Vector2(head.rotation.y, head.rotation.x)
	# Its limit switch trips ahead of the arm: where the head would stop from the speed it has (and a
	# little more), it must not touch it, or it brakes now (stopped dead on touching, it jerked).
	var coast := Vector2(_head_v.x * absf(_head_v.x) / (2.0 * HEAD_ACCEL.x), _head_v.y * absf(_head_v.y) / (2.0 * HEAD_ACCEL.y))
	if _head_v.length() > 0.02 and _head_meets_arm(at.x + coast.x * 1.3 + _head_v.x * delta * 2.0, at.y + coast.y * 1.3 + _head_v.y * delta * 2.0) \
			and not _head_meets_arm(at.x, at.y):
		want = at
	for k in 2:
		var e := want[k] - at[k]
		var speed := minf(HEAD_GAIN * absf(e), sqrt(2.0 * HEAD_ACCEL[k] * absf(e)) * 0.9)
		_head_v[k] = move_toward(_head_v[k], signf(e) * minf(speed, HEAD_SPEED[k]), HEAD_ACCEL[k] * delta)
	var pan := head.rotation.y + _head_v.x * delta
	var tilt := clampf(head.rotation.x + _head_v.y * delta, deg_to_rad(-30.0), deg_to_rad(38.0))
	if _head_meets_arm(pan, tilt) and not _head_meets_arm(head.rotation.y, head.rotation.x):
		_head_v = Vector2.ZERO   # (its own limit switch: it stops short of the arm)
		return
	head.rotation.y = pan
	head.rotation.x = tilt


## The camera head turned to `pan`, `tilt` would touch the arm (as it is now).
func _head_meets_arm(pan: float, tilt: float) -> bool:
	var to_head := Transform3D(Basis.from_euler(Vector3(tilt, pan, 0.0)), head.position).affine_inverse()
	var box := _head_box.grow(0.01)
	for p in _arm_points(_pose_now()):
		if p.distance_squared_to(head.position) < 0.16 and box.has_point(to_head * p):
			return true
	return false


## The arm's fill goes with the lamps' iris, and matches on the arm the light the lamp puts on the
## wall in front: the square of the nearest part of the arm's distance from the fill over the wall's
## from the lamp (close up, a fixed fill burned the elbow out white; against a near wall the arm went
## black; reckoned at the joints only, the upper arm's broad block a few cm from it burned out).
func _light_arm() -> void:
	if light_mode == "off":
		return
	var source := HEADLIGHT_ENERGY if light_mode == "lamp" else INFRARED_ENERGY
	var from := to_local(_arm_fill.global_position)
	var near := INF
	for p in _arm_points(_pose_now()):
		near = minf(near, from.distance_squared_to(p))
	var match_wall := clampf(near / pow(maxf(_ahead, 0.3), 2.0), 0.05, 1.5)
	_arm_fill.light_energy = source * _iris * match_wall * float(FILL_MATCH.get(light_mode, 0.0))


## The motors' whine follows the joints (motor_level); with nobody to play it, the robot's own.
func _motor_sound() -> void:
	var level := _strain * 0.95   # straining against a seized valve: the motors work, nothing moves
	for i in 7:
		level = maxf(level, absf(_qd[i]) / float(JOINT_SPEED[i]) * (1.0 if i < 4 else 0.6))
	# and the track motors with the hull's speed: driving or turning on the spot it was silent
	if not carried:
		level = maxf(level, maxf(absf(_speed) / SPEED, absf(_yaw_rate) / TURN * 0.7) * 0.8)
	motor_level = clampf(level, 0.0, 1.0)
	var own := noise.get_connections().is_empty() and is_inside_tree()
	if own and motor_level > 0.02:
		if _motor == null:
			_motor = AudioStreamPlayer3D.new()
			_motor.stream = AudioDirector.stream("motor")
			_motor.bus = "SFX"
			_motor.unit_size = 3.0
			_motor.position = TURRET_AT + Vector3(0, PIVOT_H, 0)
			add_child(_motor)
		_motor.volume_db = linear_to_db(motor_level) - 14.0
		_motor.pitch_scale = 0.8 + 0.8 * motor_level
		if not _motor.playing:
			_motor.play()
	elif _motor and _motor.playing:
		_motor.stop()


## An event sound (`at` in world space): to whoever listens (the console's speaker), or played here.
func _noise(name: String, volume_db: float, pitch: float, at: Vector3 = Vector3.INF) -> void:
	if not noise.get_connections().is_empty():
		noise.emit(name, volume_db, pitch)
	elif is_inside_tree():
		AudioDirector.play_at(name, at if at.is_finite() else global_position + Vector3(0, 0.4, 0), get_parent(), volume_db, pitch)


## Road wheels, rollers and sprockets turn with the ground under each track (a tank turning on the
## spot runs its tracks in opposite directions).
func _turn_wheels() -> void:
	var xf := global_transform
	if _last_xf == Transform3D():
		_last_xf = xf
		return
	var moved := xf.origin - _last_xf.origin
	var forward := -xf.basis.z.normalized()
	var along := Vector2(moved.x, moved.z).dot(Vector2(forward.x, forward.z))
	var yaw := angle_difference(_last_xf.basis.get_euler().y, xf.basis.get_euler().y)
	_last_xf = xf
	if absf(along) < 0.00001 and absf(yaw) < 0.00001:
		return
	const HALF_TRACK := 0.2   # metres from the centre line to each track
	for w in _wheels:
		var pivot: Node3D = w[0]
		var ground: float = along + yaw * HALF_TRACK * float(w[2])
		var angle := ground / float(w[1])
		var axis: Vector3 = (pivot.get_meta("axis") as Vector3).normalized()
		var turn := Basis(axis, -angle)
		var mid: Vector3 = pivot.transform * (w[3] as Vector3)   # its middle, in its parent's space
		pivot.transform = Transform3D(turn, mid - turn * mid) * pivot.transform


## Close to a wall the headlight blew the feed out to a white disc (the valve, the junction box and
## the inspection window could not be seen). Like a camera's auto-iris, the lamps dim with the
## square of the distance to whatever is in front, so a wall a hand away reads like one 3 m off.
func _auto_iris(delta: float) -> void:
	if light_mode == "off" or not is_inside_tree():
		return
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * IRIS_FULL_AT
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var d := from.distance_to(hit["position"]) if not hit.is_empty() else IRIS_FULL_AT
	if aim.is_finite():   # and what it frames, if nearer (a shutter or a panel the ray goes past)
		d = minf(d, from.distance_to(aim))
	_ahead = lerpf(_ahead, d, minf(1.0, 3.0 * delta))
	var want := clampf(pow(d / IRIS_FULL_AT, 2.0), 0.04, 1.0)
	_iris = lerpf(_iris, want, minf(1.0, 3.0 * delta))   # an iris takes a moment to settle
	headlight.light_energy = HEADLIGHT_ENERGY * _iris
	infrared.light_energy = INFRARED_ENERGY * _iris
