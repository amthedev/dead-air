class_name MaraActor
extends Node3D
## Mara inside the station (CHAPTER_02 §2.2, "the two-person experiment"). Pure presentation:
## the Simulation decides her errands (`sim.task`), her state (`mara_condition()`) and whether she
## is holding feeder B open; this node walks her there and back through the real doors.
##
## Spots: "home" (radio room, by the map table), "panel" (power room, at the breaker panel) and
## "archive" (by the shelves, following cable K with a flashlight). Paths go spot → its door →
## the corridor → the other door → the other spot.

const WALK_SPEED := 1.1
const DROWSY_SPEED := 0.55
const SPOTS := {
	"home": {"pos": Vector3(1.9, 0, -4.0), "face": Vector3(-1, 0, -0.3)},
	"panel": {"pos": Vector3(-9.7, 0, 3.75), "face": Vector3(-1, 0, 0)},
	"archive": {"pos": Vector3(-9.75, 0, -2.4), "face": Vector3(-1, 0, -0.4)},
}
## From each spot out to the corridor axis (z = 0).
const LEGS := {
	"home": [Vector3(1.9, 0, -4.0), Vector3(0.9, 0, -2.2), Vector3(0.0, 0, -1.25), Vector3(0.0, 0, 0.0)],
	"panel": [Vector3(-9.7, 0, 3.75), Vector3(-9.0, 0, 3.0), Vector3(-7.75, 0, 1.6), Vector3(-7.75, 0, 0.0)],
	"archive": [Vector3(-9.75, 0, -2.4), Vector3(-9.2, 0, -2.2), Vector3(-8.25, 0, -1.6), Vector3(-8.25, 0, 0.0)],
}
const TASK_SPOT := {"follow_cable": "archive"}   # every other errand is at the panel
## Her extra clips (Meshy, same rig): sitting, dozing, talking, the radio, crouching, alert.
const EXTRA := preload("res://assets/animations/hellem_extra.glb")
const LOOPS := ["Idle", "Walking_Woman", "Injured_Walk", "Walk_Slowly_and_Look_Around",
	"Short_Breathe_and_Look_Around", "x/Chair_Sit_Idle_F", "x/Sit_and_Doze_Off", "x/Alert"]
## Each Meshy clip keeps its own root offset; these move the model so the hips line up from clip
## to clip. Sitting puts the hips over the seat of her chair, 0.30 m behind her spot and 0.60 m up
## (the school chair's seat is at 0.49 m).
const CLIP_OFFSET := {
	"x/Chair_Sit_Idle_F": Vector3(-0.21, -0.06, 0.25),
	"x/Sit_and_Doze_Off": Vector3(0.0, 0.03, -0.32),
	"x/Sit_to_Stand_Transition_F": Vector3(0.0, -0.05, -0.35),
}
const SIT_AFTER := 4.0       # seconds standing idle at home before she sits down
const SEAT_BACK := 0.37      # her chair, behind the home spot (origin to origin)

var _model: Node3D
var _anim: AnimationPlayer
var _at: String = "home"
var _going: String = ""
var _path: PackedVector3Array = PackedVector3Array()
var _leg: int = 0
var _clip: String = ""
var _step_timer: float = 0.0
var _flashlight: SpotLight3D
var _body: AnimatableBody3D
var _acted_on: String = ""   # the task she already reached for (plays the lever clip once)
var _crouched_for: String = ""   # the errand she already crouched over the cable for
var _sitting: String = ""   # "" | "down" (sitting down) | "sat" | "up" (getting up)
var _idle_time: float = 0.0
var _once: String = ""      # a one-shot clip playing (lever, talk, radio, crouch)
var _clip_left: float = 0.0  # seconds left of the one-shot or sit/stand clip (timed, not polled)
var _shift: Tween


func _ready() -> void:
	_model = CitySet.MARA.instantiate() as Node3D
	add_child(_model)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if not players.is_empty() else null
	if _anim:
		var extra := EXTRA.instantiate()
		var source := extra.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		_anim.add_animation_library("x", source.get_animation_library(""))
		extra.free()
	for clip in LOOPS:
		if _anim and _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# A solid body so the player walks around her, not through her.
	_body = AnimatableBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.65
	shape.shape = capsule
	shape.position.y = 0.83
	_body.add_child(shape)
	add_child(_body)
	_flashlight = SpotLight3D.new()
	_flashlight.light_color = Color(1.0, 0.92, 0.8)
	_flashlight.light_energy = 3.0
	_flashlight.spot_range = 7.0
	_flashlight.spot_angle = 22.0
	_flashlight.shadow_enabled = true
	_flashlight.visible = false
	_attach_to_hand(_flashlight)
	global_position = SPOTS["home"]["pos"]
	_face(SPOTS["home"]["face"])
	_play("Idle")


## The flashlight rides on her right hand when the rig has one; otherwise at chest height.
func _attach_to_hand(light: Node3D) -> void:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var sk := skeletons[0] as Skeleton3D
		for i in sk.get_bone_count():
			var bone := sk.get_bone_name(i).to_lower()
			if bone.contains("hand") and (bone.contains("right") or bone.ends_with("_r") or bone.begins_with("r")):
				var attach := BoneAttachment3D.new()
				attach.bone_name = sk.get_bone_name(i)
				sk.add_child(attach)
				attach.add_child(light)
				light.rotation_degrees = Vector3(0, 180, 0)
				return
	light.position = Vector3(0.15, 1.2, 0.2)
	light.rotation_degrees = Vector3(-15, 180, 0)
	_model.add_child(light)


func _process(delta: float) -> void:
	var sim := Sim.sim
	if sim == null:
		return
	var condition := sim.mara_condition()
	var task_id := str(sim.task.get("id", ""))
	_flashlight.visible = task_id == "follow_cable" or (_going == "archive")
	var want := _at if condition == "asleep" else _wanted_spot(sim, task_id)
	if _sitting != "":
		_seated(delta, condition, want, sim.eco_active)
		return
	if condition == "asleep":
		if _at == "home" and _path.is_empty():
			_sit_down()   # nods off in her chair
		else:
			_play("Idle", 0.3)   # dozing on her feet, slow breathing
		return
	if _path.is_empty() and want != _at:
		_start_walk(want)
	if not _path.is_empty():
		_walk(delta, condition == "drowsy")
		return
	if _once != "":
		_clip_left -= delta
		if _clip_left > 0.0:
			return
		_once = ""
	# At a spot: reach for the lever once per errand at the panel, crouch over the cable once in
	# the archive, look up at the Eco; at home, sit down after a while.
	if _at == "panel" and task_id != "" and task_id != _acted_on:
		_acted_on = task_id
		_play_once("open_door")
	elif _at == "archive" and task_id == "follow_cable":
		if _crouched_for != task_id:
			_crouched_for = task_id
			_play_once("x/Female_Crouch_Pick_Up_Place_Side")
		else:
			_play("Short_Breathe_and_Look_Around")
	elif sim.eco_active:
		_play("x/Alert")
	elif _at == "home":
		_idle_time += delta
		if _idle_time >= SIT_AFTER:
			_sit_down()
		else:
			_play("Idle")
	else:
		_play("Idle")


## Hellem on the intercom (she is in the station): at the panel she answers on the radio clipped
## to her jacket; at home, by the player, she talks with her hands.
func on_line(key: String, _audible: bool) -> void:
	if key.begins_with("m02.teo") or not _path.is_empty() or _sitting != "" or _once != "":
		return
	_play_once("x/Talk_with_Hands_Open" if _at == "home" else "x/Phone_Call_Gesture")


func _sit_down() -> void:
	_sitting = "down"
	_play_timed("x/Sit_to_Stand_Transition_F", 1.2, true)


func _seated(delta: float, condition: String, want: String, eco: bool) -> void:
	_clip_left -= delta
	match _sitting:
		"down":
			if _clip_left <= 0.0:
				_sitting = "sat"
		"sat":
			if want != "home" or (eco and condition == "ok"):
				_sitting = "up"
				_play_timed("x/Sit_to_Stand_Transition_F", 1.5)
			else:
				_play("x/Chair_Sit_Idle_F" if condition == "ok" else "x/Sit_and_Doze_Off")
		"up":
			if _clip_left <= 0.0:
				_sitting = ""
				_idle_time = 0.0
				_play("Idle")


## Plays a clip that is not looped and notes how long it lasts at that speed.
func _play_timed(clip: String, speed: float = 1.0, backwards: bool = false) -> void:
	_play(clip, speed, backwards)
	_clip_left = _anim.get_animation(clip).length / speed if _anim and _anim.has_animation(clip) else 0.0


func _wanted_spot(sim: Simulation, task_id: String) -> String:
	if task_id != "":
		return TASK_SPOT.get(task_id, "panel")
	if not sim.power.feeder_on.get("B", true) and not sim.power.reclose_left.has("B"):
		return "panel"   # holding the city link open
	return "home"


func _start_walk(to: String) -> void:
	var path := PackedVector3Array()
	path.append(global_position)
	for p in LEGS[_at]:
		path.append(p)
	var back: Array = (LEGS[to] as Array).duplicate()
	back.reverse()
	for p in back:
		path.append(p)
	_path = path
	_leg = 0
	_going = to
	_acted_on = ""
	_idle_time = 0.0


func _walk(delta: float, drowsy: bool) -> void:
	var speed := DROWSY_SPEED if drowsy else WALK_SPEED
	var slow_search := _going == "archive" and str(Sim.sim.task.get("id", "")) == "follow_cable"
	if slow_search:
		speed = minf(speed, 0.7)
	var remaining := speed * delta
	while remaining > 0.0 and _leg < _path.size() - 1:
		var target := _path[_leg + 1]
		var to := target - global_position
		to.y = 0.0
		var dist := to.length()
		if dist <= remaining:
			global_position = target
			remaining -= dist
			_leg += 1
		else:
			global_position += to / dist * remaining
			remaining = 0.0
			_face(to)
	if _leg >= _path.size() - 1:
		_path = PackedVector3Array()
		_at = _going
		_going = ""
		_face(SPOTS[_at]["face"])
		_play("Idle")
		return
	_play("Injured_Walk" if drowsy else ("Walk_Slowly_and_Look_Around" if slow_search else "Walking_Woman"))
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.95 / speed * 0.55
		AudioDirector.play_at("step", global_position + Vector3(0, 0.05, 0), get_parent(), -14.0, randf_range(0.9, 1.08))


func _face(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.01:
		return
	rotation.y = atan2(flat.x, flat.z)   # the model faces +Z


func _play(clip: String, speed: float = 1.0, backwards: bool = false) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed
	var key := clip + ("<" if backwards else "")
	if key != _clip:
		const BLEND := 0.35
		if backwards:
			_anim.play_backwards(clip, BLEND)
		else:
			_anim.play(clip, BLEND)
		_clip = key
		# Slide the model to this clip's offset over the cross-fade, so the hips do not jump.
		if _shift:
			_shift.kill()
		_shift = create_tween()
		_shift.tween_property(_model, "position", CLIP_OFFSET.get(clip, Vector3.ZERO), BLEND)


func _play_once(clip: String) -> void:
	if _anim and _anim.has_animation(clip):
		_play_timed(clip)
		_once = clip
		_idle_time = 0.0
