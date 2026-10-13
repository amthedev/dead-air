class_name ConsoleArms
extends Node3D
## The operator's own arms while working a console (Allan: "as I drive the robot or work a panel,
## our character should be moving his hands"). A second copy of the operator, with only the arm
## triangles kept (sleeves, forearms, gloves: no torso to clip into a desk), placed so its head is
## at the camera; two-bone IK puts each hand where the console wants it:
##   • Console.hand_targets() → {"left": Vector3 | null, "right": Vector3 | null} (world space);
##   • tap(point): the right hand reaches the point clicked on a screen, then goes back;
##   • a hand with no target rests on the near edge of the console.

const ARM_BONES := ["LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]
const UPPER := ["LeftArm", "RightArm"]   # mostly-upper-arm skin is dropped: the shoulder would block the view
const IDLE_HIDE := 0.5                   # seconds without anything to hold before the arms drop away
const EYE_HEIGHT := 1.64        # head bone + eyes, above the model's feet
const REACH_SPEED := 9.0
const PALM := 0.08              # wrist (the hand bone) to the middle of the palm
const FINGERTIP := 0.2          # wrist to the tip of the index finger (glove)

var _model: Node3D
var _skeleton: Skeleton3D
var _ik: TwoBoneIK3D
var _aim: HandAim
var _targets: Array[Node3D] = []   # left, right
var _poles: Array[Node3D] = []
var _hand_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _tap_point: Vector3
var _tap_left: float = 0.0
var _placed: bool = false
var _lean: Vector3 = Vector3.ZERO
var _idle: float = 0.0
var _arm_len: float = 0.0


func _ready() -> void:
	_model = (PlayerBody.BODY_SCENE as PackedScene).instantiate() as Node3D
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
	# Body under the camera, facing where the camera looks (yaw only), eyes at the camera.
	var fwd := -cam.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var base := Transform3D(Basis.looking_at(-fwd, Vector3.UP), cam.origin - Vector3(0, EYE_HEIGHT, 0) - fwd * 0.1)   # model faces +Z
	var wanted: Dictionary = console.hand_targets(cam)
	# Nothing to hold or tap for a moment: the arms drop out of sight (resting below the view).
	var busy := not wanted.is_empty() or _tap_left > 0.0
	_idle = 0.0 if busy else _idle + delta
	visible = _idle < IDLE_HIDE
	var cam_down := -cam.basis.y.normalized()
	var wrists: Array[Vector3] = []
	var aims: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var key := "left" if i == 0 else "right"
		var shoulder := cam.origin - Vector3(0, 0.22, 0) + right * side * 0.19 - fwd * 0.14
		# Resting: low, below the bottom of the view, fingers forward.
		var fingers := (fwd - Vector3(0, 0.35, 0)).normalized()
		var wrist := cam.origin + fwd * 0.22 + cam_down * 0.5 + right * side * 0.22
		if i == 1 and _tap_left > 0.0 and not console.is_reaching(key):
			# A tap: the index finger goes to the clicked point (unless the click flipped a real
			# switch, which the hand goes to instead).
			fingers = (_tap_point - shoulder).normalized()
			wrist = _tap_point - fingers * FINGERTIP
		elif wanted.get(key) != null:
			# Gripping a part: over its top, fingers curling forward and down around it.
			var grip: Vector3 = wanted[key]
			fingers = ((grip - shoulder) * Vector3(1, 0, 1)).normalized() - Vector3(0, 0.6, 0)
			fingers = fingers.normalized()
			wrist = grip - fingers * PALM + Vector3(0, 0.035, 0)
		wrists.append(wrist)
		aims.append(fingers)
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
		if not _placed:
			_hand_pos[i] = wrists[i]
		_hand_pos[i] = _hand_pos[i].lerp(wrists[i], minf(1.0, REACH_SPEED * delta))
		_targets[i].global_position = _hand_pos[i]
		_aim.fingers[i] = _aim.fingers[i].slerp(aims[i], minf(1.0, REACH_SPEED * delta)) if _placed else aims[i]
		# Elbows out and down.
		_poles[i].global_position = _shoulder(i) + right * side * 0.45 - Vector3(0, 0.5, 0) - fwd * 0.1
	_tap_left = maxf(0.0, _tap_left - delta)
	_placed = true
	if OS.get_cmdline_user_args().has("--armsdebug"):
		_debug_marks(wanted)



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
