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
## The ground each clip covers at its own speed, measured from the planted foot (13/10 finishing
## audit: with 1.35 and 3.4 assumed, the feet slid ~1 m/s under a walking player).
const WALK_SPEED_REF := 0.70
const RUN_SPEED_REF := 4.24
const HEAD_BONES := ["Head", "neck"]
const LAYER_FIRST_PERSON := 11   # seen only from inside the head (the player's camera)
const LAYER_THIRD_PERSON := 12   # seen by every other camera
const ALL_LAYERS := 0xFFFFF
## The flashlight (Allan, 13/10: "only the light shows, no flashlight in the hand"): switched on, the
## right arm comes up and holds it in front, low on the right of the view, aimed where the eyes
## look; the beam leaves its lens, and switches on once it is up. The hand closes round its barrel
## (palm to the left, thumb up): two-bone IK to the grip, then the hand turned along the barrel.
const FLASHLIGHT_MODEL := preload("res://assets/models/props/flashlight.glb")
## The fist in the camera's space (the elbow bent): to the right, 27 cm ahead, and low enough that
## the flashlight's head shows at 70 % of the way from the middle of the view to its bottom edge,
## whatever the field of view (13/10 finishing audit: at -0.3 it was below the frame, only its beam
## showed). LENS_AHEAD: the lens, ahead of the fist along the barrel.
const GRIP_SIDE := 0.17
const GRIP_AHEAD := 0.27
const LENS_AHEAD := 0.15
const HAND_LAG := 11.0                          # how quickly the hand catches up with the eyes (1/s)
## The right glove's fingers and thumb (HandRig, measured on the operator's rest pose, cm in the hand
## bone's space): knuckles 14.8 cm out, the fingers' middle joint 3.4 cm on, the thumb standing off
## the palm's side; closed round the flashlight's barrel (2.4 cm radius, a thick glove).
const GLOVE := {"knuckle": 14.8, "mid": 3.4, "across": -2.5, "depth": -0.3, "thumb": [9.0, 15.5, 1.0, 3.0],
	"thumb_base": [10.0, 3.0, 2.0], "curl": [82.0, 78.0], "thumb_turn": [-100.0, 20.0, 50.0]}
## Where the barrel runs through the closed fist, in the hand's space (cm): across the palm (along
## the thumb's side), just under the knuckles, against the palm's face.
const FIST := Vector3(-2.0, 13.4, 5.3)   # (towards the thumb, along the fingers, out of the palm)
const CURL_REST := Vector2(10.0, 12.0)
const THUMB_REST := 0.1
const RAISE := 3.2                              # how fast the arm comes up (1 / seconds)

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
var _head_avg_set: bool = false
var _hold: float = 0.0          # 0 arm down … 1 holding the flashlight up
var _grip_target: Node3D        # the wrist's IK target and the elbow's pole (world space)
var _grip_pole: Node3D
var _iks: Array[TwoBoneIK3D] = []
var _aims: Array[GripAim] = []
var _lamps: Array[Node3D] = []   # the flashlight in each copy's right hand (first person, others)
var _lens := Vector3.ZERO        # the lens on the model, in its own space (the beam starts here)
var _gloves: Array = []          # per copy: [skeleton, finger bone ids] (HandRig)
var _glass: Array[MeshInstance3D] = []   # the lens glass, lit while the beam is on
var _grip_world := Vector3.INF   # where the hand is (it trails the eyes a little)
var _aim_world := Vector3.FORWARD


func _ready() -> void:
	_visible_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true)
	_shadow_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_ON, false)
	_skeleton = _visible_body.find_children("*", "Skeleton3D", true, false)[0]
	_head_bone = _skeleton.find_bone("Head")
	_grip_target = Node3D.new()
	_grip_target.top_level = true
	add_child(_grip_target)
	_grip_pole = Node3D.new()
	_grip_pole.top_level = true
	add_child(_grip_pole)
	for body in [_visible_body, _shadow_body]:
		_arm_hold(body as Node3D, body == _visible_body)
	_play(IDLE, 1.0)


## The right arm's grip on the flashlight, in one copy of the body: IK, the hand's turn, and the
## flashlight itself on the hand (on that copy's render layer; the others' copy casts its shadow).
func _arm_hold(body: Node3D, first_person: bool) -> void:
	var sk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ik := TwoBoneIK3D.new()
	sk.add_child(ik)
	ik.set_setting_count(1)
	ik.set_root_bone_name(0, "RightArm")
	ik.set_middle_bone_name(0, "RightForeArm")
	ik.set_end_bone_name(0, "RightHand")
	ik.set_target_node(0, ik.get_path_to(_grip_target))
	ik.set_pole_node(0, ik.get_path_to(_grip_pole))
	ik.influence = 0.0
	_iks.append(ik)
	var aim := GripAim.new()
	sk.add_child(aim)
	aim.influence = 0.0
	_aims.append(aim)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mi.skin:
			_gloves.append([sk, HandRig.split(mi, sk, {"Right": GLOVE}).get("Right", [])])
			break
	var attach := BoneAttachment3D.new()
	attach.bone_name = "RightHand"
	sk.add_child(attach)
	var lamp := FLASHLIGHT_MODEL.instantiate() as Node3D
	var box := Kit._local_aabb(lamp)
	var unit := 1.0 / sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 100.0
	# In the hand bone's space: the barrel through the fist across the palm (along the thumb's
	# side), its lens out past the thumb, gripped at the barrel's rear (its head clear of the fist).
	var ax := HandRig.axes(sk, "Right")
	var f: Vector3 = ax[0]
	var palm: Vector3 = ax[1]
	var thumb: Vector3 = ax[2]
	var b := Basis(-thumb, palm, (-thumb).cross(palm))   # the model's −X (its lens) towards the thumb
	var grip := (Kit.section(lamp, 0.62)["center"] as Vector3) * lamp.scale
	var at := thumb * FIST.x + f * FIST.y + palm * FIST.z   # (centimetres, as the skeleton)
	lamp.transform = Transform3D(b * Basis.from_scale(lamp.scale * unit), at - b * (grip * unit))
	attach.add_child(lamp)
	for mi in lamp.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1 << ((LAYER_FIRST_PERSON if first_person else LAYER_THIRD_PERSON) - 1)
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lamp.visible = false
	_lamps.append(lamp)
	var head := Kit.section(lamp, 0.02)
	_lens = Vector3(box.position.x, (head["center"] as Vector3).y, (head["center"] as Vector3).z)
	# Its glass: a lit disc just inside the rim, facing out of the lens (−X).
	var glass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(head["radius"]) * 0.78
	disc.bottom_radius = disc.top_radius
	disc.height = 0.002
	glass.mesh = disc
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(1.0, 0.96, 0.86)
	glass.material_override = lit
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.layers = lamp.find_children("*", "MeshInstance3D", true, false)[0].layers if lamp.get_child_count() > 0 else 1
	glass.position = _lens + Vector3(0.004 / maxf(lamp.scale.x, 0.001), 0, 0)
	glass.rotation_degrees.z = 90.0   # its flat faces along X
	glass.visible = false
	lamp.add_child(glass)
	_glass.append(glass)


## Called by the player every frame: `on` raises the arm with the flashlight (or lowers it), aimed
## along the camera.
func hold_light(cam: Transform3D, fov: float, room: float, on: bool, delta: float) -> void:
	_hold = move_toward(_hold, 1.0 if on else 0.0, RAISE * delta)
	var eased := _hold * _hold * (3.0 - 2.0 * _hold)
	var right := cam.basis.x
	# `room`: how far ahead of the eyes is free (a wall): the fist comes back towards the chest so
	# the flashlight stops 5 cm short of it, never through it.
	var ahead := clampf(room - 0.05 - LENS_AHEAD, 0.1, GRIP_AHEAD)
	var down := tan(deg_to_rad(fov * 0.5 * 0.7)) * (ahead + LENS_AHEAD)
	# The hand trails the eyes a little (a turn of the head leads, the hand and beam follow).
	var want := cam * Vector3(GRIP_SIDE, -down, -ahead)
	var follow := 1.0 - exp(-HAND_LAG * delta)
	_grip_world = want if _grip_world == Vector3.INF else _grip_world.lerp(want, follow)
	_aim_world = _aim_world.slerp(-cam.basis.z, follow).normalized()
	var fwd := _aim_world
	var grip := _grip_world
	# The fist round the barrel, the barrel pointing ahead: the hand's thumb side forward, its
	# fingers' base down and in, its palm up and in; the wrist up and to the right of the barrel,
	# where the forearm comes from.
	var fingers := -cam.basis.y * 0.75 - right * 0.65
	fingers = (fingers - fwd * fingers.dot(fwd)).normalized()
	var palm := fwd.cross(fingers)
	_grip_target.global_position = grip - (fwd * FIST.x + fingers * FIST.y + palm * FIST.z) * 0.01
	_grip_pole.global_position = grip + right * 0.45 - cam.basis.y * 0.45 + fwd * 0.05   # elbow out and down
	for glove: Array in _gloves:
		if not (glove[1] as Array).is_empty():
			HandRig.pose(glove[0], glove[1], "Right", GLOVE, eased, CURL_REST, THUMB_REST)
	for i in _iks.size():
		_iks[i].influence = eased
		_aims[i].influence = eased
		_aims[i].fingers = fingers
		_aims[i].palm = palm
		_lamps[i].visible = _hold > 0.0 and _visible_body.visible
		_glass[i].visible = on and _hold >= 1.0


## The arm is up and the flashlight in front: the beam can come on.
func light_ready() -> bool:
	return _hold >= 1.0 and _visible_body.visible


## The beam's place and direction: out of the lens of the flashlight in the first-person hand.
func lens() -> Transform3D:
	var model := _lamps[0]
	var at := model.global_transform * _lens
	var along := (at - model.global_transform * (_lens + Vector3(1, 0, 0))).normalized()
	return Transform3D(Basis.looking_at(along, Vector3.UP), at)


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
	if _settle <= 0.0 or not _head_avg_set:   # (a night starts standing still: from where the head is)
		_head_avg = local
		_head_avg_set = true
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


## After the IK: turns the right hand so its fingers run along `fingers` and its palm faces `palm`
## (world): closed round the flashlight's barrel. The rig has no finger bones (thick gloves).
class GripAim:
	extends SkeletonModifier3D

	var fingers := Vector3.FORWARD
	var palm := Vector3.LEFT
	var _rest_palm := Vector3.ZERO

	func _process_modification_with_delta(_delta: float) -> void:
		_aim()

	func _process_modification() -> void:
		_aim()

	func _aim() -> void:
		var sk := get_skeleton()
		var bone := sk.find_bone("RightHand") if sk else -1
		if bone < 0:
			return
		if _rest_palm == Vector3.ZERO:
			var rest := sk.get_bone_global_rest(bone).basis.orthonormalized()
			_rest_palm = rest.inverse() * Vector3(1, 0, 0)
			_rest_palm = (_rest_palm - Vector3.UP * _rest_palm.dot(Vector3.UP)).normalized()
		var to_skel := sk.global_transform.basis.inverse()
		var want_a := (to_skel * fingers).normalized()
		var want_b := (to_skel * palm).normalized()
		want_b = (want_b - want_a * want_b.dot(want_a)).normalized()
		if want_b.length() < 0.5:
			return
		var a := Vector3.UP
		var target := Basis(want_a, want_b, want_a.cross(want_b)) * Basis(a, _rest_palm, a.cross(_rest_palm)).inverse()
		var pose := sk.get_bone_global_pose(bone)
		pose.basis = Basis(target.get_rotation_quaternion()).scaled(pose.basis.get_scale())
		sk.set_bone_global_pose(bone, pose)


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
