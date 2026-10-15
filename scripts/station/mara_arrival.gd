class_name MaraArrival
extends Node3D
## Mara reaches the station in person (Phase 3 gap: "she only ever appears on cameras").
##   • Through the Linha Norte maintenance passage: the blast door at the east end of the corridor
##     swings open on its hinge and she walks in.
##   • Through the service tunnel: the workshop manhole slides aside and she stands up beside it.
## Uses the rigged model and its clips (Injured_Walk when she fell from the bridge).

const DOOR_HINGE := Vector3(11.95, 0, 0.72)
const VESTIBULE_FROM := Vector3(14.6, 0, 0.0)
const CORRIDOR_STOP := Vector3(9.6, 0, 0.0)
const HATCH := Vector3(9.9, 0, 6.75)

var door_pivot: Node3D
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


## Called by the station after building the blast door; the door becomes a child of the pivot.
func setup(door: Node3D, hatch: Node3D) -> void:
	door_pivot = Node3D.new()
	door_pivot.position = DOOR_HINGE
	add_child(door_pivot)
	var xf := door.global_transform
	door.get_parent().remove_child(door)
	door_pivot.add_child(door)
	door.global_transform = xf
	hatch_cover = hatch
	_build_vestibule()


## The short passage behind the blast door (seen only when it opens). Structure, like the walls:
## it continues the corridor beyond its end wall, over nothing (the world's QA knows).
func _build_vestibule() -> void:
	set_meta("qa_float_ok", true)
	var b := StationBuilder
	b.box(self, Vector3(3.4, 0.2, 1.8), Vector3(13.7, -0.1, 0), b.surface("floor_wet"), true)
	b.box(self, Vector3(3.4, 0.2, 1.8), Vector3(13.7, 2.45, 0), b.surface("ceiling"), true)
	for z in [-1.0, 1.0]:
		b.box(self, Vector3(3.4, 2.6, 0.2), Vector3(13.7, 1.25, z), b.surface("concrete_old"), true)
	b.box(self, Vector3(0.2, 2.6, 2.0), Vector3(15.5, 1.25, 0), b.surface("concrete_old"), true).name = "VestibuleEnd"   # (the way out, at the last dawn)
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
		_mara.position = HATCH + Vector3(-0.6, 0, -0.4)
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


## The blast door opens: its locking wheel turns two full turns before the bolts let go (seen from
## the corridor), then it swings into the vestibule. Chapter 1's arrival and the last night's dawn;
## chain on the tween it returns.
func open_door() -> Tween:
	AudioDirector.play_at("clank", DOOR_HINGE, self, -8.0, 1.1)   # the wheel breaking free as it starts to turn
	var t := create_tween()
	var wheel := Console.joint(door_pivot.get_child(0) as Node3D, "wheel")
	if wheel:
		var rest := wheel.basis
		var axis: Vector3 = (wheel.get_meta("axis") as Vector3).normalized()
		var notch := {"n": 0}
		t.tween_method(func(a: float) -> void:
			wheel.basis = Basis(axis, a) * rest
			# its ratchet clicks every eighth of a turn as the bolts draw back (it turned in silence)
			var n := int(a / (TAU / 8.0))
			if n > int(notch["n"]) and n < 16:   # (the last notch is the bolts' clank)
				notch["n"] = n
				AudioDirector.play_at("relay", DOOR_HINGE, self, -6.0, 0.45),
			0.0, TAU * 2.0, 1.8).set_trans(Tween.TRANS_SINE)
		t.tween_callback(func() -> void: AudioDirector.play_at("clank", DOOR_HINGE, self, -2.0, 0.8))   # the bolts let go
	t.tween_interval(0.3)
	# the hinges groan as the leaf starts to move (they groaned 2.1 s early, with the wheel)
	t.tween_callback(func() -> void: AudioDirector.play_at("creak", DOOR_HINGE, self, -2.0, 0.6))
	t.tween_property(door_pivot, "rotation_degrees:y", 100.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return t


## The blast door swings shut and its bolts go home.
func close_door() -> void:
	var t := create_tween()
	t.tween_callback(func() -> void: AudioDirector.play_at("creak", DOOR_HINGE, self, -4.0, 0.55))   # the hinges, as it moves
	# it gathers speed and lands in its frame (the thunk at a dead-slow stop read as nothing hitting)
	t.tween_property(door_pivot, "rotation_degrees:y", 0.0, 2.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void: AudioDirector.play_at("thunk", DOOR_HINGE, self, 0.0, 0.5))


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
