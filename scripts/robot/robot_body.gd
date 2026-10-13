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


const CHASSIS := preload("res://assets/models/robot/chassis.glb")
const HEAD := preload("res://assets/models/robot/head.glb")
const ARM := preload("res://assets/models/robot/arm.glb")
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
	head = Node3D.new()
	head.position = Vector3(0, 0.41, -0.04)
	add_child(head)
	var head_model := HEAD.instantiate() as Node3D
	head_model.rotation_degrees.y = 180.0
	head.add_child(head_model)
	arm = ARM.instantiate() as Node3D
	arm.position = Vector3(0.14, 0.38, 0.18)
	arm.rotation_degrees.y = -90.0
	add_child(arm)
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


## Short arm gesture when the robot works something (valve, junction, inspection port).
func reach() -> void:
	var t := create_tween()
	t.tween_property(arm, "rotation_degrees:x", -25.0, 0.4)
	t.tween_interval(0.6)
	t.tween_property(arm, "rotation_degrees:x", 0.0, 0.5)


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
