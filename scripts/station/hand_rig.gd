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
