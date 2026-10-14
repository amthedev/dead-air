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
## Standing: a calm idle facing ahead (Meshy library "Idle 9" on his rig, 14/10). Allan, 12/10: "o idle
## balança demais e ele não fica de frente, fica de lado meio torto" (the look-around clip turned the
## hips 21° and swayed 11 cm).
const IDLE := "x/Idle_9"
const IDLE_CLIP := preload("res://assets/animations/operator_idle.res")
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
const GRIP_BACK := -0.12   # the farthest the fist comes back (behind the eyes, at the chest)
const LOW_AT_WALL := 0.32   # pressed back, how far below the eyes the fist drops (the upper chest)
const SIDE_AT_WALL := 0.03   # and how far right of them (the forearm across the chest)
const SIDE_CLEAR := 0.25     # the fist's centre from a wall on its right (the wrist and sleeve are ~20 cm out)
const SPRING := 12.0         # how quickly the fist settles where it is going (1/s)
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
const SETTLE_OUT := 0.3   # seconds for the eyes to go from the steadied head back to the moving one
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
var _held := Vector3.INF         # where the fist is going, in the eyes' space (sprung)
var _held_v := Vector3.ZERO
var _lag := Quaternion.IDENTITY   # the eyes' turn as the hand follows it (a little behind)
var _lag_set: bool = false
var _hang := Vector3(0.22, 0.85, 0.0)   # the hanging right hand, in this body's space (from the clip)
var _room_last: float = -1.0
var _closing: float = 0.0        # how fast a wall ahead is coming (m/s)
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
func hold_light(cam: Transform3D, fov: float, room: float, side_room: float, on: bool, delta: float) -> void:
	_hold = move_toward(_hold, 1.0 if on else 0.0, RAISE * delta)
	var eased := _hold * _hold * (3.0 - 2.0 * _hold)
	var right := cam.basis.x
	# `room`: how far ahead of the eyes is free (a wall): the fist comes back so the lens stops 5 cm
	# short of it, never through it (13/10 playtest: 15 cm from a wall the lens was 10 cm inside
	# it, its beam lit the far side and the view went black). Pressed back it drops to the chest,
	# the forearm across it and the elbow out at its side, the flashlight's head below the view
	# (14/10 finishing audit: kept at the screen's height it rose to the cheek, the elbow winged
	# out at the shoulder and the head showed as a black blot at the edge of the view).
	# `side_room`: how far to the right is free (a wall alongside): the fist and the elbow keep in.
	# (walking up to a wall the fist starts back early enough to stop softly, not at the wall)
	if _room_last >= 0.0:
		_closing = lerpf(_closing, maxf((_room_last - room) / maxf(delta, 0.001), 0.0), minf(1.0, 8.0 * delta))
	_room_last = room
	var ahead := clampf(room - 0.05 - LENS_AHEAD - _closing * 0.12, GRIP_BACK, GRIP_AHEAD)
	var tight := (GRIP_AHEAD - ahead) / (GRIP_AHEAD - GRIP_BACK)   # 0 held out … 1 pressed back
	var side := minf(lerpf(GRIP_SIDE, SIDE_AT_WALL, tight), maxf(side_room - SIDE_CLEAR, SIDE_AT_WALL))
	# (in a corner, a wall alongside as well, it comes lower still: folded at the chest the elbow
	# had nowhere to go but out through the wall at the side)
	var cornered := clampf((0.45 - side_room) * 1.5, 0.0, 0.2)
	var down := lerpf(tan(deg_to_rad(fov * 0.5 * 0.7)) * (GRIP_AHEAD + LENS_AHEAD), LOW_AT_WALL + cornered, tight)
	# The fist goes there on a critically damped spring (no snap when a wall comes into view or
	# leaves it), in the eyes' space ...
	var target := Vector3(side, -down, -ahead)
	if _held == Vector3.INF:
		_held = target
	var x := _held - target
	var e := exp(-SPRING * delta)
	var lead := (_held_v + x * SPRING) * delta
	_held = target + (x + lead) * e
	_held_v = (_held_v - lead * SPRING) * e
	# ... never past the wall itself (the lens touching it) nor back behind the cheek.
	var limit := Vector3(maxf(side_room - SIDE_CLEAR + 0.03, SIDE_AT_WALL), 0.0, minf(LENS_AHEAD - room, -GRIP_BACK))
	if _held.z < limit.z or _held.z > -GRIP_BACK:
		_held.z = clampf(_held.z, limit.z, -GRIP_BACK)
		_held_v.z = 0.0
	if _held.x > limit.x:
		_held.x = limit.x
		_held_v.x = minf(_held_v.x, 0.0)
	# The hand trails the eyes a little as they turn (a turn of the head leads, the hand and beam
	# follow), but not as they move: it keeps with the body walking and running (14/10 finishing
	# audit: trailing in the world, a walk took it out of view and stopping shot it 25 cm on).
	# Held to the same limits.
	var follow := 1.0 - exp(-HAND_LAG * delta)
	var eyes := Quaternion(cam.basis.orthonormalized())
	_lag = eyes if not _lag_set else _lag.slerp(eyes, follow)
	_lag_set = true
	var now := Basis(eyes).inverse() * (Basis(_lag) * _held)
	now = Vector3(minf(now.x, limit.x), now.y, clampf(now.z, limit.z, -GRIP_BACK))
	var held_world := cam.origin + cam.basis * now
	# Raising it (or lowering it), the arm's target travels from where the hanging hand is up to
	# the grip, a little out in front of the body on the way as far as the room ahead allows; the
	# IK takes over the arm at the start of it (14/10 finishing audit: blending the clip's arm with
	# the IK's, the fist swung 35 cm forward through a wall when the flashlight was switched on or
	# off pressed to one).
	if _hold <= 0.0:
		_hang = global_transform.affine_inverse() * (_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("RightHand")).origin)
	var grip := (global_transform * _hang).lerp(held_world, eased)
	var on_way := cam.affine_inverse() * grip
	on_way.z = maxf(on_way.z - 0.1 * sin(PI * eased) * (1.0 - tight), limit.z)
	grip = cam * on_way
	_grip_world = grip
	_aim_world = -Basis(_lag).z
	var fwd := _aim_world
	# The fist round the barrel, the barrel pointing ahead: the hand's thumb side forward, its
	# fingers' base down and in, its palm up and in; the wrist up and to the right of the barrel,
	# where the forearm comes from. Pressed back, the hand turns palm up under the barrel, the
	# wrist below and to the right of it and the elbow down at the side (with the wrist level with
	# the fist it sat at the shoulder, and the elbow, undecided, swung out through a wall in a turn).
	var fingers := (-cam.basis.y * 0.75 - right * 0.65).lerp(cam.basis.y * 0.7 - right * 0.7, tight)
	fingers = (fingers - fwd * fingers.dot(fwd)).normalized()
	var palm := fwd.cross(fingers)
	_grip_target.global_position = grip - (fwd * FIST.x + fingers * FIST.y + palm * FIST.z) * 0.01
	# The elbow, from the shoulder: out and down, held out; pressed back, down at the side and a
	# little behind, by the ribs (taken from the grip, with the wrist under the shoulder it was no
	# direction at all, and the turning clip's shoulder moving about swung the elbow in behind the
	# back or out through a wall). A wall alongside keeps it in, 12 cm off.
	var shoulder := cam.affine_inverse() * (_skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("RightArm")).origin)
	var pole := shoulder + Vector3(0.3, -0.4, 0.0).lerp(Vector3(0.18, -0.25, 0.15), tight)   # (the eyes' space)
	pole.x = minf(pole.x, side_room - 0.12)
	_grip_pole.global_position = cam * pole
	for glove: Array in _gloves:
		if not (glove[1] as Array).is_empty():
			HandRig.pose(glove[0], glove[1], "Right", GLOVE, eased, CURL_REST, THUMB_REST)
	for i in _iks.size():
		_iks[i].influence = minf(eased * 4.0, 1.0)
		_aims[i].influence = eased
		_aims[i].fingers = fingers
		_aims[i].palm = palm
		_lamps[i].visible = _hold > 0.0 and _visible_body.visible
		_glass[i].visible = on and _hold >= 1.0


## The flashlight is in the visible hand (up, or on its way up or down): its lens can carry the beam.
func holding() -> bool:
	return _hold > 0.0 and _visible_body.visible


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
	if not ap.has_animation_library("x"):
		var lib := AnimationLibrary.new()
		lib.add_animation("Idle_9", IDLE_CLIP)
		ap.add_animation_library("x", lib)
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
			_settle = move_toward(_settle, 0.0, delta / SETTLE_OUT)
		else:
			_play(IDLE, 1.0)
			_settle = move_toward(_settle, 1.0, delta)
		_leg_yaw = lerp_angle(_leg_yaw, 0.0, 8.0 * delta)
	else:
		_settle = move_toward(_settle, 0.0, delta / SETTLE_OUT)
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
