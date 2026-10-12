class_name PlayerBody
extends Node3D
## Full-body first person (Allan: "I have to control a real body"): looking down shows the legs and
## feet, the body casts a real shadow, and idle / walk / run clips blend with the speed.
##
## Two copies of the rigged model share one animation state:
##   • the visible body, with the head and neck collapsed (the camera sits inside the head);
##   • a shadow-only body, complete, so the shadow on the floor has a head.
## The legs turn towards the direction of travel (strafing, backing up) within ±75°.
## TEMPORARY MODEL: the operator body is generated after the 11/11 credit renewal (≈70 credits);
## swapping BODY_SCENE is all that changes.

const BODY_SCENE := preload("res://assets/models/characters/mara.glb")
const RUN_CLIPS := preload("res://assets/animations/body_running.glb")
const IDLE := "Idle"
const WALK := "Walking_Woman"
const RUN := "body/run"
const WALK_SPEED_REF := 1.35     # m/s the walk clip was authored at
const RUN_SPEED_REF := 3.4
const HEAD_BONES := ["Head", "neck"]

var _visible_body: Node3D
var _shadow_body: Node3D
var _players: Array[AnimationPlayer] = []
var _head_bone: int = -1
var _skeleton: Skeleton3D
var _clip: String = ""
var _leg_yaw: float = 0.0


func _ready() -> void:
	_visible_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true)
	_shadow_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, false)
	_skeleton = _visible_body.find_children("*", "Skeleton3D", true, false)[0]
	_head_bone = _skeleton.find_bone("Head")
	_play(IDLE, 1.0)


func _make_body(shadow_mode: int, hide_head: bool) -> Node3D:
	var body := BODY_SCENE.instantiate() as Node3D
	body.rotation_degrees.y = 180.0   # model faces +Z; the player looks down −Z
	add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = shadow_mode
		(mi as MeshInstance3D).set_layer_mask_value(2, true)
	var ap := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_add_run_clip(ap)
	for clip in [IDLE, WALK]:
		ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_players.append(ap)
	if hide_head:
		var sk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var hider := HeadHider.new()
		hider.bones = HEAD_BONES
		sk.add_child(hider)
	return body


func _add_run_clip(ap: AnimationPlayer) -> void:
	var src := RUN_CLIPS.instantiate()
	var src_ap := src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var anim := src_ap.get_animation(src_ap.get_animation_list()[0]).duplicate() as Animation
	anim.loop_mode = Animation.LOOP_LINEAR
	var lib := AnimationLibrary.new()
	lib.add_animation("run", anim)
	ap.add_animation_library("body", lib)
	src.free()


## Called by the player every physics frame with its velocity in local space (x right, z back).
func drive(local_velocity: Vector3, delta: float) -> void:
	var flat := Vector2(local_velocity.x, local_velocity.z)
	var speed := flat.length()
	if speed < 0.15:
		_play(IDLE, 1.0)
		_leg_yaw = lerp_angle(_leg_yaw, 0.0, 8.0 * delta)
	else:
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
