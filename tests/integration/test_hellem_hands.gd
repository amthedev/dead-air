extends GutTest
## Hellem's hands (Allan: "separate her hand when she drinks, so she holds the thing properly and
## brings it to her mouth naturally"): finger and thumb bones cut from each hand at start, the hand
## closed round the mug while she drinks (her skin on the mug's side, none over its open top) and
## relaxed otherwise.

var station: Station
var _result: Dictionary = {}


func before_each() -> void:
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func _hellem() -> MaraActor:
	return station.get_node("Hellem") as MaraActor


func test_each_hand_has_fingers_and_a_thumb() -> void:
	var sk := _hellem()._skel
	var mi := _skinned(_hellem())
	var bound := {}
	for i in mi.skin.get_bind_count():
		bound[mi.skin.get_bind_name(i)] = true
	for side in ["Right", "Left"]:
		for bone in ["Fingers1", "Fingers2", "Thumb1"]:
			assert_gt(sk.find_bone(side + bone), -1, "%s%s in the skeleton" % [side, bone])
			assert_true(bound.has(side + bone), "%s%s bound in the skin" % [side, bone])


func test_the_hand_closes_round_the_mug_while_she_drinks() -> void:
	for pose in ["sit:y/Sit_and_Drink@1.5", "stand:y/Stand_and_Drink@1.0"]:
		var m := _hellem()
		m.dev_pose(pose)
		await wait_seconds(0.6)   # the grip eases in
		var side: String = MaraActor.DRINKS[pose.get_slice(":", 1).get_slice("@", 0)]["hand"]
		assert_almost_eq(float(m._grip[side]), 1.0, 0.01, "%s: the %s hand closed" % [pose, side])
		_result = {}
		m._skel.skeleton_updated.connect(_measure.bind(m, side), CONNECT_ONE_SHOT)
		await wait_frames(3)
		assert_false(_result.is_empty(), "measured")
		if _result.is_empty():
			continue
		assert_gt(float(_result["on"]), 0.4, "%s: her fingers on the mug's side (%s)" % [pose, _result])
		assert_eq(int(_result["over_top"]), 0, "%s: nothing over the mug's open top" % pose)
		assert_lt(float(_result["inside"]), 0.12, "%s: little skin inside the mug" % pose)


func test_the_hands_rest_slightly_curled() -> void:
	var m := _hellem()
	await wait_seconds(0.6)
	for side in ["Right", "Left"]:
		assert_almost_eq(float(m._grip[side]), 0.0, 0.01, "%s hand relaxed: no mug" % side)
		var q := m._skel.get_bone_pose_rotation(m._skel.find_bone(side + "Fingers1"))
		assert_almost_eq(rad_to_deg(q.get_angle()), MaraActor.CURL_REST.x, 1.0, "%s fingers a little curled" % side)


static func _skinned(m: MaraActor) -> MeshInstance3D:
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).skin:
			return n
	return null


## Inside the skeleton's update (the arm IK and the hand turn applied): her finger and thumb skin,
## skinned by hand, against the mug as a capped cylinder in its own frame.
func _measure(m: MaraActor, side: String) -> void:
	var sk := m._skel
	var mi := _skinned(m)
	var skin := mi.skin
	var mug := m._mug
	var to_mug := Transform3D(mug.global_basis.orthonormalized(), mug.global_position).affine_inverse()
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var digits := [side + "Fingers1", side + "Fingers2", side + "Thumb1"]
	var poses := {}
	for i in skin.get_bind_count():
		poses[i] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(skin.get_bind_name(i))) * skin.get_bind_pose(i)
	var n := 0
	var on := 0
	var inside := 0
	var over_top := 0
	for v in verts.size():
		var digit := 0.0
		var p := Vector3.ZERO
		for j in per:
			var w := weights[v * per + j]
			if w <= 0.0:
				continue
			if digits.has(skin.get_bind_name(bones[v * per + j])):
				digit += w
			p += (poses[bones[v * per + j]] as Transform3D) * verts[v] * w
		if digit < 0.5:
			continue
		var q := (to_mug * p) * 100.0
		var radial := Vector2(q.x, q.z).length() - MaraActor.MUG_RADIUS * 100.0
		var axial := absf(q.y) - MaraActor.MUG_HALF * 100.0
		var d := maxf(radial, axial) if (radial < 0.0 and axial < 0.0) else Vector2(maxf(radial, 0.0), maxf(axial, 0.0)).length()
		n += 1
		if q.y > MaraActor.MUG_HALF * 100.0 - 0.5 and radial < 0.0:
			over_top += 1
		if absf(d) < 0.6:
			on += 1
		if d < -0.3:
			inside += 1
	_result = {"on": on / maxf(n, 1.0), "inside": inside / maxf(n, 1.0), "over_top": over_top, "n": n}
