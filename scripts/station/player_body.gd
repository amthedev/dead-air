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
const IDLE := "Idle_9"
const WALK := "Casual_Walk"
const RUN := "Run_02"
const TURN_LEFT := "Idle_Turn_Left"
const TURN_RIGHT := "Idle_Turn_Right"
## His poses with the flashlight (Meshy text-to-motion on his rig, 15/10): held up in front, the
## elbow at his ribs and the fist forward; and switched off, hanging at his side.
const POSES := {
	"TORCH_IDLE": "res://assets/animations/pose_op_torch_idle.res",
	"TORCH_WALK": "res://assets/animations/pose_op_torch_walk.res",
	"TORCH_TURN_LEFT": "res://assets/animations/pose_op_torch_turn_left.res",
	"TORCH_TURN_RIGHT": "res://assets/animations/pose_op_torch_turn_right.res",
	"LOW_IDLE": "res://assets/animations/pose_op_torch_low_idle.res",
	"LOW_WALK": "res://assets/animations/pose_op_torch_low_walk.res",
	"TORCH_UP": "res://assets/animations/pose_op_torch_up.res",
}
## Seen from his own eyes the flashlight held at his chest is under the view (Allan, 13/10: "only the
## light shows, no flashlight in the hand"): the first-person body holds it up at his shoulder (the
## right arm of TORCH_UP, his Meshy pose with the fist raised there) in each of the held poses.
const FIRST_PERSON_ARM := {"TORCH_IDLE": "TORCH_IDLE_1P", "TORCH_WALK": "TORCH_WALK_1P",
	"TORCH_TURN_LEFT": "TORCH_TURN_LEFT_1P", "TORCH_TURN_RIGHT": "TORCH_TURN_RIGHT_1P"}
const POSE_CLIP := "retarget_clip"
const SCREEN_LOW := 0.55      # first person: the fist this far from the middle of the view to its bottom edge
const VIEW_SIDE := 0.16       # and this far to the right of the eyes (m)
const VIEW_AHEAD := 0.34      # and ahead of them
const VIEW_SHIFT_MAX := 0.3   # the most the first-person arm is moved to get there (m)
const VIEW_EASE := 10.0       # 1/s
const VIEW_LEVEL := Vector2(0.35, 0.7)   # looking down (the sine of the angle) from where to where the move fades
const POSE_BLEND := 0.35     # seconds from one pose to the next (the arm moves there, never a cut)
const STOP_BLEND := 0.55     # and from a walk or a run to standing, as he slows to a stop
const RUN_UP := 2.9          # m/s: faster than this he runs
const RUN_DOWN := 2.4        # slower than this, he walks again
const ROOM_DOWN := 0.3       # metres free ahead of the eyes below which the flashlight comes down
const ROOM_UP_AGAIN := 0.42  # and above which it goes up again
const TORCH_WALK_SPEED_REF := 1.48   # (the walk under it is LOW_WALK's)
const LOW_WALK_SPEED_REF := 1.48     # the ground his walk covers at its own speed (m/s, from the hips)
static var _libraries := {}
## The ground each clip covers at its own speed, measured from the planted foot (13/10 finishing
## audit: with 1.35 and 3.4 assumed, the feet slid ~1 m/s under a walking player).
const WALK_SPEED_REF := 0.70
const RUN_SPEED_REF := 4.24
const HEAD_BONES := ["Head", "neck"]
const LAYER_FIRST_PERSON := 11   # seen only from inside the head (the player's camera)
const LAYER_THIRD_PERSON := 12   # seen by every other camera
const ALL_LAYERS := 0xFFFFF
## The flashlight (Allan, 13/10: "only the light shows, no flashlight in the hand"): always in his
## right fist (modelled closed round a handle), through it along the fist's hole; the clips hold it
## up in front or let it hang (POSES). The beam leaves its lens, aimed where the eyes look.
const FLASHLIGHT_MODEL := preload("res://assets/models/props/flashlight_angle.glb")   # (an angle head: the fists hold up with the thumb up)
## LENS_AHEAD: the lens, ahead of the fist along the barrel.
const LENS_AHEAD := 0.15
## How far the wrist tips the flashlight beyond the turn about its barrel to aim the lens.
const TILT_MAX := deg_to_rad(24.0)
## The right glove's fingers and thumb (HandRig, measured on the operator's rest pose, cm in the hand
## bone's space): knuckles 14.8 cm out, the fingers' middle joint 3.4 cm on, the thumb standing off
## the palm's side; closed round the flashlight's barrel (2.4 cm radius, a thick glove).
const GLOVE := {"knuckle": 14.8, "mid": 3.4, "across": -2.5, "depth": -0.3, "thumb": [9.0, 15.5, 1.0, 3.0],
	"thumb_base": [10.0, 3.0, 2.0], "curl": [82.0, 78.0], "thumb_turn": [-100.0, 20.0, 50.0]}
## Where the barrel runs through the closed fist, in the hand's space (cm): across the palm (along
## the thumb's side), just under the knuckles, against the palm's face.
const FIST := Vector3(-1.5, 11.5, 0.5)   # (towards the thumb, along the fingers, out of the palm): the middle of the modelled fist
const CURL_REST := Vector2(10.0, 12.0)
const THUMB_REST := 0.1
const SETTLE_OUT := 0.3   # seconds for the eyes to go from the steadied head back to the moving one

var _visible_body: Node3D
var _shadow_body: Node3D
var _view_arm: Node3D   # the first-person right arm, its own copy (moved whole into the view; see _frame_arm)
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
var _lit: bool = false          # the flashlight held up (on, with room ahead)
var _blend := 0.35              # the crossfade into the next clip
var _running: bool = false
var _view_shift := Vector3.ZERO   # the first-person body's move to bring the fist into the view (this node's space, eased)
var _lamp_base: Array[Transform3D] = []   # each flashlight in its fist as the grip set it
var _lamp_turn: Array[float] = []          # and how far it is turned about its barrel now
var _lamp_tilt: Array = []                   # and how far the wrist tips it beyond that (Quaternion)
var _lamps: Array[Node3D] = []   # the flashlight in each copy's right hand (first person, others)
var _lens := Vector3.ZERO        # the lens on the model, in its own space (the beam starts here)
var _lens_dir := Vector3.FORWARD  # and the way it faces
var _gloves: Array = []          # per copy: [skeleton, finger bone ids] (HandRig)
var _glass: Array[MeshInstance3D] = []   # the lens glass, lit while the beam is on
var _room_last: float = -1.0
var _closing: float = 0.0
## Carrying the extinguisher (R2 review: its body and horn floated, no hand on either): the same
## Meshy clips as the flashlight's, the right fist up in front holding the horn where the flashlight
## would be (the flashlight put away), the left arm down at his side carrying the body by its handle.
var carrying: bool = false
var _grip := Vector3.ZERO        # where the barrel runs through the right fist, in the flashlight's own space
var _left_hands: Array[BoneAttachment3D] = []   # first person, others


func _ready() -> void:
	_visible_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true)
	_shadow_body = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_ON, false)
	_view_arm = _make_body(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, false)
	_skeleton = _visible_body.find_children("*", "Skeleton3D", true, false)[0]
	_head_bone = _skeleton.find_bone("Head")
	_split_view_arm()
	_arm_hold(_view_arm, true)
	_arm_hold(_shadow_body, false)
	for body in [_visible_body, _shadow_body]:
		var sk := (body as Node3D).find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for mi: MeshInstance3D in (body as Node3D).find_children("*", "MeshInstance3D", true, false):
			if mi.skin:
				var c := BodyCollision.add_to(sk, mi)   # (last: the arm never into the body, whatever put it there)
				if get_parent() is CollisionObject3D:
					c.exclude = [(get_parent() as CollisionObject3D).get_rid()]
				break
	_play(_pose("LOW_IDLE"), 1.0)


## The right arm's grip on the flashlight, in one copy of the body: IK, the hand's turn, and the
## flashlight itself on the hand (on that copy's render layer; the others' copy casts its shadow).
func _arm_hold(body: Node3D, first_person: bool) -> void:
	var sk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# (his gloves are modelled closed, as fists round a handle (Meshy, 15/10): no fingers to curl)
	var attach := BoneAttachment3D.new()
	attach.bone_name = "RightHand"
	sk.add_child(attach)
	var lamp := FLASHLIGHT_MODEL.instantiate() as Node3D
	# The angle-head flashlight's body up through the fist, its lens the way the knuckles face (held
	# up in front: ahead; hanging at his side: down at the floor).
	var shape := HandRig.hold_angle_head(sk, "Right", lamp, FIST)
	var model_lens: Vector3 = shape["lens"]
	attach.add_child(lamp)
	for mi in lamp.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1 << ((LAYER_FIRST_PERSON if first_person else LAYER_THIRD_PERSON) - 1)
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	lamp.visible = false
	_lamps.append(lamp)
	_lamp_base.append(lamp.transform)
	_lamp_turn.append(0.0)
	_lamp_tilt.append(Quaternion.IDENTITY)
	_grip = shape["grip"]
	_lens = shape["lens_at"]
	_lens_dir = model_lens
	# Its glass: a lit disc just inside the rim, facing out of the lens.
	var glass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(shape["radius"]) * 0.7
	disc.bottom_radius = disc.top_radius
	disc.height = 0.002
	glass.mesh = disc
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(1.0, 0.96, 0.86)
	glass.material_override = lit
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.layers = 1 << ((LAYER_FIRST_PERSON if first_person else LAYER_THIRD_PERSON) - 1)
	glass.transform = Transform3D(Basis(Quaternion(Vector3.UP, model_lens)), _lens - model_lens * 0.003)   # (its flat faces along the lens)
	glass.visible = false
	lamp.add_child(glass)
	_glass.append(glass)


## Called by the player every frame: `on` brings the flashlight up in front (switched off it hangs
## at his side). Every pose is one of his Meshy clips (Allan, 15/10: "toda pose você gera no Meshy e só
## faz a transição entre elas"): held up (TORCH_*) or hanging (LOW_*); the code only picks the clip
## and crossfades, it does not bend the arm. With no room ahead to hold it up (a wall in front),
## it is held low again; the beam then goes ahead from the hip.
func hold_light(cam: Transform3D, fov: float, room: float, _side_room: float, on: bool, delta: float) -> void:
	if _room_last >= 0.0:   # (walking up to a wall it comes down early enough to go softly)
		_closing = lerpf(_closing, maxf((_room_last - room) / maxf(delta, 0.001), 0.0), minf(1.0, 8.0 * delta))
	_room_last = room
	var free := room - _closing * 0.12
	_lit = on and free > (ROOM_DOWN if _lit else ROOM_UP_AGAIN)
	_hold = move_toward(_hold, 1.0 if _lit else 0.0, delta / POSE_BLEND)
	_frame_arm(cam, fov, delta)
	_turn_lenses(cam, delta)
	for i in _lamps.size():
		_lamps[i].visible = _visible_body.visible and not carrying
		_glass[i].visible = on and _hold >= 1.0 and not carrying
	# Carrying the extinguisher, his arm is not drawn in his own view — only the horn shows, the way
	# only the flashlight's light shows (Allan: "melhor deixar sem a mão aparecer"). The shadow and
	# the other cameras still see the whole body with the extinguisher in its hands.
	if _visible_body.visible:
		_view_arm.visible = not carrying


## The first-person right arm, as games show it: its own copy of the body with only the right arm's
## skin (the forearm, the glove, the lower sleeve), playing the same clips; the first-person body
## has that skin taken off. Only the player's camera sees either.
func _split_view_arm() -> void:
	var arm := ["RightArm", "RightForeArm", "RightHand"]
	for pair in [[_view_arm, true], [_visible_body, false]]:
		var sk := (pair[0] as Node3D).find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for mi: MeshInstance3D in (pair[0] as Node3D).find_children("*", "MeshInstance3D", true, false):
			if mi.skin:
				mi.mesh = HandRig.arm_part(mi, sk, arm, ["RightArm"], bool(pair[1]))
				mi.layers = 1 << (LAYER_FIRST_PERSON - 1)


## Where the first-person fist goes in the view: low on the right, SCREEN_LOW of the way from the
## middle to the bottom edge. The first-person arm is moved there whole (Allan, 15/10: "ajuste só da
## câmera": no joint turned, nothing stretched), only as far as the flashlight is up, and less as the
## eyes look down (back with the body, where the legs and feet show).
func _frame_arm(cam: Transform3D, fov: float, delta: float) -> void:
	var sk := _view_arm.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))
	var fist := hand * (HandRig.axes(sk, "Right")[0] * FIST.y) - global_basis * _view_shift   # (where the clip has it)
	var down := tan(deg_to_rad(fov * 0.5 * SCREEN_LOW)) * VIEW_AHEAD
	var want := cam * Vector3(VIEW_SIDE, -down, -VIEW_AHEAD)
	var level := 1.0 - smoothstep(VIEW_LEVEL.x, VIEW_LEVEL.y, -cam.basis.z.y)   # (1 looking ahead … 0 looking down)
	var goal := (global_basis.inverse() * (want - fist)).limit_length(VIEW_SHIFT_MAX) * smoothstep(0.0, 1.0, _hold) * level
	_view_shift = _view_shift.lerp(goal, 1.0 - exp(-VIEW_EASE * delta))
	_view_arm.position = _view_shift


## The flashlight is in the visible hand (it always is, but at a console): its lens can carry the beam.
func holding() -> bool:
	return _visible_body.visible


## The arm is up and the flashlight in front: the beam can come on.
func light_ready() -> bool:
	return (_hold >= 1.0 or not _lit) and _visible_body.visible


## Held up, each flashlight turns in the fist about its own barrel (the hand as the clip has it) until
## its lens faces where the eyes look, as far as the barrel allows (R5 review: in the clip's grip the
## lens faced up and aside, 78° off the beam); hanging, it turns back to the clip's own way.
func _turn_lenses(cam: Transform3D, delta: float) -> void:
	var look := -cam.basis.z
	for i in _lamps.size():
		var lamp := _lamps[i]
		var base: Transform3D = _lamp_base[i]
		var parent := lamp.get_parent() as Node3D
		var want := 0.0
		if _lit and parent:
			var g := parent.global_transform * base
			var axis := (g.basis * Vector3.UP).normalized()
			var lens := (g.basis * _lens_dir)
			lens = (lens - axis * lens.dot(axis)).normalized()
			var to := look - axis * look.dot(axis)
			if to.length() > 0.2:
				want = lens.signed_angle_to(to.normalized(), axis)
		_lamp_turn[i] = lerp_angle(float(_lamp_turn[i]), want, 1.0 - exp(-8.0 * delta))
		var pivot := base * _grip   # (about the barrel through the fist, not about the lamp's foot)
		var turn := Transform3D(Basis(base.basis.y.normalized(), float(_lamp_turn[i])), Vector3.ZERO)
		# What the turn about the barrel cannot reach (the fist is held tilted: 19° left over, Allan
		# 17/10 "a luz não sai do bico"), the wrist tips the lamp the rest of the way, up to TILT_MAX,
		# so the lens faces where the beam goes.
		var want_tilt := Quaternion.IDENTITY
		if _lit and parent:
			var to_local := parent.global_basis.orthonormalized().inverse()
			var look_l := (to_local * look).normalized()
			var lens_now := (turn.basis * base.basis.orthonormalized() * _lens_dir).normalized()
			var ax2 := lens_now.cross(look_l)
			if ax2.length() > 0.001:
				want_tilt = Quaternion(ax2.normalized(), minf(lens_now.angle_to(look_l), TILT_MAX))
		_lamp_tilt[i] = (_lamp_tilt[i] as Quaternion).slerp(want_tilt, 1.0 - exp(-8.0 * delta))
		var tilt := Transform3D(Basis(_lamp_tilt[i] as Quaternion), Vector3.ZERO)
		lamp.transform = Transform3D(Basis(), pivot) * tilt * turn * Transform3D(Basis(), -pivot) * base


## The right fist holding something up in front, as the flashlight is held: the middle of the fist
## (origin) with -Z the way the knuckles face (where the lens would point). `first_person`: the view
## arm's fist (moved into the view), else the others' copy's.
func fist(first_person: bool) -> Transform3D:
	var model := _lamps[0 if first_person else 1]
	var along := (model.global_basis * _lens_dir).normalized()
	return Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.99 else Vector3.FORWARD), model.global_transform * _grip)


## The real pose of the closed right fist as it holds the flashlight: its origin at the grip, and
## its basis the hand's own — the barrel runs along -Z (the way the lens faces), the thumb up +Y.
## Anything else held in that fist (the extinguisher's horn) orients by this, so it sits in the hand
## exactly as the flashlight does, not rolled to some other up.
func fist_pose(first_person: bool) -> Transform3D:
	var model := _lamps[0 if first_person else 1]
	var along := (model.global_basis * _lens_dir).normalized()   # the barrel / lens way (−Z of the pose)
	# the thumb's side, from the hand bone itself (not a world up): this is what keeps the grip right
	var sk := (_visible_body if first_person else _shadow_body).find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone("RightHand")).basis
	var thumb := (hand * HandRig.axes(sk, "Right")[2]).normalized()
	var up := (thumb - along * thumb.dot(along)).normalized()   # thumb made square to the barrel
	return Transform3D(Basis.looking_at(along, up), model.global_transform * _grip)


## His legs as segments (thigh, shin, each side), for what must not go through them (the extinguisher's
## hose): pairs of callables giving each end's world position now. `first_person`: his own eyes' copy.
func leg_bones(first_person: bool) -> Array:
	var body := _visible_body if first_person else _shadow_body
	var sk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out: Array = []
	for pair in [["LeftUpLeg", "LeftLeg"], ["LeftLeg", "LeftFoot"], ["RightUpLeg", "RightLeg"], ["RightLeg", "RightFoot"]]:
		var b0 := sk.find_bone(pair[0])
		var b1 := sk.find_bone(pair[1])
		if b0 < 0 or b1 < 0:
			continue
		out.append([func() -> Vector3: return sk.global_transform * sk.get_bone_global_pose(b0).origin,
			func() -> Vector3: return sk.global_transform * sk.get_bone_global_pose(b1).origin])
	return out


## A node in the left fist (first person, or the others' copy), for what the left hand carries: its
## origin in the middle of the fist, +X across the palm along the thumb's side (through the fist's
## hole), +Y back up the hand towards the wrist (hanging at his side: up).
func left_fist(first_person: bool) -> Node3D:
	if _left_hands.is_empty():
		for body: Node3D in [_visible_body, _shadow_body]:
			var sk := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var attach := BoneAttachment3D.new()
			attach.bone_name = "LeftHand"
			sk.add_child(attach)
			var unit := 1.0 / sk.global_transform.basis.get_scale().x
			var ax := HandRig.axes(sk, "Left")
			var f: Vector3 = ax[0]
			var palm: Vector3 = ax[1]
			var thumb: Vector3 = ax[2]
			var at := (thumb * FIST.x + f * FIST.y + palm * FIST.z)   # (the right fist's middle, mirrored by the hand's own axes)
			var spot := Node3D.new()
			spot.transform = Transform3D(Basis(thumb, -f, thumb.cross(-f)).orthonormalized().scaled(Vector3.ONE * unit), at)
			attach.add_child(spot)
			_left_hands.append(attach)
	return _left_hands[0 if first_person else 1].get_child(0) as Node3D


## The beam's place and direction: out of the lens of the flashlight in the first-person hand.
func lens() -> Transform3D:
	var model := _lamps[0]
	var along := (model.global_basis * _lens_dir).normalized()
	return Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.99 else Vector3.FORWARD), model.global_transform * _lens)


func _make_body(shadow_mode: int, hide_head: bool) -> Node3D:
	var body := BODY_SCENE.instantiate() as Node3D
	HandRig.sharpen_model(body)   # (the arms bend at the elbow and wrist only)
	body.rotation_degrees.y = 180.0   # model faces +Z; the player looks down −Z
	add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = shadow_mode
		(mi as MeshInstance3D).layers = 1 << ((LAYER_FIRST_PERSON if hide_head else LAYER_THIRD_PERSON) - 1)
	var ap := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for key: String in POSES.keys() + FIRST_PERSON_ARM.values():
		ap.add_animation_library(key.to_lower(), _pose_library(key))
	for clip: String in [IDLE, WALK, RUN, TURN_LEFT, TURN_RIGHT] + (POSES.keys() + FIRST_PERSON_ARM.values()).map(func(k: String) -> String: return _pose(k)):
		ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_players.append(ap)
	var skel := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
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
	_view_arm.visible = on


## Cull mask for the player's own camera: everything but the whole body.
static func first_person_mask() -> int:
	return ALL_LAYERS & ~(1 << (LAYER_THIRD_PERSON - 1))


## Cull mask for any other camera in the station's world: everything but the headless body.
static func others_mask() -> int:
	return ALL_LAYERS & ~(1 << (LAYER_FIRST_PERSON - 1))


## Called by the player every physics frame with its velocity in local space (x right, z back).
## `moving`: the player is asking to move. Let go, he keeps stepping as he slows (the walk at the
## speed he still has, its feet planted), then stands, in longer blends (Allan, 15/10: stopping from
## a run cut hard to standing and the standing body skated a metre).
func drive(local_velocity: Vector3, delta: float, moving: bool = true) -> void:
	var flat := Vector2(local_velocity.x, local_velocity.z)
	var speed := flat.length()
	_blend = STOP_BLEND if not moving else POSE_BLEND   # (slowing down: the walk's steps slow with him, then he stands)
	# How fast the player turns on the spot (radians per second), from the body's facing.
	var yaw := global_rotation.y
	var yaw_rate := angle_difference(_last_yaw, yaw) / maxf(delta, 0.0001)
	_last_yaw = yaw
	_turn_rate = lerpf(_turn_rate, yaw_rate, minf(1.0, 10.0 * delta))
	if speed < 0.15:
		if absf(_turn_rate) > 1.2:   # turning in place: the feet shuffle round
			var turn := clampf(absf(_turn_rate) / 2.5, 0.7, 1.6)
			if _lit:
				_play(_pose("TORCH_TURN_LEFT" if _turn_rate > 0.0 else "TORCH_TURN_RIGHT"), turn)
			else:
				_play(TURN_LEFT if _turn_rate > 0.0 else TURN_RIGHT, turn)
			_settle = move_toward(_settle, 0.0, delta / SETTLE_OUT)
		else:
			_play(_pose("TORCH_IDLE" if _lit else "LOW_IDLE"), 1.0)
			_settle = move_toward(_settle, 1.0, delta)
		_leg_yaw = lerp_angle(_leg_yaw, 0.0, 8.0 * delta)
	else:
		_settle = move_toward(_settle, 0.0, delta / SETTLE_OUT)
		var backwards := flat.y > 0.1
		var dir := -flat if backwards else flat
		var target := clampf(atan2(-dir.x, -dir.y), deg_to_rad(-75.0), deg_to_rad(75.0))
		_leg_yaw = lerp_angle(_leg_yaw, target, 8.0 * delta)
		var sign := -1.0 if backwards else 1.0
		_running = speed > (RUN_DOWN if _running else RUN_UP)   # (a margin: no flicking between the two)
		if _running:
			_play(RUN, sign * speed / RUN_SPEED_REF)
		else:
			if _lit:
				_play(_pose("TORCH_WALK"), sign * speed / TORCH_WALK_SPEED_REF)
			else:
				_play(_pose("LOW_WALK"), sign * speed / LOW_WALK_SPEED_REF)
	for body in [_visible_body, _shadow_body, _view_arm]:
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


## A pose clip as the game plays it: in place (Meshy's clips carry the walk forward and the turn
## round in the hips; the player's body is moved and turned by the game, so that is taken out,
## evenly over the clip: the steps stay), and the walk holding the flashlight up made of two of
## his clips (Meshy's own came out at a third of the walking pace): the walk, with the right arm of
## the standing pose holding it up. Built once.
static func _pose_library(key: String) -> AnimationLibrary:
	if _libraries.has(key):
		return _libraries[key]
	var clip: Animation
	if key == "TORCH_WALK":
		clip = _with_right_arm(_pose_library("LOW_WALK"), "TORCH_IDLE")
	elif key in ["TORCH_TURN_LEFT", "TORCH_TURN_RIGHT"]:   # (the turns' own arm swung out straight, the lens to the ceiling)
		var turn := ((load(POSES[key]) as AnimationLibrary).get_animation(POSE_CLIP) as Animation).duplicate(true) as Animation
		_in_place(turn)
		var lib := AnimationLibrary.new()
		lib.add_animation(POSE_CLIP, turn)
		clip = _with_right_arm(lib, "TORCH_IDLE")
	elif key.ends_with("_1P"):
		clip = _with_right_arm(_pose_library(key.trim_suffix("_1P")), "TORCH_UP")
	else:
		clip = ((load(POSES[key]) as AnimationLibrary).get_animation(POSE_CLIP) as Animation).duplicate(true) as Animation
		_in_place(clip)
	var lib := AnimationLibrary.new()
	lib.add_animation(POSE_CLIP, clip)
	_libraries[key] = lib
	return lib


## `base`'s clip with the right arm of the pose `arm` (two of his Meshy clips put together).
static func _with_right_arm(base: AnimationLibrary, arm_key: String) -> Animation:
	var clip := (base.get_animation(POSE_CLIP) as Animation).duplicate(true) as Animation
	var arm := (load(POSES[arm_key]) as AnimationLibrary).get_animation(POSE_CLIP) as Animation
	for t in range(clip.get_track_count() - 1, -1, -1):
		if _right_arm(str(clip.track_get_path(t))):
			clip.remove_track(t)
	for t in arm.get_track_count():
		if _right_arm(str(arm.track_get_path(t))):
			arm.copy_track(t, clip)
	return clip


static func _right_arm(path: String) -> bool:
	for bone in ["RightShoulder", "RightArm", "RightForeArm", "RightHand"]:
		if path.ends_with(":" + bone):
			return true
	return false


## Takes the hips' travel over the ground and their turn about the vertical out of `clip`, evenly.
static func _in_place(clip: Animation) -> void:
	for t in clip.get_track_count():
		if not str(clip.track_get_path(t)).to_lower().ends_with(":hips"):
			continue
		if clip.track_get_type(t) == Animation.TYPE_POSITION_3D:
			var drift := clip.position_track_interpolate(t, clip.length) - clip.position_track_interpolate(t, 0.0)
			drift.y = 0.0
			for k in clip.track_get_key_count(t):
				var at := clip.track_get_key_time(t, k) / clip.length
				clip.track_set_key_value(t, k, (clip.track_get_key_value(t, k) as Vector3) - drift * at)
		elif clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var q0 := clip.rotation_track_interpolate(t, 0.0)
			var yaw := (q0.inverse() * clip.rotation_track_interpolate(t, clip.length)).get_euler().y
			for k in clip.track_get_key_count(t):
				var at := clip.track_get_key_time(t, k) / clip.length
				clip.track_set_key_value(t, k, Quaternion(Vector3.UP, -yaw * at) * (clip.track_get_key_value(t, k) as Quaternion))


## A looping clip whose last pose is not its first (Meshy's: the feet and hands jumped 30–40 cm
## every lap; R1 review): over its last `seconds`, every bone eases from where the clip has it to
## where the clip starts, so the lap closes.
static func seam(clip: Animation, seconds: float = 0.35) -> void:
	var tail := minf(seconds, clip.length * 0.3)
	var from := clip.length - tail
	for t in clip.get_track_count():
		var kind := clip.track_get_type(t)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var first: Variant = clip.rotation_track_interpolate(t, 0.0) if kind == Animation.TYPE_ROTATION_3D else clip.position_track_interpolate(t, 0.0)
		for k in clip.track_get_key_count(t):
			var at := clip.track_get_key_time(t, k)
			if at < from:
				continue
			var w := smoothstep(from, clip.length, at)
			var v: Variant = clip.track_get_key_value(t, k)
			if kind == Animation.TYPE_ROTATION_3D:
				clip.track_set_key_value(t, k, (v as Quaternion).slerp(first as Quaternion, w))
			else:
				clip.track_set_key_value(t, k, (v as Vector3).lerp(first as Vector3, w))


static func _pose(key: String) -> String:
	return key.to_lower() + "/" + POSE_CLIP


func _play(clip: String, speed_scale: float) -> void:
	for ap in _players:
		if clip != _clip:
			var own := clip
			var key := clip.get_slice("/", 0).to_upper()
			if ap != _players[1] and FIRST_PERSON_ARM.has(key):   # (the first-person body: up at his shoulder)
				own = _pose(FIRST_PERSON_ARM[key])
			ap.play(own, _blend)
		ap.speed_scale = speed_scale
	_clip = clip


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
