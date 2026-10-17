class_name MaraArrival
extends Node3D
## Mara reaches the station in person (Phase 3 gap: "she only ever appears on cameras").
##   • Through the Linha Norte maintenance passage: the blast door at the east end of the corridor
##     swings open on its hinge and she walks in.
##   • Through the service tunnel: the workshop manhole slides aside and she stands up beside it.
## Uses the rigged model and its clips (Injured_Walk when she fell from the bridge).

## The blast door is two things: a frame that stays in the wall and a leaf (plate, hinge straps,
## wheel, bolts) that swings on the hinge barrels' own axis (the model's "leaf" joint; the leaf used
## to be the whole door, frame included, turning on a guessed pin).
const DOOR_OPEN := -103.0   # degrees: swung out into the corridor, its edge 6 cm off the north wall
const DOOR_LATCH := Vector3(11.95, 1.0, 0.7)   # its free edge, where it meets the frame
const SHOVE_SPEED := 2.2   # m/s: how fast the swinging leaf shoves someone in its way
const BOLT_SEAT := 0.045    # metres the thrown bolts sit back from the model's: their bodies start at the leaf's edge
const BOLT_STROKE := 0.19   # metres the four bolts then draw back, their tips just inside the leaf's edge
const VESTIBULE_FROM := Vector3(14.6, 0, 0.0)
const CORRIDOR_STOP := Vector3(9.6, 0, 0.0)
const HATCH := Vector3(9.9, 0, 6.75)

var door: Node3D          # the articulated blast door (frame in the wall)
var door_pivot: Node3D    # its leaf's joint, on the hinge barrels' axis
var _leaf_body: AnimatableBody3D
var _swinging: bool = false
var hatch_cover: Node3D
var _mara: Node3D
var _anim: AnimationPlayer
var _path: PackedVector3Array
var _t: float = 0.0
var _speed: float = 1.2
var _walking: bool = false
var _injured: bool = false
var _feet: FootSteps        # her footfalls as she walks in (she walked in without a sound)
var _feet_tail: float = 0.0


## Called by the station after building the blast door (the frame stays where the station put it).
func setup(door_node: Node3D, hatch: Node3D) -> void:
	door = door_node
	door_pivot = Console.joint(door, "leaf")
	# the leaf is solid as it swings and where it stands open (only a blocker held the closed door)
	var leaf := AnimatableBody3D.new()
	leaf.name = "LeafBody"
	leaf.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.112, 1.902, 0.174)
	shape.shape = box
	shape.position = Vector3(0.658, 0.0, -0.035)   # the plate, from the pin (model axes)
	leaf.add_child(shape)
	door_pivot.add_child(leaf)
	_leaf_body = leaf
	_draw_bolts(0.0)   # thrown: their bodies start at the leaf's edge, not floating in the frame
	hatch_cover = hatch
	_build_vestibule()


## Behind the blast door: the freight elevator's car (DEAD_AIR: the station's way up), seen only
## when the door opens. Allan, 15/10: "o material por dentro não parece um elevador" (it was a
## concrete passage): a steel car now, diamond-plate floor, brushed-steel walls ribbed every half
## metre, a crash rail, a lit ceiling panel and the call panel by the door. Its far end is the car's
## other door (VestibuleEnd: the way out, at the last dawn). Structure, like the walls: over nothing.
func _build_vestibule() -> void:
	set_meta("qa_float_ok", true)
	var b := StationBuilder
	var steel := b.surface("pipe")
	var dark := b.paint(Color(0.16, 0.17, 0.17), 0.45, 0.85)
	b.box(self, Vector3(3.4, 0.2, 1.8), Vector3(13.7, -0.1, 0), b.surface("plate"), true)
	b.box(self, Vector3(3.4, 0.2, 1.8), Vector3(13.7, 2.45, 0), steel, true)
	for z in [-1.0, 1.0]:
		b.box(self, Vector3(3.4, 2.6, 0.2), Vector3(13.7, 1.25, z), steel, true)
		var inward := -signf(z)
		for i in 6:   # the car's ribs: steel channels up the walls
			b.box(self, Vector3(0.06, 2.35, 0.03), Vector3(12.3 + i * 0.55, 1.175, z + inward * 0.115), dark)
		b.box(self, Vector3(3.3, 0.05, 0.04), Vector3(13.7, 0.95, z + inward * 0.14), dark)   # the crash rail
		b.box(self, Vector3(3.3, 0.18, 0.02), Vector3(13.7, 0.09, z + inward * 0.11), dark)   # the kick plate
	b.box(self, Vector3(0.2, 2.6, 2.0), Vector3(15.5, 1.25, 0), steel, true).name = "VestibuleEnd"   # (the car's far door: the way out, at the last dawn)
	b.box(self, Vector3(0.03, 2.2, 0.01), Vector3(15.39, 1.1, 0.0), dark)   # its two leaves' meeting line
	# The call panel by the door: a steel plate, two lit buttons and the floor indicator.
	b.box(self, Vector3(0.02, 0.36, 0.16), Vector3(12.3, 1.25, 0.78), dark)
	for k in 2:
		var lit := StandardMaterial3D.new()
		lit.albedo_color = Color(0.9, 0.55, 0.2)
		lit.emission_enabled = true
		lit.emission = Color(1.0, 0.55, 0.15)
		lit.emission_energy_multiplier = 1.5
		b.cylinder(self, 0.018, 0.012, Vector3(12.315, 1.2 + k * 0.09, 0.78), Vector3(0, 0, 90), lit)
	# The ceiling panel: a frosted diffuser lighting the car.
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.9, 0.93, 0.95)
	glow.emission_enabled = true
	glow.emission = Color(0.85, 0.9, 1.0)
	glow.emission_energy_multiplier = 1.2
	b.box(self, Vector3(1.6, 0.03, 0.5), Vector3(13.7, 2.33, 0), glow)
	var light := OmniLight3D.new()
	light.light_color = Color(0.85, 0.9, 1.0)
	light.light_energy = 1.5
	light.omni_range = 4.0
	light.position = Vector3(13.7, 2.15, 0)
	add_child(light)
	var lamp := b.emergency(self, Vector3(15.38, 2.1, 0), Vector3(-1, 0, 0), 0.6)
	lamp.name = "VestibuleLamp"


func arrive(route: String, injured: bool) -> void:
	_injured = injured
	_mara = CitySet.MARA.instantiate() as Node3D
	add_child(_mara)
	var players := _mara.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if not players.is_empty() else null
	for clip in ["Walking_Woman", "Injured_Walk", "Idle", "Short_Breathe_and_Look_Around"]:
		if _anim and _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if route == "tunnel":
		_mara.position = HATCH + Vector3(0.45, 0, -0.5)   # (beside the manhole on the side away from the lift's rail)
		_mara.rotation_degrees.y = 200.0
		_play("Short_Breathe_and_Look_Around")
		# The cover is knocked loose from below, then dragged aside over the concrete: it gets going
		# and comes to rest with its weight, and the scrape lasts exactly as long as the slide.
		var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(hatch_cover, "position", hatch_cover.position + Vector3(0.75, 0, 0.1), 1.2)
		AudioDirector.play_at("thunk", HATCH, self, -2.0, 0.6)
		AudioDirector.play_at("scrape", HATCH, self, -4.0, 1.0)
		return
	_mara.position = VESTIBULE_FROM
	_mara.look_at(_mara.global_position + Vector3(-1, 0, 0), Vector3.UP)
	_mara.rotate_y(PI)   # the model faces +Z
	_play("Idle")
	open_door().tween_callback(func() -> void:
		_path = PackedVector3Array([VESTIBULE_FROM, CORRIDOR_STOP])
		_t = 0.0
		_speed = 0.55 if _injured else 1.1
		_walking = true
		_play("Injured_Walk" if _injured else "Walking_Woman")
		var skeletons := _mara.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			_feet = FootSteps.new(skeletons[0] as Skeleton3D)
		if _anim:   # at her walk's own pace (MaraActor.WALK_PACE): her feet stay planted
			_anim.speed_scale = _speed / float(MaraActor.WALK_PACE["Injured_Walk" if _injured else "Walking_Woman"]))


## The blast door's bolts let go (opening) or go home (closing), on the wheel's last notch: the
## station jolts with them (the station shook when the door was told to open, 1.8 s early).
signal bolts_moved
## The closing leaf hits its frame (the station jolts a little with it).
signal leaf_slammed

const WHEEL_TURN := 1.8   # seconds for the wheel's two turns, either way


## The blast door opens: its locking wheel jerks free, turns two full turns and the bolts let go
## (seen from the corridor), then the leaf swings out into the corridor on its hinges. Chapter 1's
## arrival and the last night's dawn; chain on the tween it returns. The hinges groan as it moves.
func open_door() -> Tween:
	_hinge()
	var t := create_tween()
	_turn_wheel(t, 0.0, TAU * 2.0)   # the bolts draw back, and let go on the last notch
	t.tween_interval(0.3)
	t.tween_callback(_leaf_moves)
	t.tween_property(door_pivot, "rotation_degrees:y", DOOR_OPEN, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_leaf_rests)
	return t


## The blast door swings shut, slams into its frame, and its wheel turns back the two turns that
## throw the bolts home (it used to stay where opening left it).
func close_door() -> void:
	_hinge()
	var t := create_tween()
	var from := door_pivot.rotation_degrees.y
	_leaf_moves()
	var slammed := {"done": false}
	# it gathers speed and lands in its frame (the thunk at a dead-slow stop read as nothing hitting);
	# the slam goes on the step the leaf reaches the frame (a callback after it came a frame late)
	t.tween_method(func(k: float) -> void:
		door_pivot.rotation_degrees.y = lerpf(from, 0.0, 1.0 - cos(k * PI * 0.5))
		if k >= 1.0 and not slammed["done"]:
			slammed["done"] = true
			_slam(),
		0.0, 1.0, 2.8)
	t.tween_callback(_leaf_rests)
	t.tween_interval(0.35)
	_turn_wheel(t, TAU * 2.0, 0.0)


## While the leaf swings the player is not blocked by it (a swinging solid shoves the capsule by raw
## depenetration: it jumped 0.6 m in three frames and ended behind the open leaf, against the wall);
## the leaf shoves them instead, at walking pace, to the side they stand on, and where it stops it is
## solid again.
func _leaf_moves() -> void:
	_leaf_body.collision_layer = 0
	_swinging = true


func _leaf_rests() -> void:
	_swinging = false
	_leaf_body.collision_layer = 1
	_shove_player(1.0, INF)   # anyone still inside is stepped out


func _physics_process(delta: float) -> void:
	if _swinging:
		_shove_player(delta, SHOVE_SPEED * delta)


## Moves the player out of the leaf's volume, at most `max_step` metres this frame (along the leaf's
## thin axis, to the side they are on).
func _shove_player(_delta: float, max_step: float) -> void:
	var player := get_parent().get("player") as Node3D if get_parent() else null
	var shape := _leaf_body.get_child(0) as CollisionShape3D
	if player == null or shape == null:
		return
	var xf := shape.global_transform
	var local := xf.affine_inverse() * player.global_position
	var half := (shape.shape as BoxShape3D).size * 0.5
	const PAD := 0.35   # the capsule's radius and a little air
	if absf(local.x) > half.x + PAD or absf(local.z) > half.z + PAD:
		return
	var side := 1.0 if local.z >= 0.0 else -1.0
	var need := half.z + PAD + 0.02 - absf(local.z)
	var push := xf.basis.z.normalized() * side * minf(need, max_step)
	push.y = 0.0
	if player is PhysicsBody3D:
		(player as PhysicsBody3D).move_and_collide(push)
	else:
		player.global_position += push


## Steel on steel: the leaf hits its frame at full swing. Its groan stops dead with it, and the
## slam is the loudest thing the door does.
func _slam() -> void:
	var hinge := door_pivot.get_node_or_null("HingeCreak") as HingeCreak
	if hinge:
		hinge.stop_now()
	AudioDirector.play_at("thunk", DOOR_LATCH, self, 6.0, 0.45)
	AudioDirector.play_at("thunk", door_pivot.global_position, self, 2.0, 0.35)   # the frame's own boom
	AudioDirector.play_at("clank", DOOR_LATCH, self, 0.0, 0.6)
	leaf_slammed.emit()


## The hinges' groan, following the leaf (made once, on the first swing).
func _hinge() -> void:
	if door_pivot and not door_pivot.has_node("HingeCreak"):
		HingeCreak.attach(door_pivot, door_pivot, door_pivot.global_position, -6.0, 0.6)


## The locking wheel turns from `from` to `to` (radians) on `t`; its ratchet clicks every eighth of a
## turn, and the last notch is the bolts' clank, on the step the wheel gets there. Opening, it is
## stuck: it jerks free a few degrees with a clank, then turns, slow at first.
func _turn_wheel(t: Tween, from: float, to: float) -> void:
	var wheel := Console.joint(door, "wheel")
	if wheel == null:
		t.tween_callback(func() -> void: _bolts())
		return
	if not wheel.has_meta("closed_basis"):
		wheel.set_meta("closed_basis", wheel.basis)
	var rest: Basis = wheel.get_meta("closed_basis")
	var axis: Vector3 = (wheel.get_meta("axis") as Vector3).normalized()
	var eighth := TAU / 8.0
	var notches := int(round(absf(to - from) / eighth))
	var notch := {"n": 0, "bolts": false}
	var start := from
	if from == 0.0:   # it breaks free: a jerk of 6 degrees in two frames, with its clank
		var jerk := deg_to_rad(6.0)
		t.tween_callback(func() -> void: AudioDirector.play_at("clank", wheel.global_position, self, -6.0, 1.1))
		t.tween_method(func(a: float) -> void: wheel.basis = Basis(axis, a) * rest, 0.0, jerk, 0.07)
		t.tween_interval(0.15)
		start = jerk
	t.tween_method(func(a: float) -> void:
		wheel.basis = Basis(axis, a) * rest
		_draw_bolts(clampf(a / (TAU * 2.0), 0.0, 1.0))   # the bolts follow the wheel: drawn back as it turns
		# a click each eighth of a turn travelled, either way (it turned in silence)
		var n := int(absf(a - from) / eighth + 0.001)
		if n > int(notch["n"]) and n < notches:   # (the last notch is the bolts' clank)
			notch["n"] = n
			AudioDirector.play_at("relay", wheel.global_position, self, -6.0, 0.45)
		if n >= notches and not notch["bolts"]:
			notch["bolts"] = true
			_bolts(),
		start, to, WHEEL_TURN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The four bolts slide along the leaf's edge: 0 thrown (into the frame), 1 drawn back.
func _draw_bolts(drawn: float) -> void:
	for i in 4:
		var bolt := Console.joint(door, "bolt_%d" % i)
		if bolt == null:
			continue
		if not bolt.has_meta("thrown"):
			bolt.set_meta("thrown", bolt.position)
		bolt.position = (bolt.get_meta("thrown") as Vector3) + Vector3(-BOLT_SEAT - BOLT_STROKE * drawn, 0, 0)


func _bolts() -> void:
	AudioDirector.play_at("clank", DOOR_LATCH, self, -2.0, 0.8)
	bolts_moved.emit()


func _process(delta: float) -> void:
	if _feet and (_walking or _feet_tail > 0.0):
		_feet_tail = 0.6 if _walking else _feet_tail - delta
		var landed := _feet.update(_mara, delta)
		if landed != Vector3.INF:
			AudioDirector.play_at("step", landed, self, -8.0, randf_range(0.9, 1.08))
	if not _walking:
		return
	var length := _path[0].distance_to(_path[1])
	_t = minf(_t + _speed * delta / length, 1.0)
	_mara.position = _path[0].lerp(_path[1], _t)
	if _t >= 1.0:
		_walking = false
		_play("Short_Breathe_and_Look_Around")
		if _anim:
			_anim.speed_scale = 1.0


func _play(clip: String) -> void:
	if _anim and _anim.has_animation(clip):
		_anim.play(clip, 0.3)
