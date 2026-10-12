class_name RobotBody
extends CharacterBody3D
## The maintenance robot (greybox until the Meshy parts arrive in Phase 3): tracked chassis, a
## head with camera and headlight. Tank controls; commands arrive late when the signal is weak;
## it stalls in deep water and when the battery or signal dies.

const SPEED := 1.4
const TURN := 1.6

var camera: Camera3D
var headlight: SpotLight3D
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
	camera.position = Vector3(0, 0.21, -0.12)
	camera.current = false   # the robot console's feed renders through its own camera at this mount
	head.add_child(camera)
	headlight = SpotLight3D.new()
	headlight.light_color = Color(0.95, 0.97, 1.0)
	headlight.light_energy = 4.5
	headlight.spot_range = 12.0
	headlight.spot_angle = 32.0
	headlight.shadow_enabled = true
	headlight.position = Vector3(0.06, 0.21, -0.13)
	headlight.visible = false
	head.add_child(headlight)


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
