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


func _ready() -> void:
	var b := StationBuilder
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.45, 0.8)
	shape.shape = box
	shape.position.y = 0.25
	add_child(shape)
	var body := b.paint(Color(0.55, 0.45, 0.15), 0.6, 0.3)
	b.box(self, Vector3(0.55, 0.25, 0.75), Vector3(0, 0.25, 0), body)
	for x in [-0.33, 0.33]:
		b.box(self, Vector3(0.12, 0.2, 0.82), Vector3(x, 0.12, 0), b.paint(Color(0.08, 0.08, 0.08), 0.9))
	head = Node3D.new()
	head.position = Vector3(0, 0.62, -0.18)
	add_child(head)
	b.cylinder(self, 0.03, 0.3, Vector3(0, 0.45, -0.18), Vector3.ZERO, b.paint(Color(0.2, 0.2, 0.2), 0.5, 0.6))
	b.box(head, Vector3(0.22, 0.14, 0.16), Vector3.ZERO, body)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.05
	camera.position = Vector3(0, 0.02, -0.09)
	camera.current = true
	head.add_child(camera)
	headlight = SpotLight3D.new()
	headlight.light_color = Color(0.95, 0.97, 1.0)
	headlight.light_energy = 3.0
	headlight.spot_range = 12.0
	headlight.spot_angle = 32.0
	headlight.shadow_enabled = true
	headlight.position = Vector3(0.08, -0.03, -0.09)
	headlight.visible = false
	head.add_child(headlight)


## Queues a command; it takes effect after `latency` seconds.
func command(drive: float, turn: float, latency: float) -> void:
	_queue.append({"t": Time.get_ticks_msec() / 1000.0 + latency, "drive": drive, "turn": turn})


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while not _queue.is_empty() and float(_queue[0]["t"]) <= now:
		var c: Dictionary = _queue.pop_front()
		_drive = c["drive"]
		_turn = c["turn"]
	if returning:
		_follow_trail(delta)
		return
	var in_water := global_position.x > TunnelSet.WATER_X and global_position.z < -38.0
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
