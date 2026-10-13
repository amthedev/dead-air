class_name PlayerBody
extends Node3D
## Full-body first person (Allan: "I have to control a real body"): looking down shows the legs and
## feet, the body casts a real shadow, and idle / walk / run clips blend with the speed.
##
## Two copies of the rigged model share one animation state, told apart by render layer:
##   • the first-person body (layer 11), with the head and neck collapsed (the camera sits inside
##     the head): only the player's own camera draws it;
##   • the whole body (layer 12): every other camera draws it (the robot's camera, dev and trailer
##     cameras: they use others_mask()), and it casts the shadow, head included.
## The legs turn towards the direction of travel (strafing, backing up) within ±75°.
## The operator (Meshy: concept → image-to-3d → rig → 10 clips): grey-green coveralls, vest, thick
## work gloves (the rig has no finger bones), boots. Turning on the spot shuffles the feet.

const BODY_SCENE := preload("res://assets/models/characters/operator.glb")
## Standing still: a calm breathing idle, feet side by side, facing front. (The rig's "Idle" is a
## guard stance: feet half a metre apart front to back, hips turned 43° and the torso swinging
## from −56° to +99° every four seconds — Allan: "it sways too much and stands sideways".)
const IDLE := "Long_Breathe_and_Look_Around"
const WALK := "Casual_Walk"
const RUN := "Run_02"
const TURN_LEFT := "Idle_Turn_Left"
const TURN_RIGHT := "Idle_Turn_Right"
const WALK_SPEED_REF := 1.35     # m/s the walk clip was authored at
const RUN_SPEED_REF := 3.4
const HEAD_BONES := ["Head", "neck"]
const LAYER_FIRST_PERSON := 11   # seen only from inside the head (the player's camera)
const LAYER_THIRD_PERSON := 12   # seen by every other camera
const ALL_LAYERS := 0xFFFFF

var _visible_body: Node3D
var _shadow_body: Node3D
var _players: Array[AnimationPlayer] = []
var _head_bone: int = -1
var _skeleton: Skeleton3D
var _clip: String = ""
var _leg_yaw: float = 0.0
var _last_yaw: float = 0.0
var _turn_rate: float = 0.0
var _settle: float = 0.0       # 0 while moving … 1 after standing still a moment
var _head_avg: Vector3         # where the head sits on average while standing (this node's space)


func _ready() -> void:
	_visible_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true)
	_shadow_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_ON, false)
	_skeleton = _visible_body.find_children("*", "Skeleton3D", true, false)[0]
	_head_bone = _skeleton.find_bone("Head")
	_play(IDLE, 1.0)


func _make_body(shadow_mode: int, hide_head: bool) -> Node3D:
	var body := BODY_SCENE.instantiate() as Node3D
	body.rotation_degrees.y = 180.0   # model faces +Z; the player looks down −Z
	add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = shadow_mode
		(mi as MeshInstance3D).layers = 1 << ((LAYER_FIRST_PERSON if hide_head else LAYER_THIRD_PERSON) - 1)
	var ap := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip in [IDLE, WALK, RUN, TURN_LEFT, TURN_RIGHT]:
		ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_players.append(ap)
	var skel := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skel.add_child(ArmRelax.new())
	if hide_head:
		var sk := skel
		var hider := HeadHider.new()
		hider.bones = HEAD_BONES
		sk.add_child(hider)
	return body


## At a console the camera leaves the head, so the body steps aside (ConsoleArms shows the arms
## there). Its shadow goes too: it would be cast from where the player stood, not from the console.
func show_body(on: bool) -> void:
	_visible_body.visible = on
	_shadow_body.visible = on


## Cull mask for the player's own camera: everything but the whole body.
static func first_person_mask() -> int:
	return ALL_LAYERS & ~(1 << (LAYER_THIRD_PERSON - 1))


## Cull mask for any other camera in the station's world: everything but the headless body.
static func others_mask() -> int:
	return ALL_LAYERS & ~(1 << (LAYER_FIRST_PERSON - 1))


## Called by the player every physics frame with its velocity in local space (x right, z back).
func drive(local_velocity: Vector3, delta: float) -> void:
	var flat := Vector2(local_velocity.x, local_velocity.z)
	var speed := flat.length()
	# How fast the player turns on the spot (radians per second), from the body's facing.
	var yaw := global_rotation.y
	var yaw_rate := angle_difference(_last_yaw, yaw) / maxf(delta, 0.0001)
	_last_yaw = yaw
	_turn_rate = lerpf(_turn_rate, yaw_rate, minf(1.0, 10.0 * delta))
	if speed < 0.15:
		if absf(_turn_rate) > 1.2:   # turning in place: the feet shuffle round
			_play(TURN_LEFT if _turn_rate > 0.0 else TURN_RIGHT, clampf(absf(_turn_rate) / 2.5, 0.7, 1.6))
			_settle = 0.0
		else:
			_play(IDLE, 1.0)
			_settle = move_toward(_settle, 1.0, delta)
		_leg_yaw = lerp_angle(_leg_yaw, 0.0, 8.0 * delta)
	else:
		_settle = 0.0
		var backwards := flat.y > 0.1
		var dir := -flat if backwards else flat
		var target := clampf(atan2(-dir.x, -dir.y), deg_to_rad(-75.0), deg_to_rad(75.0))
		_leg_yaw = lerp_angle(_leg_yaw, target, 8.0 * delta)
		var sign := -1.0 if backwards else 1.0
		if speed > 2.7:
			_play(RUN, sign * speed / RUN_SPEED_REF)
		else:
			_play(WALK, sign * speed / WALK_SPEED_REF)
	for body in [_visible_body, _shadow_body]:
		(body as Node3D).rotation.y = PI + _leg_yaw


## World position of the head bone (eyes), for the camera.
func head_position() -> Vector3:
	if _head_bone < 0:
		return global_position + Vector3(0, 1.62, 0)
	return (_skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone)).origin


## The head for the eyes. Standing still, most of the idle's slow sway is taken out (the body still
## breathes and looks around; the view should not wander with it). Walking, the full natural bob.
func steady_head_position(delta: float) -> Vector3:
	var local := global_transform.affine_inverse() * head_position()
	if _settle <= 0.0:
		_head_avg = local
	else:
		_head_avg = _head_avg.lerp(local, minf(1.0, delta / 6.0))
	var keep := 1.0 - 0.75 * _settle
	var y := lerpf(_head_avg.y, local.y, 1.0 - 0.5 * _settle)
	return global_transform * Vector3(lerpf(_head_avg.x, local.x, keep), y, lerpf(_head_avg.z, local.z, keep))


func _play(clip: String, speed_scale: float) -> void:
	for ap in _players:
		if clip != _clip:
			ap.play(clip, 0.25)
		ap.speed_scale = speed_scale
	_clip = clip


## Collapses the head and neck of the visible body so the camera, inside the head, never sees
## the inside of the face. Runs after the animation each frame.
class HeadHider:
	extends SkeletonModifier3D

	var bones: Array = []

	func _process_modification_with_delta(_delta: float) -> void:
		_hide()

	func _process_modification() -> void:
		_hide()

	func _hide() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for name in bones:
			var i := sk.find_bone(name)
			if i >= 0:
				sk.set_bone_pose_scale(i, Vector3.ONE * 0.001)


## The clips hold the arms a little away from the body (they were made on an A-pose rig); seen from
## the eyes that reads as reaching. This turns the upper arms in towards the body, on both copies.
class ArmRelax:
	extends SkeletonModifier3D

	var degrees: float = 14.0

	func _process_modification_with_delta(_delta: float) -> void:
		_relax()

	func _process_modification() -> void:
		_relax()

	func _relax() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for spec in [["LeftArm", -1.0], ["RightArm", 1.0]]:
			var i := sk.find_bone(spec[0])
			if i < 0:
				continue
			# Rotate about the body's facing axis (the model faces its own +Z), expressed in the
			# bone's parent space: model -> skeleton node -> parent bone.
			var model := sk.get_parent() as Node3D
			while model and not model.get_parent() is PlayerBody:
				model = model.get_parent() as Node3D
			var facing := model.global_transform.basis.z if model else Vector3.BACK
			var in_skeleton := sk.global_transform.basis.inverse() * facing
			var parent := sk.get_bone_parent(i)
			var to_parent := sk.get_bone_global_pose(parent).basis.inverse() if parent >= 0 else Basis()
			var axis := (to_parent * in_skeleton).normalized()
			var q := Quaternion(axis, deg_to_rad(degrees) * float(spec[1]))
			sk.set_bone_pose_rotation(i, q * sk.get_bone_pose_rotation(i))
