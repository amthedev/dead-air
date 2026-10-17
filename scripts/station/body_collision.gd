class_name BodyCollision
extends SkeletonModifier3D
## The arms never go into the body (Allan, 15/10: "o braço pode encostar, mas não pode entrar dentro
## do corpo, tipo o braço entrando no peito"). Last of a character's skeleton modifiers, after the
## clip, the IK and any hand turns: if an elbow, a forearm or a hand would be inside the torso, the
## arm turns at its own joint (the shoulder for the elbow, the elbow for the forearm and hand, the
## wrist for the hand) just far enough to rest on the torso's surface.
##
## The torso is measured on the character's own mesh at start (BodyCollision.add_to): for each spine
## bone, the skin round it as an ellipse in that bone's space, its four half-widths (out to the left,
## the right, the front and the back, so a vest's pockets or a backpack count), over the height that
## bone carries. The arm is a chain of spheres (upper arm, forearm, hand) with their own radii.

const ARM_R := 6.0      # cm: the upper arm's half-thickness (with its sleeve)
const FORE_R := 5.0     # the forearm's
const HAND_R := 4.5     # the hand's (a fist)
const HAND_LEN := 10.0  # from the wrist to the middle of the fist along the hand bone
const SAMPLES := 4      # points along each segment (from a little past its joint to its end)
const WALL_SPARE := 0.06 # m: an arm turned out of the body keeps this far from a wall
const MAX_TURN := 30.0
const SIDE_FRONT := 0.45  # how far round to the front (of the half-depth) the sides end
const HANG_DOT := 0.75     # a segment pointing down this much (cos ~41°) hangs
const SIDE_DEEP := 0.7   # at the sides, only deeper in than this (of the outline) is pushed out
const TOLERANCE := 1.0  # cm an arm may press into the measured outline before it is turned out
const EASE := 14.0      # 1/s: how fast a correction comes in or goes
const MAX_FOLD := 60.0  # degrees: the most a joint folds to keep what the hand holds out of a wall  # degrees: the most a joint is turned to clear the body

## Per spine bone: [bone, y_from, y_to (bone space), +x, -x, +z, -z half-widths]
var bands: Array = []
var exclude: Array[RID] = []
var skip := {}       # side → 0…1: how far that arm is left alone (Hellem's drinking arm at her lips)
var strict := {}     # side → true: that arm is posed by code (it holds a tool), never let rest in the side
var _wanted := {}    # bone → the turn it needs this frame
var _applied := {}   # bone → the turn it has (easing towards the wanted one)
## What a hand holds that reaches out of it (the flashlight's lens, the torch's nozzle): side →
## a node at its far end, under that hand's BoneAttachment3D. It is kept out of walls too.
var tools := {}
var _tool_local := {}   # side → that end in the hand bone's space (measured once)   # the character's own collision body (the world check skips it)
var pushes: int = 0     # how many times an arm was turned out of the body (for the tests and probes)
var _bones := {}


## Adds the modifier, measured on `mi`'s skin, as the last child of `sk`.
static func add_to(sk: Skeleton3D, mi: MeshInstance3D) -> BodyCollision:
	var c := BodyCollision.new()
	c.bands = measure(sk, mi)
	sk.add_child(c)
	return c


static func measure(sk: Skeleton3D, mi: MeshInstance3D) -> Array:
	var chain: Array[String] = []
	for name in ["Hips", "Spine02", "Spine01", "Spine", "neck"]:
		if sk.find_bone(name) >= 0:
			chain.append(name)
	if chain.size() < 3:
		return []
	var skin := mi.skin
	var bind_bone := {}
	for i in skin.get_bind_count():
		var nm := str(skin.get_bind_name(i))
		bind_bone[i] = sk.find_bone(nm) if nm != "" else skin.get_bind_bone(i)
	var torso := {}
	for name in chain:   # (not the shoulders: their skin is the top of the sleeves)
		if sk.find_bone(name) >= 0:
			torso[sk.find_bone(name)] = true
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	# torso skin, in skeleton rest space
	var points: Array[Vector3] = []
	for v in verts.size():
		var tw := 0.0
		var any := -1
		for j in per:
			var w := weights[v * per + j]
			if w <= 0.0:
				continue
			if torso.has(bind_bone[bones[v * per + j]]):
				tw += w
				any = bones[v * per + j]
		if tw < 0.7 or any < 0:
			continue
		points.append(sk.get_bone_global_rest(bind_bone[any]) * skin.get_bind_pose(any) * verts[v])
	var out: Array = []
	for k in range(chain.size() - 1):   # each bone carries the height up to the next one
		var bone := sk.find_bone(chain[k])
		var rest := sk.get_bone_global_rest(bone)
		var top := rest.affine_inverse() * sk.get_bone_global_rest(sk.find_bone(chain[k + 1])).origin
		var ext := [[], [], [], []]   # +x, -x, +z, -z
		for p in points:
			var q := rest.affine_inverse() * p
			if q.y < 0.0 or q.y > top.y:
				continue
			if q.x >= 0.0: ext[0].append(q.x)
			else: ext[1].append(-q.x)
			if q.z >= 0.0: ext[2].append(q.z)
			else: ext[3].append(-q.z)
		var half := []
		for e: Array in ext:
			e.sort()
			half.append(float(e[int(e.size() * 0.94)]) if e.size() > 10 else 0.0)
		out.append([chain[k], 0.0, top.y, half[0], half[1], half[2], half[3]])
	return out


func _process_modification_with_delta(_delta: float) -> void:
	_resolve()


func _process_modification() -> void:
	_resolve()


func _resolve() -> void:
	var sk := get_skeleton()
	if sk == null or bands.is_empty():
		return
	_wanted = {}
	for side in ["Left", "Right"]:
		var arm := _bone(sk, side + "Arm")
		var fore := _bone(sk, side + "ForeArm")
		var hand := _bone(sk, side + "Hand")
		if arm < 0 or fore < 0 or hand < 0:
			continue
		var left_alone := float(skip.get(side, 0.0))
		if left_alone >= 0.999:
			continue
		_out_of_body(sk, arm, fore, hand, bool(strict.get(side, false)))
		if left_alone > 0.0:   # (partly left alone: its corrections only in part)
			for bone in [arm, fore, hand]:
				if _wanted.has(bone):
					_wanted[bone] = Quaternion.IDENTITY.slerp(_wanted[bone], 1.0 - left_alone)
	_ease(sk)


## The corrections asked for this frame, eased in and out over a few frames (14/10 audit: pushed
## out fully each frame, the arm jumped 3–5 cm between frames), applied as the last change.
func _ease(sk: Skeleton3D) -> void:
	var dt := get_process_delta_time() if is_inside_tree() else 1.0 / 30.0
	var k := 1.0 - exp(-EASE * dt)
	for bone: int in _wanted.keys() + _applied.keys():
		var want: Quaternion = _wanted.get(bone, Quaternion.IDENTITY)
		var now: Quaternion = (_applied.get(bone, Quaternion.IDENTITY) as Quaternion).slerp(want, k)
		if now.get_angle() < 0.001 and not _wanted.has(bone):
			_applied.erase(bone)
			continue
		_applied[bone] = now
	for bone: int in _applied:
		var pose := sk.get_bone_global_pose(bone)
		sk.set_bone_global_pose(bone, Transform3D(Basis(_applied[bone] as Quaternion) * pose.basis, pose.origin))


## The elbow and upper arm (turned at the shoulder), the forearm (at the elbow), the hand (at the
## wrist), each out of the torso.
func _out_of_body(sk: Skeleton3D, arm: int, fore: int, hand: int, held: bool) -> void:
	var s := sk.get_bone_global_pose(arm).origin
	var e := sk.get_bone_global_pose(fore).origin
	var push := _worst(sk, s, e, ARM_R, 0.45, held, true)   # (the shoulder itself sits inside the torso's outline)
	if push != Vector3.ZERO:
		_turn(sk, arm, s, e, e + push)
	e = sk.get_bone_global_pose(fore).origin
	var w := sk.get_bone_global_pose(hand).origin
	push = _worst(sk, e, w, FORE_R, 0.25, held, false)
	if push != Vector3.ZERO:
		_turn(sk, fore, e, w, w + push)
	w = sk.get_bone_global_pose(hand).origin
	var tip := w + sk.get_bone_global_pose(hand).basis.y.normalized() * HAND_LEN
	push = _worst(sk, w, tip, HAND_R, 0.3, held, false)
	if push != Vector3.ZERO:
		_turn(sk, hand, w, tip, tip + push)


## The largest way out of the torso for the spheres along a → b (Vector3.ZERO: clear), given at b.
func _worst(sk: Skeleton3D, a: Vector3, b: Vector3, r: float, from: float, held: bool, upper: bool) -> Vector3:
	var best := Vector3.ZERO
	var down := -sk.get_bone_global_pose(_bone(sk, str(bands[0][0]))).basis.y.normalized()
	# (the upper arm at the shoulder sits against the chest's side however it is raised)
	var hanging := not held and (upper or (b - a).normalized().dot(down) > HANG_DOT)
	for i in SAMPLES:
		var t := lerpf(from, 1.0, float(i) / (SAMPLES - 1))
		var p := a.lerp(b, t)
		var out := _out_of_torso(sk, p, r, hanging)
		if out.length() / t > best.length():
			best = out / t   # (moving the far end by this much moves this point by `out`)
	return best


## How far `p` (a sphere of radius `r`) must move to rest on the torso's surface; zero if clear.
## `hanging`: a point of a segment that hangs down (it rests against the body's side).
func _out_of_torso(sk: Skeleton3D, p: Vector3, r: float, hanging: bool) -> Vector3:
	for band: Array in bands:
		var pose := sk.get_bone_global_pose(_bone(sk, str(band[0])))
		var q := pose.affine_inverse() * p
		if q.y < float(band[1]) or q.y > float(band[2]):
			continue
		var hx := (float(band[3]) if q.x >= 0.0 else float(band[4])) + r
		var hz := (float(band[5]) if q.z >= 0.0 else float(band[6])) + r
		if hx <= r or hz <= r:
			return Vector3.ZERO
		var d := sqrt(pow(q.x / hx, 2.0) + pow(q.z / hz, 2.0))
		if d >= 1.0 - TOLERANCE / maxf(hx, hz) or d < 0.0001:   # (resting against it is fine)
			return Vector3.ZERO
		# an arm hanging down rests on the body's side, its sleeve on the jacket: there only one deep
		# in is turned out; a raised one (holding a flashlight at the chest) or one across the front
		# or the back always is
		if hanging and absf(q.z) / hz < SIDE_FRONT and d > SIDE_DEEP:
			return Vector3.ZERO
		var on := Vector3(q.x / d, q.y, q.z / d)   # out along its own direction from the spine, to the surface
		return pose.basis * (on - q)
	return Vector3.ZERO


## Turns `bone` (pivot at `pivot`) so that the point `from` goes towards `to`, unless that puts it
## into a wall: then the same push turned towards the front or the back of the body, if one of those
## is free; if none is, it stays (touching the body beats going through a wall).
func _turn(sk: Skeleton3D, bone: int, pivot: Vector3, from: Vector3, to: Vector3) -> void:
	var push := to - from
	var up := sk.get_bone_global_pose(_bone(sk, str(bands[bands.size() - 1][0]))).basis.y.normalized()
	var chosen := Vector3.INF
	for angle in [0.0, 60.0, -60.0, 110.0, -110.0]:
		var p := from + push.rotated(up, deg_to_rad(angle))
		if _free(sk, pivot, p):
			chosen = p
			break
	if chosen == Vector3.INF:
		return
	to = chosen
	var a := (from - pivot).normalized()
	var b := (to - pivot).normalized()
	if a.dot(b) > 0.99999:
		return
	var turn := Quaternion(a, b)
	if turn.get_angle() > deg_to_rad(MAX_TURN):   # (a big correction is a wrong one: never fling the arm)
		turn = Quaternion.IDENTITY.slerp(turn, deg_to_rad(MAX_TURN) / turn.get_angle())
	_wanted[bone] = turn
	pushes += 1


## The segment from `pivot` to `end` (skeleton space) clear of the world, with a few cm to spare.
func _free(sk: Skeleton3D, pivot: Vector3, end: Vector3) -> bool:
	if not sk.is_inside_tree():
		return true
	var g := sk.global_transform
	var a := g * pivot
	var b := g * end
	var dir := (b - a)
	if dir.length() < 0.0001:
		return true
	b += dir.normalized() * WALL_SPARE
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = exclude
	return sk.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _bone(sk: Skeleton3D, name: String) -> int:
	if not _bones.has(name):
		_bones[name] = sk.find_bone(name)
	return _bones[name]
