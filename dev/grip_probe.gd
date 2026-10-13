extends SceneTree
## Dev: fits Hellem's grip on the mug. Poses her (--pose=sit:y/Sit_and_Drink@1.5), then, with the
## hand where the arm IK and the hand turn put it, skins her finger and thumb vertices by hand for
## every finger curl and thumb turn in a sweep and prints the best: the vertices on the mug's
## side (signed distance, cm: negative = inside, or over the open top), fingers and thumb.
##   $GODOT --headless --path . --script res://dev/grip_probe.gd -- --pose=...
## --handle=<radius cm>: fits the right hand on a tool's handle instead (the cutting torch's, in the
## weld pose: --pose=stand:z/weld@2): an open cylinder along the tool holder's axis, through its origin.

var R := 4.2
var H := 4.25
var _handle := false


func _initialize() -> void:
	var pose := "sit:y/Sit_and_Drink@1.5"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pose="):
			pose = a.trim_prefix("--pose=")
		if a.begins_with("--handle="):
			_handle = true
			R = float(a.trim_prefix("--handle="))
			H = 1000.0
	await process_frame
	root.get_node("Sim").new_game("m04" if _handle else "m02")
	var st: Node = load("res://scenes/station/station.tscn").instantiate()
	root.add_child(st)
	for i in 4:
		await process_frame
	var m: Node3D = st.get_node("Hellem")
	m.dev_pose(pose)
	for i in 12:
		await process_frame
	var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	sk.skeleton_updated.connect(_measure.bind(m, sk, pose), CONNECT_ONE_SHOT)
	for i in 3:
		await process_frame
	quit()


func _measure(m: Node3D, sk: Skeleton3D, pose: String) -> void:
	var mi: MeshInstance3D = null
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).skin:
			mi = n
	var skin := mi.skin
	var mug := (m.get("_torch") if _handle else m.get("_mug")) as Node3D
	var side: String = "Right" if _handle else m.DRINKS[pose.get_slice(":", 1).get_slice("@", 0)]["hand"]
	var g: Dictionary = m.GRIPS[side]
	# Everything in the mug's own frame (cm): its axis is y, its centre the origin.
	print("mug at ", mug.global_position, " axis ", mug.global_basis.y.normalized(), " hand at ", (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand"))).origin)
	var to_mug := Transform3D(mug.global_basis.orthonormalized(), mug.global_position).affine_inverse()
	var unit := 100.0
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand"))
	var axes: Array = m._hand_axes(sk, side)
	var f: Vector3 = axes[0]
	var p: Vector3 = axes[1]
	var t: Vector3 = axes[2]
	var curl_axis := f.cross(p).normalized()
	var o1 := t * float(g["across"]) + f * float(g["knuckle"]) + p * float(g["depth"])
	var tb: Array = g["thumb_base"]
	var ot := f * float(tb[0]) + t * float(tb[1]) + p * float(tb[2])
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var hand_bind := -1
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == side + "Hand":
			hand_bind = i
	var bind_hand := skin.get_bind_pose(hand_bind)
	# per vertex: [rest position in hand space, w_hand, w_f1, w_f2, w_thumb]
	var fv := []
	var tv := []
	for v in verts.size():
		var w := {"h": 0.0, "f1": 0.0, "f2": 0.0, "t": 0.0}
		for j in per:
			var name := skin.get_bind_name(bones[v * per + j])
			var key := "h" if name == side + "Hand" else ("f1" if name == side + "Fingers1" else ("f2" if name == side + "Fingers2" else ("t" if name == side + "Thumb1" else "")))
			if key != "":
				w[key] += weights[v * per + j]
		var at := bind_hand * verts[v]
		if w["f1"] + w["f2"] > 0.5:
			fv.append([at, w])
		elif w["t"] > 0.5:
			tv.append([at, w])
	var to_local := to_mug * hand   # hand space (skeleton units) -> mug space (metres); scale handled by the transforms
	var best := [INF, 0.0, 0.0]
	for a1 in range(20, 124, 4):
		for a2 in range(10, 116, 4):
			var r1 := Transform3D(Basis(curl_axis, deg_to_rad(a1)), Vector3.ZERO)
			var r2 := Transform3D(Basis(curl_axis, deg_to_rad(a2)), Vector3.ZERO)
			var x1 := Transform3D(Basis(), o1) * r1 * Transform3D(Basis(), -o1)
			var x2 := Transform3D(Basis(), o1) * r1 * Transform3D(Basis(), f * float(g["mid"])) * r2 * Transform3D(Basis(), -(o1 + f * float(g["mid"])))
			var score := _score(fv, func(at: Vector3, w: Dictionary) -> Vector3: return to_local * (at * w["h"] + (x1 * at) * w["f1"] + (x2 * at) * w["f2"]))
			if score[0] < best[0]:
				best = [score[0], a1, a2, score]
	print("fingers best: knuckle %d°, middle %d°  -> on %.0f%%, inside %.0f%%, median %.2f cm" % [best[1], best[2], best[3][1] * 100, best[3][2] * 100, best[3][3]])
	var bt := [INF]
	for a in range(-130, 131, 6):
		for b in range(-40, 71, 6):
			for c in range(-100, 101, 10):
				var rot := Basis(f, deg_to_rad(a)) * Basis(curl_axis, deg_to_rad(b)) * Basis(p, deg_to_rad(c))
				var xt := Transform3D(Basis(), ot) * Transform3D(rot, Vector3.ZERO) * Transform3D(Basis(), -ot)
				var score := _score(tv, func(at: Vector3, w: Dictionary) -> Vector3: return to_local * (at * w["h"] + (xt * at) * w["t"]))
				if score[0] < bt[0]:
					bt = [score[0], a, b, c, score]
	print("thumb best: about fingers %d°, curl %d°, about palm %d°  -> on %.0f%%, inside %.0f%%, median %.2f cm" % [bt[1], bt[2], bt[3], bt[4][1] * 100, bt[4][2] * 100, bt[4][3]])


## Signed distance (cm) of each vertex to the mug's surface (a capped cylinder in its own frame),
## and a score: far vertices cost their distance, vertices inside cost three times theirs.
func _score(vs: Array, place: Callable) -> Array:
	var cost := 0.0
	var on := 0
	var inside := 0
	var ds: Array[float] = []
	for e in vs:
		var q: Vector3 = place.call(e[0], e[1]) * 100.0
		var radial := Vector2(q.x, q.z).length() - R
		var axial := absf(q.y) - H
		var d := maxf(radial, axial) if (radial < 0.0 and axial < 0.0) else Vector2(maxf(radial, 0.0), maxf(axial, 0.0)).length()
		if not _handle and q.y > H - 0.5 and radial < 0.5:
			d = -8.0   # over the open top: a finger in her drink (only the side wall is held)
		ds.append(d)
		cost += d if d > 0.0 else -3.0 * d
		if absf(d) < 0.6:
			on += 1
		if d < -0.3:
			inside += 1
	ds.sort()
	var n := maxf(vs.size(), 1)
	return [cost / n, on / n, inside / n, ds[ds.size() / 2] if not ds.is_empty() else 0.0]
