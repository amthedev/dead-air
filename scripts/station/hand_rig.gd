class_name HandRig
## Finger and thumb bones for a rigged hand that has none (Meshy rigs give one bone per hand, the
## fingers straight as in the A-pose): three bones are cut from the hand's own vertices, the four
## fingers in two joints and the thumb, so the hand can close round what it holds. Measured on the
## rest pose, in the hand bone's space (centimetres): along the fingers (y), across towards the
## thumb's side (a) and out of the palm (b). A grip spec (per hand) gives the knuckle line, the
## middle joint's distance from it, the knuckle pivot across and through, the thumb's region
## (y from, y to, a from, b from) and its base (y, a, b), the curl at the knuckle and at the middle
## joint, and the thumb's turn (about the fingers, the curl axis, the palm's normal).
## (MaraActor does the same for Hellem with her own measures and fitted grips.)

const ELBOW_BLEND := 3.0   # sharpen_arms: cm either side of the elbow over which the arm bends
const WRIST_BLEND := 2.0   # and of the wrist
## The shoulder the other way: Meshy's skin changes from the collarbone to the upper arm over a
## couple of centimetres, so an arm raised forward pinched the top of the shoulder into a crease
## (Allan, 15/10: "o ombro fica afundado"); spread over this many cm either side it rounds over.
const SHOULDER_BLEND := 9.0


## The hand bone's own axes, from its rest pose: fingers (its +Y), out of the palm, towards the thumb.
static func axes(sk: Skeleton3D, side: String) -> Array[Vector3]:
	var rest := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).basis.orthonormalized()
	var fingers := Vector3.UP
	var palm := rest.inverse() * (Vector3.RIGHT if side == "Right" else Vector3.LEFT)
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var thumb := rest.inverse() * Vector3.BACK
	thumb = (thumb - fingers * thumb.dot(fingers) - palm * thumb.dot(palm)).normalized()
	return [fingers, palm, thumb]


## Adds the finger and thumb bones under each hand in `grips`, binds them in a copy of the skin and
## moves the vertices beyond the knuckles (and the thumb's) onto them, with a centimetre of blend at
## each joint. The mesh and the skin are copies (other instances share the imported ones).
## Returns side -> [fingers 1, fingers 2, thumb] bone ids.
static func split(mi: MeshInstance3D, sk: Skeleton3D, grips: Dictionary) -> Dictionary:
	var out := {}
	var skin := mi.skin.duplicate() as Skin
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	for side: String in grips:
		var g: Dictionary = grips[side]
		var hand := sk.find_bone(side + "Hand")
		var hand_bind := -1
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == side + "Hand":
				hand_bind = i
		if hand < 0 or hand_bind < 0:
			continue
		var ax := axes(sk, side)
		var f: Vector3 = ax[0]
		var p: Vector3 = ax[1]
		var t: Vector3 = ax[2]
		var knuckle := t * float(g["across"]) + f * float(g["knuckle"]) + p * float(g["depth"])
		var tb: Array = g["thumb_base"]
		var thumb_at := f * float(tb[0]) + t * float(tb[1]) + p * float(tb[2])
		var ids: Array[int] = []
		var binds: Array[int] = []
		for spec in [[side + "Fingers1", hand, knuckle, knuckle], [side + "Fingers2", -1, f * float(g["mid"]), knuckle + f * float(g["mid"])], [side + "Thumb1", hand, thumb_at, thumb_at]]:
			var id := sk.add_bone(str(spec[0]))
			sk.set_bone_parent(id, int(spec[1]) if int(spec[1]) >= 0 else ids[0])
			sk.set_bone_rest(id, Transform3D(Basis(), spec[2]))
			sk.set_bone_pose_position(id, spec[2])
			ids.append(id)
			skin.add_named_bind(str(spec[0]), Transform3D(Basis(), spec[3]).affine_inverse() * skin.get_bind_pose(hand_bind))
			binds.append(skin.get_bind_count() - 1)
		var th: Array = g["thumb"]
		var k := float(g["knuckle"])
		var mid := k + float(g["mid"])
		var bind_pose := skin.get_bind_pose(hand_bind)
		for v in verts.size():
			var w := 0.0
			for j in per:
				if bones[v * per + j] == hand_bind:
					w += weights[v * per + j]
			if w < 0.95:
				continue
			var at := bind_pose * verts[v]
			var y := at.dot(f)
			var a := at.dot(t)
			var b := at.dot(p)
			var slots := [[hand_bind, 1.0], [binds[0], 0.0], [binds[1], 0.0], [binds[2], 0.0]]
			var in_thumb := y >= float(th[0]) and y <= float(th[1])
			var wt := smoothstep(float(th[2]) - 0.4, float(th[2]) + 0.4, a) * smoothstep(float(th[3]) - 0.5, float(th[3]) + 0.5, b) if in_thumb else 0.0
			if wt > 0.0:
				slots[0][1] = 1.0 - wt
				slots[3][1] = wt
			else:
				var w1 := smoothstep(k - 0.5, k + 0.5, y)
				var w2 := smoothstep(mid - 0.4, mid + 0.4, y)
				slots[0][1] = 1.0 - w1
				slots[1][1] = w1 * (1.0 - w2)
				slots[2][1] = w1 * w2
			for j in per:
				bones[v * per + j] = int(slots[j][0]) if j < 4 else hand_bind
				weights[v * per + j] = float(slots[j][1]) if j < 4 else 0.0
		out[side] = ids
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
	mi.mesh = mesh
	mi.skin = skin
	return out


## Closes the hand by `g` (0 relaxed, 1 the grip spec's full curl and thumb turn).
static func pose(sk: Skeleton3D, ids: Array, side: String, grip: Dictionary, g: float, rest_curl: Vector2, rest_thumb: float) -> void:
	var ax := axes(sk, side)
	var f: Vector3 = ax[0]
	var p: Vector3 = ax[1]
	var curl_axis := f.cross(p).normalized()   # turns the fingers towards the palm
	var curl := rest_curl.lerp(Vector2(grip["curl"][0], grip["curl"][1]), g)
	sk.set_bone_pose_rotation(int(ids[0]), Quaternion(curl_axis, deg_to_rad(curl.x)))
	sk.set_bone_pose_rotation(int(ids[1]), Quaternion(curl_axis, deg_to_rad(curl.y)))
	var turn: Array = grip["thumb_turn"]
	var closed := Quaternion(Basis(f, deg_to_rad(turn[0])) * Basis(curl_axis, deg_to_rad(turn[1])) * Basis(p, deg_to_rad(turn[2])))
	sk.set_bone_pose_rotation(int(ids[2]), Quaternion.IDENTITY.slerp(closed, lerpf(rest_thumb, 1.0, g)))


## Meshy's skin bends an arm over a long stretch (Allan, 15/10: "o braço fica torto, como se uma
## parte do braço ainda fosse a mão"): the hand's weight fades in over 12–14 cm of the forearm, the
## forearm's over the upper arm, so turning the wrist bent the forearm. This moves each joint's
## bend to the joint: of what a vertex gives `parent` and `child` together, the child's share now
## goes from 0 to 1 within `blend` cm either side of the child bone's head (along parent → child).
## On a copy of the mesh (the skin is unchanged). Returns how many vertices changed.
static func sharpen_joint(mi: MeshInstance3D, sk: Skeleton3D, parent: String, child: String, blend: float) -> int:
	var skin := mi.skin
	var by_name := {}
	for i in skin.get_bind_count():
		var nm := str(skin.get_bind_name(i))
		if nm == "":
			nm = sk.get_bone_name(skin.get_bind_bone(i))
		by_name[nm] = i
	if not by_name.has(parent) or not by_name.has(child):
		return 0
	var pb: int = by_name[parent]
	var cb: int = by_name[child]
	var head := sk.get_bone_global_rest(sk.find_bone(parent)).origin
	var joint := sk.get_bone_global_rest(sk.find_bone(child)).origin
	var axis := (joint - head).normalized()
	var to_rest := sk.get_bone_global_rest(sk.find_bone(parent)) * skin.get_bind_pose(pb)   # mesh → skeleton rest
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var changed := 0
	for v in verts.size():
		var sp := -1
		var sc := -1
		for j in per:
			if weights[v * per + j] <= 0.0:
				continue
			if bones[v * per + j] == pb:
				sp = j
			elif bones[v * per + j] == cb:
				sc = j
		if sp < 0 and sc < 0:
			continue
		var t := (to_rest * verts[v] - joint).dot(axis)   # cm past the joint (negative: before it)
		var share := smoothstep(-blend, blend, t)
		var total := (weights[v * per + sp] if sp >= 0 else 0.0) + (weights[v * per + sc] if sc >= 0 else 0.0)
		if sp < 0 or sc < 0:   # only one of the two: give the other a slot if it now needs one
			if (sp >= 0 and share <= 0.001) or (sc >= 0 and share >= 0.999):
				continue
			var free := -1
			for j in per:
				if weights[v * per + j] <= 0.0:
					free = j
					break
			if free < 0:
				continue
			bones[v * per + free] = cb if sp >= 0 else pb
			if sp >= 0:
				sc = free
			else:
				sp = free
		weights[v * per + sp] = total * (1.0 - share)
		weights[v * per + sc] = total * share
		changed += 1
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	for s in mi.mesh.get_surface_count():
		mesh.surface_set_material(s, mi.mesh.surface_get_material(s))
	mi.mesh = mesh
	return changed


## Both arms' elbows and wrists, the bend at the joints only (see sharpen_joint).
static func sharpen_arms(mi: MeshInstance3D, sk: Skeleton3D) -> void:
	for side in ["Left", "Right"]:
		sharpen_joint(mi, sk, side + "Shoulder", side + "Arm", SHOULDER_BLEND)
		sharpen_joint(mi, sk, side + "Arm", side + "ForeArm", ELBOW_BLEND)
		sharpen_joint(mi, sk, side + "ForeArm", side + "Hand", WRIST_BLEND)


static var _sharpened := {}   # source mesh → its sharpened copy (worked out once per game)

## A character instance's arms bent at the joints only (see sharpen_joint): its skinned mesh is
## swapped for the sharpened copy, made the first time and shared after.
static func sharpen_model(model: Node3D) -> void:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var sk := skeletons[0] as Skeleton3D
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.mesh == null:
			continue
		var source := mi.mesh
		if not _sharpened.has(source):
			sharpen_arms(mi, sk)
			_sharpened[source] = mi.mesh
		mi.mesh = _sharpened[source]


## An angle-head flashlight (the body straight, the head bent 90° with its one lens) measured on its
## mesh, in the model's own space: "up" from the body's foot to the head, "lens" the way the lens
## faces (across the body), "lens_at" the lens's middle, "grip" the body's middle where a fist holds it.
static func angle_head(lamp: Node3D) -> Dictionary:
	var points: Array[Vector3] = []
	for mi: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		var xf := lamp.global_transform.affine_inverse() * mi.global_transform if lamp.is_inside_tree() else mi.transform
		for v: Vector3 in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			points.append(xf * v)
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var up := Vector3.UP   # (Meshy stands it on its foot: the long side up, the head on top)
	var low := box.position.y
	var high := box.end.y
	var foot := Vector3.ZERO
	var head := Vector3.ZERO
	var nf := 0
	var nh := 0
	for p in points:
		var t := (p.y - low) / (high - low)
		if t < 0.5:
			foot += p
			nf += 1
		elif t > 0.85:
			head += p
			nh += 1
	foot /= maxf(nf, 1)
	head /= maxf(nh, 1)
	var lens := Vector3(head.x - foot.x, 0.0, head.z - foot.z)   # (the bent head stands out on its lens's side)
	lens = lens.normalized() if lens.length() > 0.0001 else Vector3.FORWARD
	var reach := 0.0
	for p in points:
		if (p.y - low) / (high - low) > 0.7:
			reach = maxf(reach, (p - foot).dot(lens))
	var head_y := high - (high - low) * 0.12   # (the lens's middle, a little under the head's top)
	return {"up": up, "lens": lens, "grip": Vector3(foot.x, low + (high - low) * 0.35, foot.z),
		"lens_at": Vector3(foot.x, head_y, foot.z) + lens * reach, "radius": (box.size.x + box.size.z) * 0.25}


## Places an angle-head flashlight `lamp` (a child of a BoneAttachment3D on `side`'s hand) in the
## modelled fist: its body up through the fist along its hole, out past the thumb where its head
## is, the head's lens turned the way the knuckles face. `fist`: the middle of the fist in the hand
## bone's space (cm: towards the thumb, along the fingers, out of the palm). Returns its shape
## (angle_head) for the lens.
static func hold_angle_head(sk: Skeleton3D, side: String, lamp: Node3D, fist: Vector3) -> Dictionary:
	var unit := 1.0 / sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 100.0
	var ax := axes(sk, side)
	var f: Vector3 = ax[0]
	var palm: Vector3 = ax[1]
	var thumb: Vector3 = ax[2]
	var shape := angle_head(lamp)
	var model_up: Vector3 = shape["up"]
	var model_lens: Vector3 = shape["lens"]
	var b := Basis(f, thumb, f.cross(thumb)) * Basis(model_lens, model_up, model_lens.cross(model_up)).inverse()
	var grip: Vector3 = (shape["grip"] as Vector3) * lamp.scale
	var at := thumb * fist.x + f * fist.y + palm * fist.z
	lamp.transform = Transform3D(b * Basis.from_scale(lamp.scale * unit), at - b * (grip * unit))
	return shape


## `mi`'s mesh cut by the bones its skin hangs on: with `keep`, only the triangles whose three
## vertices hang mostly (≥ 0.5) on `bones` and not mostly (< 0.55) on `upper` (the shoulder's skin
## would block the view); without it, everything else. The skin and the materials stay as they are.
static func arm_part(mi: MeshInstance3D, sk: Skeleton3D, bones_on: Array, upper: Array, keep: bool) -> ArrayMesh:
	var skin := mi.skin
	var arm_binds := {}
	var upper_binds := {}
	for b in skin.get_bind_count():
		var name := str(skin.get_bind_name(b))
		if name == "" and skin.get_bind_bone(b) >= 0:
			name = sk.get_bone_name(skin.get_bind_bone(b))
		if bones_on.has(name):
			arm_binds[b] = true
		if upper.has(name):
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
		var kept := PackedInt32Array()
		for t in idx.size() / 3:
			var arm: bool = on_arm.call(idx[t * 3]) and on_arm.call(idx[t * 3 + 1]) and on_arm.call(idx[t * 3 + 2])
			if arm == keep:
				kept.append(idx[t * 3])
				kept.append(idx[t * 3 + 1])
				kept.append(idx[t * 3 + 2])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_INDEX)
		out.surface_set_material(out.get_surface_count() - 1, mi.get_active_material(s))
	return out
