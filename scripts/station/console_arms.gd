class_name ConsoleArms
extends Node3D
## The operator's own arms while working a console (Allan: "as I drive the robot or work a panel,
## our character should be moving his hands"). A second copy of the operator, with only the arm
## triangles kept (sleeves, forearms, gloves: no torso to clip into a desk), placed so its head is
## at the camera; two-bone IK puts each hand where the console wants it:
##   • Console.hand_targets() → {"left": Vector3 | null, "right": Vector3 | null} (world space);
##   • tap(point): the right hand reaches the point clicked on a screen, then goes back;
##   • a hand with no target rests on the near edge of the console.
## Each hand goes on a minimum-jerk path (sets off and arrives with no speed and no jolt, 0.25 to
## 0.35 s) that ends on the grip even while the grip moves; there it is held to the grip rigidly
## and tells the console it is on (Console.set_hand_contact: the part moves only from then on), and
## the glove closes until its fingers meet the part.

const ARM_BONES := ["LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]
const UPPER := ["LeftArm", "RightArm"]   # mostly-upper-arm skin is dropped: the shoulder would block the view
const IDLE_HIDE := 0.5                   # seconds without anything to hold before the arms drop away
const EYE_HEIGHT := 1.64        # head bone + eyes, above the model's feet
const REACH_TIME := Vector2(0.25, 0.35)   # a reach's shortest and longest time (s), by its length
const REACH_PER_M := 0.35       # seconds more per metre of reach
const ON_GRIP := 0.003          # the wrist this close to where it is going: the hand is on it
const PALM := 0.08              # wrist (the hand bone) to the middle of the palm
const FINGERTIP := 0.2          # wrist to the tip of the index finger (glove)
const OPEN := 0.15              # the glove's curl reaching out for a grip (open, ready to close)
const CLOSE_TIME := 0.12        # seconds for the glove to close on a part once the hand is on it
const TOUCH := 0.004            # a fingertip this far into the part's box has met it (m)

var _model: Node3D
var _skeleton: Skeleton3D
var _ik: TwoBoneIK3D
var _aim: HandAim
var _targets: Array[Node3D] = []   # left, right
var _poles: Array[Node3D] = []
var _hand_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _paths: Array[HandPath] = [HandPath.new(), HandPath.new()]
var _goal_key: Array[String] = ["", ""]   # what each hand is going for ("rest", "tap", "grip:<id>")
var _on: Array[bool] = [false, false]     # held on its grip (contact told to the console)
var _curl: Array[float] = [0.0, 0.0]      # each glove's closing, 0 relaxed … 1 the grip's full curl
var _glove: Array = [[], []]              # per hand: [fingers 1, fingers 2, thumb] bone ids (HandRig)
var _console: Console
var _tap_point: Vector3
var _tap_left: float = 0.0
var _placed: bool = false
var _lean: Vector3 = Vector3.ZERO
var _idle: float = 0.0
var _arm_len: float = 0.0


func _ready() -> void:
	_model = (PlayerBody.BODY_SCENE as PackedScene).instantiate() as Node3D
	HandRig.sharpen_model(_model)
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.mesh = _arms_only(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 << (PlayerBody.LAYER_FIRST_PERSON - 1)   # the player's own view only
	# A still pose (the rig's "Idle" clip's first frame, paused; the hands are fitted from it): breathing and the idle sway moved the
	# shoulders, so the hands swayed on the levers while nothing was being done (Allan: "the idle
	# animation while I use equipment gets in the way"). The hands move only for a reason.
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap := players[0] as AnimationPlayer
		ap.play("Idle")
		ap.seek(0.0, true)
		ap.pause()
	for side in ["Left", "Right"]:
		var target := Node3D.new()
		target.name = side + "Target"
		add_child(target)
		_targets.append(target)
		var pole := Node3D.new()
		pole.name = side + "Pole"
		add_child(pole)
		_poles.append(pole)
	_ik = TwoBoneIK3D.new()
	_skeleton.add_child(_ik)
	_ik.set_setting_count(2)
	for i in 2:
		var side: String = ["Left", "Right"][i]
		_ik.set_root_bone_name(i, side + "Arm")
		_ik.set_middle_bone_name(i, side + "ForeArm")
		_ik.set_end_bone_name(i, side + "Hand")
		_ik.set_target_node(i, _ik.get_path_to(_targets[i]))
		_ik.set_pole_node(i, _ik.get_path_to(_poles[i]))
	_aim = HandAim.new()
	_skeleton.add_child(_aim)
	# The gloves' fingers and thumbs (the rig has none), cut as on the player's body, so each hand
	# can close round what it holds.
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin and mi.mesh and mi.mesh.get_surface_count() == 1:
			var ids := HandRig.split(mi, _skeleton, {"Left": PlayerBody.GLOVE, "Right": PlayerBody.GLOVE})
			_glove = [ids.get("Left", []), ids.get("Right", [])]
			break
	visible = false


## Keeps only the triangles whose three vertices hang mostly on arm bones.
func _arms_only(mi: MeshInstance3D) -> ArrayMesh:
	var skin := mi.skin
	var arm_binds := {}
	var upper_binds := {}
	if skin:
		for b in skin.get_bind_count():
			var name := str(skin.get_bind_name(b))
			if name == "" and skin.get_bind_bone(b) >= 0:
				name = _skeleton.get_bone_name(skin.get_bind_bone(b))
			if ARM_BONES.has(name):
				arm_binds[b] = true
			if UPPER.has(name):
				upper_binds[b] = true
	var out := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / maxi(1, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		var on_arm := func(v: int) -> bool:
			var w := 0.0
			var up := 0.0
			for k in per:
				if arm_binds.has(bones[v * per + k]):
					w += weights[v * per + k]
				if upper_binds.has(bones[v * per + k]):
					up += weights[v * per + k]
			return w >= 0.5 and up < 0.55
		var keep := PackedInt32Array()
		for t in idx.size() / 3:
			if on_arm.call(idx[t * 3]) and on_arm.call(idx[t * 3 + 1]) and on_arm.call(idx[t * 3 + 2]):
				keep.append(idx[t * 3])
				keep.append(idx[t * 3 + 1])
				keep.append(idx[t * 3 + 2])
		if keep.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_INDEX)
		out.surface_set_material(out.get_surface_count() - 1, mi.get_active_material(s))
	return out


## Shoulder joint (upper arm bone) of hand i, world space, as animated (before the IK).
func _shoulder(i: int) -> Vector3:
	var bone := _skeleton.find_bone(["LeftArm", "RightArm"][i])
	return _skeleton.global_transform * _skeleton.get_bone_global_rest(bone).origin


## Shoulder to wrist with the arm straight, in metres.
func _arm_length() -> float:
	if _arm_len <= 0.0:
		var xf := _skeleton.global_transform
		var a := xf * _skeleton.get_bone_global_rest(_skeleton.find_bone("LeftArm")).origin
		var b := xf * _skeleton.get_bone_global_rest(_skeleton.find_bone("LeftForeArm")).origin
		var c := xf * _skeleton.get_bone_global_rest(_skeleton.find_bone("LeftHand")).origin
		_arm_len = a.distance_to(b) + b.distance_to(c)
	return _arm_len


## The right hand reaches a point that was just clicked on a screen.
func tap(point: Vector3) -> void:
	_tap_point = point
	_tap_left = 0.45


## Called by the player every frame while focused on `console`, with the camera's transform.
func follow(console: Console, cam: Transform3D, delta: float) -> void:
	if console != _console:
		_let_go()
		_console = console
	# Body under the camera, facing where the camera looks (yaw only), eyes at the camera.
	var fwd := -cam.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var base := Transform3D(Basis.looking_at(-fwd, Vector3.UP), cam.origin - Vector3(0, EYE_HEIGHT, 0) - fwd * 0.1)   # model faces +Z
	var wanted: Dictionary = console.hand_targets(cam)
	var parts: Dictionary = console.hand_parts()
	# Nothing to hold or tap for a moment: the arms drop out of sight (resting below the view).
	var busy := not wanted.is_empty() or _tap_left > 0.0
	_idle = 0.0 if busy else _idle + delta
	visible = _idle < IDLE_HIDE
	var cam_down := -cam.basis.y.normalized()
	var wrists: Array[Vector3] = []
	var aims: Array[Vector3] = []
	var keys: Array[String] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var key := "left" if i == 0 else "right"
		var shoulder := cam.origin - Vector3(0, 0.22, 0) + right * side * 0.19 - fwd * 0.14
		# Resting: low, below the bottom of the view, fingers forward.
		var fingers := (fwd - Vector3(0, 0.35, 0)).normalized()
		var wrist := cam.origin + fwd * 0.22 + cam_down * 0.5 + right * side * 0.22
		var goal := "rest"
		if i == 1 and _tap_left > 0.0 and not console.is_reaching(key):
			# A tap: the index finger goes to the clicked point (unless the click flipped a real
			# switch, which the hand goes to instead).
			fingers = (_tap_point - shoulder).normalized()
			wrist = _tap_point - fingers * FINGERTIP
			goal = "tap:%.3f,%.3f,%.3f" % [_tap_point.x, _tap_point.y, _tap_point.z]
		elif wanted.get(key) != null:
			# Gripping a part: over its top, fingers curling forward and down around it.
			var grip: Vector3 = wanted[key]
			fingers = ((grip - shoulder) * Vector3(1, 0, 1)).normalized() - Vector3(0, 0.6, 0)
			fingers = fingers.normalized()
			wrist = grip - fingers * PALM + Vector3(0, 0.035, 0)
			var part: Variant = parts.get(key)
			goal = "grip:%d" % (part as Node3D).get_instance_id() if part is Node3D else "grip:" + key
		wrists.append(wrist)
		aims.append(fingers)
		keys.append(goal)
	global_transform = base
	# Leaning in: a desk worker bends forward until both hands reach (the rig's arm is ~0.49 m).
	var lean := Vector3.ZERO
	for pass_i in 3:
		var push := Vector3.ZERO
		for i in 2:
			var s := _shoulder(i) + lean
			var excess := s.distance_to(wrists[i]) - 0.86 * _arm_length()
			if excess > 0.0:
				var d := (wrists[i] - s).normalized() * excess
				push = d if d.length() > push.length() else push
		lean += push
	lean = lean.limit_length(0.35)
	_lean = _lean.lerp(lean, minf(1.0, 6.0 * delta)) if _placed else lean
	global_transform = Transform3D(base.basis, base.origin + _lean)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var key := "left" if i == 0 else "right"
		var path := _paths[i]
		if not _placed:
			_hand_pos[i] = wrists[i]
			path.start(wrists[i], 0.0)
			_aim.fingers[i] = aims[i]
		elif keys[i] != _goal_key[i]:
			# Going for something else: a new path from where the hand is, at the speed it has.
			if _on[i]:
				_on[i] = false
				console.set_hand_contact(key, false)
			path.from_aim = _aim.fingers[i]
			path.start(_hand_pos[i], _reach_time(_hand_pos[i].distance_to(wrists[i])))
		_goal_key[i] = keys[i]
		# On the path, ending on the grip as it is now (a lever moving under the hand); there the
		# wrist is held to it, frame for frame, and the fingers' direction with it.
		_hand_pos[i] = path.at(wrists[i], delta)
		_aim.fingers[i] = path.from_aim.slerp(aims[i], path.blend()) if not path.done() else aims[i]
		var arrived := path.done() and _hand_pos[i].distance_to(wrists[i]) <= ON_GRIP
		if arrived != _on[i] and keys[i].begins_with("grip"):
			_on[i] = arrived
			console.set_hand_contact(key, arrived)
		_targets[i].global_position = _hand_pos[i]
		# Elbows out and down.
		_poles[i].global_position = _shoulder(i) + right * side * 0.45 - Vector3(0, 0.5, 0) - fwd * 0.1
		_close_glove(i, keys[i], parts.get(key), delta)
	_tap_left = maxf(0.0, _tap_left - delta)
	_placed = true
	if OS.get_cmdline_user_args().has("--armsdebug"):
		_debug_marks(wanted)


## A reach's time from its length: a short flick of the wrist 0.25 s, across the desk 0.35 s.
func _reach_time(distance: float) -> float:
	return clampf(REACH_TIME.x + distance * REACH_PER_M, REACH_TIME.x, REACH_TIME.y)


## The glove of hand i: open as it reaches, flat to tap, relaxed at rest; on a grip it closes until
## the fingertips meet the part (its pieces' box), or to the full curl with nothing in the way.
func _close_glove(i: int, key: String, part: Variant, delta: float) -> void:
	var ids: Array = _glove[i]
	if ids.size() < 3:
		return
	var want := 0.0   # (relaxed: the rest curl)
	if key.begins_with("grip"):
		want = 1.0 if _on[i] else OPEN
	elif key.begins_with("tap"):
		want = 0.0
	var step := delta / CLOSE_TIME
	if want > _curl[i]:
		var next := minf(_curl[i] + step, want)
		# Closing on a part: stop on the frame a fingertip would go into it.
		if _on[i] and part is Node3D and _fingertip_in(i, part as Node3D):
			next = _curl[i]
		_curl[i] = next
	else:
		_curl[i] = maxf(_curl[i] - step, want)
	var side: String = ["Left", "Right"][i]
	HandRig.pose(_skeleton, ids, side, PlayerBody.GLOVE, _curl[i], PlayerBody.CURL_REST, PlayerBody.THUMB_REST)


## Whether hand i's fingertips (the pads of its outer finger joint) are at or inside `part`'s box.
func _fingertip_in(i: int, part: Node3D) -> bool:
	var box := _part_box(part)
	if box.size == Vector3.ZERO:
		return false
	box = box.grow(TOUCH)
	var ax := HandRig.axes(_skeleton, ["Left", "Right"][i])
	var f: Vector3 = ax[0]
	var p: Vector3 = ax[1]
	var tip_bone := int(_glove[i][1])
	var bone := _skeleton.global_transform * _skeleton.get_bone_global_pose(tip_bone)
	var past := FINGERTIP * 100.0 - float(PlayerBody.GLOVE["knuckle"]) - float(PlayerBody.GLOVE["mid"])
	var to_part := part.global_transform.affine_inverse()
	for along in [past * 0.5, past]:
		if box.has_point(to_part * (bone * (f * along + p * 1.0))):   # (the pad, a centimetre into the palm side)
			return true
	return false


## The box round a part's own pieces, in its space (cached on it).
func _part_box(part: Node3D) -> AABB:
	if part.has_meta("hand_box"):
		return part.get_meta("hand_box")
	var box := AABB()
	var first := true
	for c in part.get_children():
		if c is MeshInstance3D:
			var b := (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	part.set_meta("hand_box", box)
	return box


## Dev (--armsdebug): red dots on the grips the console asks for, green on the wrist targets.
func _debug_marks(wanted: Dictionary) -> void:
	var points: Array = [wanted.get("left"), wanted.get("right"), _targets[0].global_position, _targets[1].global_position]
	for k in 4:
		var mark := get_node_or_null("Mark%d" % k) as MeshInstance3D
		if mark == null:
			mark = MeshInstance3D.new()
			mark.name = "Mark%d" % k
			var sphere := SphereMesh.new()
			sphere.radius = 0.008
			sphere.height = 0.016
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.no_depth_test = true
			mat.albedo_color = Color.RED if k < 2 else Color.GREEN
			sphere.material = mat
			mark.mesh = sphere
			mark.top_level = true
			add_child(mark)
		mark.visible = points[k] != null
		if points[k] != null:
			mark.global_position = points[k]


func release() -> void:
	visible = false
	_placed = false
	_let_go()


## Both hands off the console they were on (it may move its parts freely again).
func _let_go() -> void:
	for i in 2:
		if _on[i] and _console and is_instance_valid(_console):
			_console.set_hand_contact(["left", "right"][i], false)
		_on[i] = false
		_goal_key[i] = ""
	_console = null


## After the IK: turns each hand so the fingers point along `fingers` (world) with the palm down.
## The rig has no finger bones, so the hand is aimed as a whole.
class HandAim:
	extends SkeletonModifier3D

	var fingers: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]   # left, right (world)
	var _palms: Array[Vector3] = []    # palm normal in each hand bone's own space (from the rest pose)

	func _process_modification_with_delta(_delta: float) -> void:
		_aim_hands()

	func _process_modification() -> void:
		_aim_hands()

	func _aim_hands() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		var to_skel := sk.global_transform.basis.inverse()
		for i in 2:
			var bone := sk.find_bone(["LeftHand", "RightHand"][i])
			if bone < 0:
				continue
			if _palms.size() < 2:
				# Rest is an A-pose with the palms towards the thighs: inward (−X for the left hand).
				var rest := sk.get_bone_global_rest(bone).basis.orthonormalized()
				_palms.append(rest.inverse() * Vector3(-1.0 if i == 0 else 1.0, 0, 0))
			var a := Vector3.UP
			var palm: Vector3 = _palms[mini(i, _palms.size() - 1)]
			var b := (palm - a * palm.dot(a)).normalized()
			var want_a := (to_skel * fingers[i]).normalized()
			var down := (to_skel * Vector3.DOWN).normalized()
			var want_b := (down - want_a * down.dot(want_a)).normalized()
			if want_b.length() < 0.5:
				continue
			var target := Basis(want_a, want_b, want_a.cross(want_b)) * Basis(a, b, a.cross(b)).inverse()
			var pose := sk.get_bone_global_pose(bone)
			pose.basis = Basis(target.get_rotation_quaternion()).scaled(pose.basis.get_scale())
			sk.set_bone_global_pose(bone, pose)


## A hand's way to where it is going: minimum jerk (a quintic: no speed and no acceleration at
## either end), from where it set off and at the speed it had, onto the goal as it is at each moment,
## so it ends on a grip that moves. Once there it is on the goal itself.
class HandPath:
	extends RefCounted

	var from_aim := Vector3.FORWARD
	var _p0 := Vector3.ZERO
	var _v0 := Vector3.ZERO
	var _t: float = 0.0
	var _length: float = 0.0
	var _last := Vector3.ZERO
	var _v := Vector3.ZERO

	## Sets off from `at` (with the speed it has now) to arrive in `seconds` (0: already there).
	func start(at: Vector3, seconds: float) -> void:
		_p0 = at
		_v0 = _v if seconds > 0.0 else Vector3.ZERO
		_t = 0.0
		_length = seconds
		_last = at

	func done() -> bool:
		return _t >= _length

	## How far along it is, 0..1 (eased the same way, for the hand's turn).
	func blend() -> float:
		if _length <= 0.0:
			return 1.0
		var s := clampf(_t / _length, 0.0, 1.0)
		return s * s * s * (10.0 + s * (-15.0 + 6.0 * s))

	## Where the hand is `delta` on, heading for `goal`.
	func at(goal: Vector3, delta: float) -> Vector3:
		_t = minf(_t + delta, _length)
		var p := goal
		if _t < _length:
			var T := _length
			var t := _t
			var e := goal - _p0
			var c3 := (20.0 * e - 12.0 * _v0 * T) / (2.0 * T * T * T)
			var c4 := (-30.0 * e + 16.0 * _v0 * T) / (2.0 * T * T * T * T)
			var c5 := (12.0 * e - 6.0 * _v0 * T) / (2.0 * T * T * T * T * T)
			p = _p0 + _v0 * t + c3 * t * t * t + c4 * t * t * t * t + c5 * t * t * t * t * t
		_v = (p - _last) / maxf(delta, 0.0001)
		_last = p
		return p
