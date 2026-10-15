extends GutTest
## Playtest 03, night 2: the K duct could not be found in the dark tunnel. Line K's cable runs on the
## west wall from the hatch to the duct (and on to Sala K), on clips seated on the wall, brass K tags
## on it; and the robot console draws the tunnel's plan as the robot finds it (DIVERSAO §4.3).


func after_each() -> void:
	Station.merge_geometry = true


func _tunnel(mission: String) -> TunnelSet:
	Sim.new_game(mission)
	var tunnel := TunnelSet.new()
	add_child_autofree(tunnel)
	await wait_frames(2)
	return tunnel


func _hit(tunnel: TunnelSet, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(tunnel.to_global(from), tunnel.to_global(to))
	q.hit_back_faces = true
	return tunnel.get_world_3d().direct_space_state.intersect_ray(q)


func test_the_cable_runs_unbroken_from_the_dock_to_the_duct_and_on_to_sala_k() -> void:
	var route := KCable.route()
	var start: Vector3 = route[0][0]
	var end: Vector3 = route[route.size() - 1][0]
	assert_lt(Vector2(start.x, start.z).distance_to(Vector2(TunnelSet.DOCK.x, TunnelSet.DOCK.z)), 2.0, "it comes down by the hatch")
	var through_duct := false
	for k in route.size() - 1:
		var a: Vector3 = route[k][0]
		var b: Vector3 = route[k + 1][0]
		assert_lt(a.distance_to(b), 0.26, "no gap in the cable between points %d and %d (%s, %s)" % [k, k + 1, a, b])
		if a.x < -2.0 and absf(a.z - TunnelSet.K_DUCT_Z) < 0.6:
			through_duct = true
	assert_true(through_duct, "it goes in by the K duct")
	assert_lt(end.x, -7.6, "it ends in Sala K")
	# Along the tunnel it keeps to the west wall at 0.9–1.2 m, as far as the duct's jamb.
	for p in route:
		var v: Vector3 = p[0]
		if v.z < KCable.DROP_Z - KCable.BEND and v.z > KCable.JAMB_Z and v.x > -1.5:
			assert_almost_eq(v.x, KCable.WEST + KCable.R, 0.001, "on the wall's face at z %.2f" % v.z)
			assert_between(v.y, 0.9, 1.2, "at a height the lamp finds (z %.2f)" % v.z)
	# The built pieces join end to end.
	var tunnel: TunnelSet = await _tunnel("m02")
	var pieces := tunnel.find_children("KCable*", "Node3D", false, false)
	assert_eq(pieces.size(), KCable.runs().size(), str(pieces.map(func(n): return n.name)))


func test_the_cable_and_its_clips_lie_on_the_wall() -> void:
	var tunnel: TunnelSet = await _tunnel("m02")
	await wait_physics_frames(2)
	var clips := KCable.clips()
	assert_gt(clips.size(), 20)
	var along_tunnel := 0
	for c in clips:
		var p: Vector3 = c[0]
		var n: Vector3 = c[1]
		# The wall's face is R behind the cable's centre: a ray from the clip's foot finds it within 4 mm.
		var foot := p - n * (KCable.R - KCable.CLIP_T)
		var hit := _hit(tunnel, foot, foot - n * 0.05)
		assert_false(hit.is_empty(), "a wall behind the clip at %s" % p)
		if not hit.is_empty():
			var gap := tunnel.to_local(hit["position"]).distance_to(foot) - KCable.CLIP_T
			assert_between(gap, -0.001, 0.004, "the clip at %s sits on the wall (gap %.4f m)" % [p, gap])
		if n == Vector3.RIGHT and p.y < 1.2:
			along_tunnel += 1
	# Clips about every 0.8 m along the tunnel (10 m from the hatch to the jamb).
	assert_gte(along_tunnel, 13)
	var r := KCable.runs()
	for k in r.size():
		var run_clips := clips.filter(func(c: Array) -> bool:
			return Geometry3D.get_closest_point_to_segment(c[0], r[k][0], r[k][1]).distance_to(c[0]) < 0.001)
		for i in run_clips.size() - 1:
			assert_lte((run_clips[i][0] as Vector3).distance_to(run_clips[i + 1][0]), KCable.CLIP_STEP + 0.001, "clips no more than 0.8 m apart")


func test_tags_every_three_metres_hang_flat_on_the_wall() -> void:
	var tunnel: TunnelSet = await _tunnel("m02")
	await wait_physics_frames(2)
	var tags := tunnel.find_children("KTag*", "Node3D", true, false)
	assert_eq(tags.size(), KCable.tags().size())
	var zs: Array[float] = []
	for t in KCable.tags():
		var p: Vector3 = t[0]
		if t[1] == Vector3.RIGHT:
			zs.append(p.z)
			var face := p + Vector3(-KCable.R + 0.0005, -0.06, 0)   # the plate's back
			var hit := _hit(tunnel, face + Vector3(0.002, 0, 0), face - Vector3(0.03, 0, 0))
			assert_false(hit.is_empty())
			if not hit.is_empty():
				assert_almost_eq(tunnel.to_local(hit["position"]).x, KCable.WEST, 0.0015, "the tag at z %.2f hangs on the wall" % p.z)
	assert_gte(zs.size(), 4)
	assert_lt(zs[0], TunnelSet.DOCK.z, "the first tag is by the dock")
	assert_gt(zs[0], TunnelSet.DOCK.z - 1.5)
	for i in zs.size() - 1:
		assert_between(zs[i] - zs[i + 1], 2.2, 3.6, "about 3 m between tags")
	var stamps := tunnel.find_children("Stamp", "MeshInstance3D", true, false)
	assert_eq(stamps.size(), KCable.tags().size())
	for stamp in stamps:
		var text := (stamp as MeshInstance3D).mesh as TextMesh
		assert_eq(text.text, "K")
		assert_gt(text.depth, 0.0, "a raised letter, not a printed one")
		var mat := (stamp as MeshInstance3D).material_override as StandardMaterial3D
		assert_ne(mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "the K is lit by the lamp, it does not glow")
	# The tag's wire hooks over the cable and stops short of the wall (it does not go into it).
	for wire in tunnel.find_children("Wire", "MeshInstance3D", true, false):
		var mi := wire as MeshInstance3D
		var holder := mi.get_parent() as Node3D
		var arrays := mi.mesh.surface_get_arrays(0)
		for v in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			assert_gt(v.z, -KCable.R + 0.0005, "%s: the wire clears the wall behind the cable" % holder.get_path())


func test_the_jambs_are_covered_and_clipped_either_side() -> void:
	var tunnel: TunnelSet = await _tunnel("m02")
	assert_not_null(tunnel.find_child("CoverTunnel", true, false))
	assert_not_null(tunnel.find_child("CoverRoom", true, false))
	# A clip 3.5 cm off each end of each cover.
	var ends := [Vector3(KCable.WEST + KCable.R, KCable.HEIGHT, KCable.JAMB_Z + KCable.COVER_L),
		Vector3(KCable.WEST - KCable.COVER_L, KCable.HEIGHT, KCable.JAMB_Z - KCable.R),
		Vector3(KCable.ROOM_X + KCable.COVER_L, KCable.HEIGHT, KCable.JAMB_Z - KCable.R),
		Vector3(KCable.ROOM_X - KCable.R, KCable.HEIGHT, KCable.JAMB_Z + KCable.COVER_L)]
	for e in ends:
		var best := INF
		for c in KCable.clips():
			best = minf(best, (c[0] as Vector3).distance_to(e))
		assert_between(best, 0.03, 0.04, "a clip by the cover's end at %s" % e)


func test_the_cable_is_there_every_night() -> void:
	for m in ["m01", "m02", "m03"]:
		var tunnel: TunnelSet = await _tunnel(m)
		assert_eq(tunnel.find_children("KCable*", "Node3D", false, false).size(), KCable.runs().size(), m)
		tunnel.free()


func test_the_plan_reveals_only_where_the_robot_has_been() -> void:
	var plan := TunnelPlan.new()
	assert_true(plan.revealed.is_empty())
	assert_false(plan.duct_known())
	# At the dock, no lamp: only round it.
	plan.reveal(Vector2(0, -1.5), Vector2(0, -1), false)
	assert_true(plan.is_revealed(Vector2(0, -2)))
	assert_false(plan.is_revealed(Vector2(0, -6)), "nothing beyond its reach in the dark")
	assert_false(plan.duct_known())
	assert_true(plan.cable_seen().is_empty(), "in the dark it maps only what it touches: the west wall's cable is not drawn yet")
	plan.reveal(Vector2(0, -1.5), Vector2(-1, -0.3), true)   # the lamp turned on the west wall
	assert_true(plan.cable_seen().size() > 0, "lit, the cable by the dock is drawn")
	for piece in plan.cable_seen():
		assert_true(plan.is_revealed(((piece[0] as Vector2) + (piece[1] as Vector2)) * 0.5))
	# The lamp maps along its beam, not round the corner, and never through a wall into Sala K.
	plan.reveal(Vector2(0, -6), Vector2(0, -1), true)
	assert_true(plan.is_revealed(Vector2(0, -11)), "lit ahead")
	assert_false(plan.is_revealed(Vector2(0, -20)), "not past the beam's reach")
	plan.reveal(Vector2(0, -11.5), Vector2(-1, 0), true)
	assert_true(plan.duct_known(), "the duct, once lit")
	assert_false(plan.is_revealed(Vector2(-10, -14)), "not Sala K's far corner, out of the beam")
	assert_false(plan.room_known() and plan.is_revealed(Vector2(-11, -9)), "nothing seen through a wall")
	# Nothing of the far leg (under the canal) or the valve's alcove was given away.
	for c in plan.revealed:
		assert_gt(float(c.y), -20.0, "revealed only near where it went: %s" % c)
	# Saved and restored.
	var copy := TunnelPlan.new()
	copy.set_state(plan.get_state())
	assert_eq(copy.revealed.size(), plan.revealed.size())


func test_the_plan_does_not_see_through_walls() -> void:
	var plan := TunnelPlan.new()
	# Beside the west wall, facing it with the lamp: Sala K (behind 6 m of rock and the duct's walls)
	# stays unknown unless the beam goes down the duct.
	plan.reveal(Vector2(-1.0, -9.0), Vector2(-1, 0), true)
	assert_false(plan.room_known())
	assert_false(plan.duct_known())
	assert_true(plan.clear(Vector2(0, -12), Vector2(-5, -12)), "down the duct")
	assert_false(plan.clear(Vector2(0, -9), Vector2(-9, -9)), "not through the wall")


func test_the_console_draws_the_plan_and_saves_it() -> void:
	Sim.new_game("m02")
	var station: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	var console := station.consoles["robot"] as RobotConsole
	var robot := console.tunnel.robot
	console.lift_state = "down"
	robot.global_position = console.tunnel.to_global(Vector3(0, 0, -8.0))
	robot.set_light("lamp")
	await wait_physics_frames(2)
	console._refresh(0.1)
	assert_true(console._plan_view.visible, "the plan shows in the tunnel")
	assert_true(console.plan.is_revealed(Vector2(0, -8)))
	assert_false(console.plan.is_revealed(Vector2(16, -40)), "not the canal leg")
	var plan_box := Rect2(console._plan_view.position, console._plan_view.size)
	assert_true(Rect2(Vector2(28, 8), Vector2(640 - 56, 480 - 16)).encloses(plan_box), "inside the CRT's curve: %s" % plan_box)
	var tele := Rect2(console._telemetry.position, console._telemetry.get_minimum_size())
	assert_false(tele.intersects(plan_box), "under the telemetry")
	var state := console.get_state()
	assert_true(state.has("plan"))
	console.plan.revealed.clear()
	console.set_state(state)
	assert_true(console.plan.is_revealed(Vector2(0, -8)), "restored from the save")


func test_the_lamp_down_the_duct_maps_its_length() -> void:
	var plan := TunnelPlan.new()
	plan.reveal(Vector2(0, -12.14), Vector2(-0.965, -0.26), true)
	for x in [-2, -3, -4, -5]:
		assert_true(plan.revealed.has(Vector2i(x, -12)), "duct cell x %d lit" % x)
	var in_duct := plan.cable_seen().filter(func(piece: Array) -> bool: return (piece[0] as Vector2).x < -2.0)
	assert_gt(in_duct.size(), 4, "the cable along the duct's wall is drawn once the duct is lit")


func test_with_the_link_down_the_plan_keeps_the_last_place_and_learns_nothing() -> void:
	Sim.new_game("m02")
	var station: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	var console := station.consoles["robot"] as RobotConsole
	var robot := console.tunnel.robot
	console.lift_state = "down"
	robot.global_position = console.tunnel.to_global(Vector3(0, 0, -6.0))
	robot.set_light("lamp")
	await wait_physics_frames(2)
	console._refresh(0.1)
	assert_almost_eq(console._plan_robot.y, -6.0, 0.01)
	var known := console.plan.revealed.size()
	console._strength = 0.0
	robot.global_position = console.tunnel.to_global(Vector3(0, 0, -20.0))
	console._update_plan(robot, 0.1)
	assert_almost_eq(console._plan_robot.y, -6.0, 0.01, "the dot stays where the feed last put it")
	assert_eq(console.plan.revealed.size(), known, "nothing mapped without the feed")
	assert_false(console.plan.is_revealed(Vector2(0, -20)))
