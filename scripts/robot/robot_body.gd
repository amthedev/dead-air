class_name RobotBody
extends CharacterBody3D
## The maintenance robot (greybox until the Meshy parts arrive in Phase 3): tracked chassis, a
## head with camera and headlight. Tank controls; commands arrive late when the signal is weak;
## it stalls in deep water and when the battery or signal dies.
## The little round lamp beside the lens is the light (Allan): off, the white headlight, or the
## infrared illuminator (it glows a dull red and the feed goes to night vision).

const SPEED := 1.4
const TURN := 1.6

var camera: Camera3D
var headlight: SpotLight3D
var infrared: SpotLight3D
## "off", "lamp" (white headlight) or "ir" (infrared: the robot console shows night vision).
var light_mode: String = "off"
## A target in front (valve, junction box, window): the pan-tilt head tips up or down to frame it.
var aim: Vector3 = Vector3.INF
var _iris: float = 1.0          # the lamps' auto-iris: 1 far from anything, down to ~0.05 at a wall
var _lamp_cap: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var head: Node3D
var _queue: Array = []        # [{t, drive, turn}]
var _drive: float = 0.0
var _turn: float = 0.0
var _trail: PackedVector3Array = []
var returning: bool = false
var tunnel: Node3D             # the TunnelSet the robot drives in (for the flooded stretch)
## Riding the lift: the lift sets the height and the robot does not drive.
var carried: bool = false
## Docked and idle: the camera head scans slowly round the workshop.
var idle_scan: bool = false
var _scan_t: float = 0.0


## Articulated from Meshy Auto Split (dev/articulate): the chassis's road wheels, return rollers and
## sprockets turn as it drives; the arm bends at shoulder, elbow and wrist and its three jaws open.
const CHASSIS := preload("res://assets/models/articulated/robot_chassis.scn")
const HEAD := preload("res://assets/models/robot/head.glb")
const ARM := preload("res://assets/models/articulated/robot_arm.scn")
const REPEATER := preload("res://assets/models/robot/repeater.glb")
const MASTER_TAPE := preload("res://assets/models/props/master_tape.glb")
## Chassis model metres (before its 0.22 import scale): the radius of each kind of wheel.
const WHEEL_R := {"wheel": 0.2, "roller": 0.1, "sprocket": 0.15}
const CHASSIS_SCALE := 0.22
const GRIP := Vector3(-0.62, 0.85, 0.0)   # between the three jaws (arm model metres)
const ARM_JOINTS := ["lower_arm", "upper_arm", "wrist", "jaw_a", "jaw_b", "jaw_c"]
## The arm in its own plane (arm model metres; x towards the arm's back, y up), measured on the split:
## the shoulder, the three link lengths (shoulder→elbow, elbow→wrist, wrist→jaws) and their rest
## angles. The arm is solved like a crane: the turret turns the plane towards the target, then the
## shoulder and elbow put the wrist where the jaws can reach it, the wrist sets the jaws' angle.
const SHOULDER := Vector2(0.08, 0.25)
const LINKS := [0.977, 0.761, 0.468]
const REST_DEG := [59.2, 187.2, 197.9]
const BASE_X := 0.178            # the turret's axis (arm model x)
const ARM_SCALE := 0.25
const TURRET_AT := Vector3(0.14, 0.38, 0.2245)   # robot space: the turret's axis on the rear deck
const JAWS_OPEN := 26.0
const FLOOR_SPOT := Vector3(0.45, 0.3, 0.2)   # robot space: beside the right track, the jaws 30 cm up
## Measured on head.glb (bright texels on the front; head space, the model turned to face −Z):
## the round lamp beside the lens, its radius and how far its glass stands out; the lens centre.
const LAMP_AT := Vector3(-0.0303, 0.162, -0.0788)
const LAMP_R := 0.0116
const LAMP_DOME := 0.0042
const LENS_AT := Vector3(0.0151, 0.1441, -0.0806)
const HEADLIGHT_ENERGY := 4.5
const INFRARED_ENERGY := 0.9
const IRIS_FULL_AT := 3.0         # metres: at this distance or more the lamps run at full power

var arm: Node3D
var _arm_joints: Array[Node3D] = []
var _arm_target: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # turret yaw, shoulder, elbow, wrist, 3 jaws
var _turret: Node3D
var _holding: String = ""
var _arm_busy: Tween
var _wheels: Array = []          # [pivot, radius m, side (+1 right / −1 left)]
var _last_xf: Transform3D
var _held: Node3D                # what the gripper holds (a repeater, the master tape), between the jaws


## Assembled from three Meshy parts (the robot is not a humanoid, so no rig): the tracked chassis
## (long axis on the model's X, turned to face −Z), the camera head on its pan-tilt neck and the
## manipulator arm at the rear. Head and arm are animated by code.
func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.42, 0.62)
	shape.shape = box
	shape.position.y = 0.23
	add_child(shape)
	var chassis := CHASSIS.instantiate() as Node3D
	chassis.rotation_degrees.y = 90.0
	add_child(chassis)
	for pivot in chassis.find_children("pivot_*", "Node3D", true, false):
		var kind := str(pivot.name).trim_prefix("pivot_").get_slice("_", 0)
		# The chassis model's +Z side is the robot's right (the model is turned 90° to face −Z).
		_wheels.append([pivot, float(WHEEL_R.get(kind, 0.15)) * CHASSIS_SCALE, signf((pivot as Node3D).position.z + 0.0001)])
	head = Node3D.new()
	head.position = Vector3(0, 0.41, -0.04)
	add_child(head)
	var head_model := HEAD.instantiate() as Node3D
	head_model.rotation_degrees.y = 180.0
	head.add_child(head_model)
	_turret = Node3D.new()   # turns the arm about its round base
	_turret.name = "ArmTurret"
	_turret.position = TURRET_AT
	add_child(_turret)
	arm = ARM.instantiate() as Node3D
	arm.position = Vector3(0, 0, -BASE_X * ARM_SCALE)
	arm.rotation_degrees.y = -90.0
	_turret.add_child(arm)
	for j in ARM_JOINTS:
		_arm_joints.append(Console.joint(arm, j))
	_held = Node3D.new()   # between the jaws, hanging from the wrist
	_held.name = "Held"
	var wrist := Console.joint(arm, "wrist")
	if wrist:
		wrist.add_child(_held)
		_held.position = wrist.to_local(arm.to_global(GRIP))
	_held.visible = false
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
	head.add_child(infrared)
	set_light("off")


## Off, the white headlight, or the infrared illuminator; the lamp's glass shows which.
func set_light(mode: String) -> void:
	light_mode = mode if mode in ["off", "lamp", "ir"] else "off"
	headlight.visible = light_mode == "lamp"
	infrared.visible = light_mode == "ir"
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


## The arm works something in front (valve, junction box, console, projector): the turret turns
## to it, the arm reaches out as far as it goes with the jaws open, closes them, holds and folds back.
func reach() -> void:
	var at := to_local(aim) if aim.is_finite() else Vector3(0.0, 0.62, -1.0)
	at.x += 0.12   # keep the arm on the right, clear of the camera head
	_arm_sequence([[_solve(at, 180.0, true), 0.6], [_solve(at, 180.0, false), 0.35], [_solve(at, 180.0, false), 0.6], [_rest(), 0.8]])


## Puts down what it carries beside the right track (a repeater): it shows in the jaws, the turret
## swings right, the arm lowers it to the floor, the jaws open (`release` gets the spot, in world
## space: the thing stands there now) and the arm folds back.
func place(kind: String, release: Callable = Callable()) -> void:
	_hold(kind)
	var down := _solve(FLOOR_SPOT, 270.0, false)
	_arm_sequence([[_solve(FLOOR_SPOT + Vector3(0, 0.12, 0), 270.0, false), 0.7], [down, 0.6], [_solve(FLOOR_SPOT, 270.0, true), 0.35], [_rest(), 0.9]], 2, func() -> void:
		var spot := _held.global_position
		_hold("")
		if release.is_valid():
			release.call(Vector3(spot.x, global_position.y, spot.z)))


## Picks something up (a repeater beside the right track, or the master tape off a desk ahead): jaws
## open, down, close on it (`grasp` is called then: it leaves its place), lifts it; `keep` holds on to it.
func pick(kind: String, grasp: Callable = Callable(), keep: bool = false) -> void:
	# The tape is taken from the right of the desk ahead: in front of the lens its 38 cm case
	# filled the whole picture.
	var at := FLOOR_SPOT if kind == "repeater" else ((to_local(aim) + Vector3(0.3, 0.08, 0)) if aim.is_finite() else Vector3(0.3, 0.85, -1.0))
	var tool := 270.0 if kind == "repeater" else 180.0
	_arm_sequence([[_solve(at + Vector3(0, 0.12, 0), tool, true), 0.7], [_solve(at, tool, true), 0.5], [_solve(at, tool, false), 0.35], [_rest(), 0.9]], 2, func() -> void:
		_hold(kind)
		if grasp.is_valid():
			grasp.call(), func() -> void:
		if not keep:
			_hold(""))


## Something stays in the jaws while it is carried (the master tape rides home in them).
func carry(kind: String) -> void:
	if (_arm_busy == null or not _arm_busy.is_running()) and kind != _holding:
		_hold(kind)


## Joint angles that put the jaws at `at` (robot space), the jaws pointing `tool` degrees in the
## arm's plane (180 straight out, 270 straight down): turret yaw, shoulder, elbow, wrist, jaws.
func _solve(at: Vector3, tool: float, open: bool) -> Array:
	var flat := Vector2(at.x - TURRET_AT.x, at.z - TURRET_AT.z)
	var yaw := rad_to_deg(atan2(-flat.x, -flat.y))
	var g := Vector2(BASE_X - flat.length() / ARM_SCALE, (at.y - TURRET_AT.y) / ARM_SCALE)
	var t := deg_to_rad(tool)
	var w := g - float(LINKS[2]) * Vector2(cos(t), sin(t))
	var d := w - SHOULDER
	var l1: float = LINKS[0]
	var l2: float = LINKS[1]
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.01)   # out of reach: as far as it goes
	var a1 := atan2(d.y, d.x) - acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))   # elbow up
	var elbow := SHOULDER + l1 * Vector2(cos(a1), sin(a1))
	var wrist := SHOULDER + d.normalized() * dist
	var a2 := atan2(wrist.y - elbow.y, wrist.x - elbow.x)
	var t1 := rad_to_deg(a1) - float(REST_DEG[0])
	var t2 := wrapf(rad_to_deg(a2) - float(REST_DEG[1]) - t1, -180.0, 180.0)
	var t3 := wrapf(tool - float(REST_DEG[2]) - t1 - t2, -180.0, 180.0)
	var jaws := JAWS_OPEN if open else 0.0
	return [yaw, wrapf(t1, -180.0, 180.0), t2, t3, jaws, jaws, jaws]


func _rest() -> Array:
	return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func _hold(kind: String) -> void:
	_holding = kind
	for c in _held.get_children():
		c.queue_free()
	_held.visible = kind != ""
	if kind == "":
		return
	var model := (REPEATER if kind == "repeater" else MASTER_TAPE).instantiate() as Node3D
	_held.add_child(model)
	model.position = Vector3(0, -(0.21 if kind == "repeater" else 0.03), 0)   # gripped by its top (case heights), hanging


## Runs poses one after another (pose, seconds); `at_step` fires `on_step` when that step begins and
## `on_done` when the sequence ends.
func _arm_sequence(steps: Array, at_step: int = -1, on_step: Callable = Callable(), on_done: Callable = Callable()) -> void:
	if _arm_busy:
		_arm_busy.kill()
	_arm_busy = create_tween()
	for i in steps.size():
		var pose: Array = steps[i][0]
		if i == at_step and on_step.is_valid():
			_arm_busy.tween_callback(on_step)
		_arm_busy.tween_callback(func() -> void: _arm_target = pose)
		_arm_busy.tween_interval(float(steps[i][1]))
	if on_done.is_valid():
		_arm_busy.tween_callback(on_done)
	AudioDirector.play_at("motor", global_position + Vector3(0, 0.4, 0), get_parent(), -16.0, 1.6)


func _process(delta: float) -> void:
	# The camera head pans slightly into turns, like a pan-tilt unit tracking; on the dock it scans.
	var target := -_turn * 0.35
	if idle_scan:
		_scan_t += delta
		target = sin(_scan_t * 0.35) * 0.5 * clampf(sin(_scan_t * 0.11) * 2.0, 0.0, 1.0)
	head.rotation.y = lerpf(head.rotation.y, target, 4.0 * delta)
	var tilt := 0.0
	if aim.is_finite():
		var to := aim - camera.global_position
		tilt = clampf(atan2(to.y, Vector2(to.x, to.z).length()), deg_to_rad(-25.0), deg_to_rad(35.0))
	head.rotation.x = lerpf(head.rotation.x, tilt, 2.5 * delta)
	_auto_iris(delta)
	_turret.rotation.y = lerp_angle(_turret.rotation.y, deg_to_rad(float(_arm_target[0])), minf(1.0, 4.0 * delta))
	for i in _arm_joints.size():
		Console.drive_joint(_arm_joints[i], float(_arm_target[i + 1]), delta, 5.0)
	if _held.visible:   # what hangs from the jaws stays upright, whatever the wrist does
		_held.global_basis = global_basis
	_turn_wheels()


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
		pivot.basis = Basis(axis, -angle) * pivot.basis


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
	var want := clampf(pow(d / IRIS_FULL_AT, 2.0), 0.04, 1.0)
	_iris = lerpf(_iris, want, minf(1.0, 3.0 * delta))   # an iris takes a moment to settle
	headlight.light_energy = HEADLIGHT_ENERGY * _iris
	infrared.light_energy = INFRARED_ENERGY * _iris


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
		return
	if returning:
		_follow_trail(delta)
		return
	var local := tunnel.to_local(global_position) if tunnel else global_position
	var in_water := local.x > TunnelSet.WATER_X and local.z < -38.0 and local.y > -1.0
	if tunnel is TunnelSet and (tunnel as TunnelSet).line_k:
		in_water = in_water or (tunnel as TunnelSet).line_k.in_water(local)
	var speed := SPEED * (0.15 if in_water else 1.0)
	rotate_y(-_turn * TURN * delta)
	var fwd := -global_transform.basis.z
	velocity = fwd * _drive * speed
	velocity.y = -2.0
	move_and_slide()
	if _drive != 0.0 and (_trail.is_empty() or _trail[_trail.size() - 1].distance_to(global_position) > 0.5):
		_trail.append(global_position)


func stop() -> void:
	_queue.clear()
	_drive = 0.0
	_turn = 0.0


func is_moving() -> bool:
	return absf(_drive) > 0.01 or absf(_turn) > 0.01 or returning


func start_return() -> void:
	stop()
	returning = true


func _follow_trail(delta: float) -> void:
	if _trail.is_empty():
		returning = false
		return
	var target := _trail[_trail.size() - 1]
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.3:
		_trail.remove_at(_trail.size() - 1)
		return
	look_at(global_position - to, Vector3.UP)   # back up, facing away from the target
	velocity = to.normalized() * SPEED
	velocity.y = -2.0
	move_and_slide()
