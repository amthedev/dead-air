extends GutTest
## Hellem's body against the station (Allan: "when she sits part of her body goes through the
## wall; there must be a collision between the two bodies, no passing through, no floating").
## Every clip she plays at home is sampled through its length: each bone (and points along it, and
## the pack on her back) is a sphere tested against walls and furniture; her chair's seat is where
## she is meant to rest, so it is left out. Sitting, her hips must rest on the seat (not hover).

const HOME_CLIPS := ["Idle", "y/Stand_and_Drink", "y/Listening_Gesture", "x/Talk_with_Hands_Open",
	"x/Chair_Sit_Idle_F", "x/Sit_and_Doze_Off", "y/Sit_and_Drink", "y/Sitting_Answering_Questions",
	"x/Sit_to_Stand_Transition_F"]
const SEATED := ["x/Chair_Sit_Idle_F", "x/Sit_and_Doze_Off", "y/Sit_and_Drink", "y/Sitting_Answering_Questions", "x/Sit_to_Stand_Transition_F"]
## Bone → sphere radius (m) and how many extra points along the bone towards its child.
const PARTS := {
	"Hips": [0.12, 0], "Spine": [0.12, 0], "Spine01": [0.12, 0], "Spine02": [0.13, 0], "neck": [0.06, 0], "Head": [0.09, 0],
	"LeftArm": [0.055, 2], "LeftForeArm": [0.045, 2], "LeftHand": [0.04, 0],
	"RightArm": [0.055, 2], "RightForeArm": [0.045, 2], "RightHand": [0.04, 0],
	"LeftUpLeg": [0.075, 2], "LeftLeg": [0.055, 2], "LeftFoot": [0.045, 0],
	"RightUpLeg": [0.075, 2], "RightLeg": [0.055, 2], "RightFoot": [0.045, 0],
}
const ALLOWED := 0.012   # metres of overlap tolerated (cloth against a surface)

var station: Station


func before_each() -> void:
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


## The deepest overlap of her body with the station in this pose: [metres, "part"]. Parts named in
## `resting` are left out (the hips and thighs rest on the seat).
static func overlap(actor: MaraActor, space: PhysicsDirectSpaceState3D, skip: Array[RID], resting: Array = [], layer: int = 0xFFFFFFFF) -> Array:
	var sk := actor._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var worst := 0.0
	var where := ""
	var samples: Array = []   # [point, radius, name]
	for name: String in PARTS:
		var i := sk.find_bone(name)
		if i < 0:
			continue
		var p := sk.global_transform * sk.get_bone_global_pose(i).origin
		var r: float = PARTS[name][0]
		samples.append([p, r, name])
		var along: int = PARTS[name][1]
		var children := sk.get_bone_children(i)
		if along > 0 and not children.is_empty():
			var q := sk.global_transform * sk.get_bone_global_pose(children[0]).origin
			for k in along:
				samples.append([p.lerp(q, float(k + 1) / (along + 1)), r, name])
	# The pack on her back: behind the upper spine, as far back as the spine bone's rest says.
	var chest := sk.find_bone("Spine02")
	if chest >= 0:
		var pose := sk.global_transform * sk.get_bone_global_pose(chest)
		var rest := sk.get_bone_global_rest(chest)
		var back := (pose.basis * rest.basis.inverse() * Vector3(0, 0, -1)).normalized()
		samples.append([pose.origin + back * 0.17 + Vector3(0, -0.05, 0), 0.12, "pack"])
	var sphere := SphereShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.exclude = skip
	query.collision_mask = layer
	for s in samples:
		if s[2] in resting:
			continue
		var depth := _depth(space, query, sphere, s[0], s[1])
		if depth > worst:
			worst = depth
			where = s[2]
	return [worst, where]


## How far a sphere at `p` of radius `r` sinks into anything (0 = clear): the largest free radius.
static func _depth(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, sphere: SphereShape3D, p: Vector3, r: float) -> float:
	query.transform = Transform3D(Basis(), p)
	sphere.radius = r
	if space.intersect_shape(query, 1).is_empty():
		return 0.0
	var lo := 0.0
	var hi := r
	for k in 7:
		sphere.radius = maxf((lo + hi) * 0.5, 0.001)
		if space.intersect_shape(query, 1).is_empty():
			lo = sphere.radius
		else:
			hi = sphere.radius
	return r - lo


## Poses her in `clip` at time `t` the way the actor would (model slid by the clip's offset).
static func pose(actor: MaraActor, clip: String, t: float) -> void:
	actor._anim.play(clip, 0.0)
	actor._anim.seek(t, true)
	actor._model.position = MaraActor.CLIP_OFFSET.get(clip, Vector3.ZERO)
	var sk := actor._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	sk.force_update_all_bone_transforms()


func _skip(actor: MaraActor) -> Array[RID]:
	var skip: Array[RID] = [actor._body.get_rid()]
	var player := station.get_node_or_null("Player") as CollisionObject3D
	if player:
		skip.append(player.get_rid())
	# Her chair's blocker: the seat is where she rests.
	var face := (MaraActor.SPOTS["home"]["face"] as Vector3).normalized()
	var seat := (MaraActor.SPOTS["home"]["pos"] as Vector3) - face * MaraActor.SEAT_BACK
	for body in station.find_children("*", "StaticBody3D", true, false):
		var b := body as StaticBody3D
		if b.global_position.distance_to(seat + face * 0.07 + Vector3(0, 0.25, 0)) < 0.05:
			skip.append(b.get_rid())
	return skip


## Her chair made solid from its own mesh (the game only blocks the player with a box there), on a
## physics layer of its own; returns [layer mask, seat top height].
func _solid_chair() -> Array:
	var face := (MaraActor.SPOTS["home"]["face"] as Vector3).normalized()
	var seat := (MaraActor.SPOTS["home"]["pos"] as Vector3) - face * MaraActor.SEAT_BACK
	var chair: Node3D = null
	for node in station.get_children():
		if node is Node3D and str(node.scene_file_path).contains("SchoolChair") and (node as Node3D).global_position.distance_to(seat) < 0.3:
			chair = node
	assert(chair != null, "her chair is where the actor sits")
	const LAYER := 1 << 19
	for mi: MeshInstance3D in chair.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = mi.mesh.create_trimesh_shape()
		body.add_child(shape)
		station.add_child(body)
		body.global_transform = mi.global_transform
	await wait_physics_frames(2)
	var space := station.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(seat + face * 0.05 + Vector3(0, 1.0, 0), seat + face * 0.05, LAYER)
	var hit := space.intersect_ray(ray)
	return [LAYER, (hit["position"] as Vector3).y if not hit.is_empty() else 0.0]


func test_sitting_she_rests_on_the_seat_and_clears_the_backrest() -> void:
	var actor := station.get_node("Hellem") as MaraActor
	actor.set_process(false)
	actor.global_position = MaraActor.SPOTS["home"]["pos"]
	actor._face(MaraActor.SPOTS["home"]["face"])
	var chair: Array = await _solid_chair()
	var space := actor.get_world_3d().direct_space_state
	var sk := actor._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hips := sk.find_bone("Hips")
	var report: Array[String] = ["seat top %.3f m" % chair[1]]
	var worst := 0.0
	var hover := [INF, -INF]
	for clip: String in SEATED:
		var length := actor._anim.get_animation(clip).length
		var deepest := [0.0, ""]
		var lift := [INF, -INF]
		for k in 16:
			var t := length * k / 15.0
			pose(actor, clip, t)
			var o := _overlap_layer(actor, space, chair[0])
			if o[0] > deepest[0]:
				deepest = [o[0], "%s at %.1f s" % [o[1], t]]
			var y := (sk.global_transform * sk.get_bone_global_pose(hips).origin).y - float(chair[1])
			lift = [minf(lift[0], y), maxf(lift[1], y)]
		report.append("%s: into the chair %.0f mm %s; hips over the seat %.0f–%.0f mm" % [clip, deepest[0] * 1000.0, deepest[1], lift[0] * 1000.0, lift[1] * 1000.0])
		worst = maxf(worst, deepest[0])
		if clip != "x/Sit_to_Stand_Transition_F":   # that one ends standing
			hover = [minf(hover[0], lift[0]), maxf(hover[1], lift[1])]
	gut.p("\n".join(report))
	assert_lt(worst, ALLOWED, "\n".join(report))
	assert_between(hover[0], 0.06, 0.16, "hips sit on the seat, not in it\n" + "\n".join(report))
	assert_between(hover[1], 0.06, 0.16, "hips sit on the seat, not above it\n" + "\n".join(report))


## Overlap with one physics layer only (the chair), the resting parts left out.
static func _overlap_layer(actor: MaraActor, space: PhysicsDirectSpaceState3D, layer: int) -> Array:
	return overlap(actor, space, [], ["Hips", "LeftUpLeg", "RightUpLeg"], layer)


func test_hellem_clears_walls_and_furniture_in_every_home_clip() -> void:
	var actor := station.get_node("Hellem") as MaraActor
	actor.set_process(false)
	actor.global_position = MaraActor.SPOTS["home"]["pos"]
	actor._face(MaraActor.SPOTS["home"]["face"])
	await wait_physics_frames(2)
	var space := actor.get_world_3d().direct_space_state
	var skip := _skip(actor)
	var report: Array[String] = []
	var worst := 0.0
	for clip: String in HOME_CLIPS:
		var length := actor._anim.get_animation(clip).length
		var deepest := [0.0, ""]
		for k in 16:
			var t := length * k / 15.0
			pose(actor, clip, t)
			# Seated, her feet are planted on the floor by the leg IK (not run by this probe).
			var o := overlap(actor, space, skip, ["LeftFoot", "RightFoot"] if clip.contains("Sit") else [])
			if o[0] > deepest[0]:
				deepest = [o[0], "%s at %.1f s" % [o[1], t]]
		report.append("%s: %.0f mm %s" % [clip, deepest[0] * 1000.0, deepest[1]])
		worst = maxf(worst, deepest[0])
	gut.p("\n".join(report))
	assert_lt(worst, ALLOWED, "\n".join(report))


func test_she_drinks_from_the_mug_and_holds_it_upright() -> void:
	var actor := station.get_node("Hellem") as MaraActor
	var sk := actor._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for clip: String in MaraActor.DRINKS:
		var sip: Array = MaraActor.DRINKS[clip]["sip"]
		actor.dev_pose("%s:%s@%f" % ["sit" if clip.contains("Sit") else "stand", clip, (float(sip[1]) + float(sip[2])) * 0.5])
		await wait_frames(4)
		var g := sk.global_transform
		var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var front := sk.get_bone_global_pose(sk.find_bone("headfront")).origin
		var f := (g.basis * ((front - head) * Vector3(1, 0, 1))).normalized()
		var lip := g * front
		var mug := actor._mug.global_transform
		var rim := mug * Vector3(0, MaraActor.MUG_HALF, 0)
		var axis := mug.basis.y.normalized()
		assert_eq(actor._mug.get_parent(), actor._mug_attach[MaraActor.DRINKS[clip]["hand"]], "%s: the mug is in the hand that drinks" % clip)
		assert_lt(rim.distance_to(lip), 0.075, "%s: the rim is at her lips (%.0f mm off)" % [clip, rim.distance_to(lip) * 1000.0])
		assert_gt(axis.dot(-f), 0.4, "%s: the mug tilts towards her mouth" % clip)
		actor.dev_pose("%s:%s@%f" % ["sit" if clip.contains("Sit") else "stand", clip, float(sip[0]) * 0.5])
		await wait_frames(4)
		assert_gt(actor._mug.global_transform.basis.y.normalized().y, 0.9, "%s: before the sip the mug is upright" % clip)
