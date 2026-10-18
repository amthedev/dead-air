extends GutTest
## Door K-49 (chapter 4) in the real station: the open leaf clears the pulled-out shelf, the shelf's
## way out keeps clear of the walls, the leaf is solid, and the bar welded across its gap is cut
## through by the flame where it plays on it (finishing audit 15/10).

var station: Station


func before_each() -> void:
	Sim.new_game("m04")
	# door K-49 found behind the archive shelf on an earlier night (it is never found for you: Allan 17/10)
	Sim.sim.world.set_flag("k49.found", true)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_process_frames(3)


## The leaf's mesh points, in the leaf node's space.
func _leaf_points(leaf: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m in leaf.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.name.begins_with("Kerf"):
			continue
		var x := leaf.global_transform.affine_inverse() * mi.global_transform
		var faces := mi.mesh.get_faces()
		for i in range(0, faces.size(), 5):
			out.append(x * faces[i])
	return out


func test_open_leaf_clears_the_shelf_all_the_way() -> void:
	var door := station.get_node("KDoor") as Node3D
	var leaf := door.get_node("Leaf") as Node3D
	var shelf := station.get_node("Shelf2") as Node3D
	assert_almost_eq(shelf.position.x, Station.SHELF_OUT.x, 0.001, "night four: the shelf stands in its corner")
	var pts := _leaf_points(leaf)
	assert_gt(pts.size(), 500)
	var boxes: Array = []   # [inverse transform, aabb] of every mesh on the shelf
	for m in shelf.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.is_visible_in_tree():
			boxes.append([mi.global_transform.affine_inverse(), mi.get_aabb().grow(0.02)])
	var worst := ""
	for deg in range(0, int(Station.K_OPEN_DEG) + 1, 5):
		leaf.rotation_degrees.y = -deg
		for p in pts:
			var g := leaf.global_transform * p
			for b in boxes:
				if (b[1] as AABB).has_point((b[0] as Transform3D) * g):
					worst = "%d°" % deg
	assert_eq(worst, "", "the swinging leaf comes within 2 cm of the shelf")


func test_leaf_is_solid() -> void:
	var leaf := station.get_node("KDoor/Leaf") as Node3D
	var bodies := leaf.find_children("*", "AnimatableBody3D", true, false)
	assert_eq(bodies.size(), 1)
	assert_eq((bodies[0] as Node).find_children("*", "CollisionShape3D", false, false).size(), 1)


func test_shelf_way_out_keeps_off_the_walls() -> void:
	var shelf := station.get_node("Shelf2") as Node3D
	var box := AABB()
	var first := true
	for m in shelf.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.is_visible_in_tree():
			var b := shelf.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
	for i in 41:
		station._shelf_pose(shelf, i / 40.0)
		for c in 8:
			var g := shelf.global_transform * box.get_endpoint(c)
			assert_gt(g.x, -10.9, "west wall at e=%.2f" % (i / 40.0))
			assert_lt(g.z, -1.35, "corridor wall at e=%.2f" % (i / 40.0))


func test_flame_cuts_the_bar_where_it_plays() -> void:
	var bar := station._weld
	assert_not_null(bar)
	assert_false(bar.severed())
	# held on the top row, ahead of the face: it heats and cuts there first, its slag drops
	var top := bar.cells[WeldBar.ROWS - 1]
	var flame := bar.to_global(Vector3(WeldBar.FACE_X + 0.02, top.position.y, WeldBar.KERF_Z))
	var t := 0.0
	while not bar.cut[WeldBar.ROWS - 1] and t < 200.0:
		bar.burn(flame, 0.1)
		t += 0.1
	assert_true(bar.cut[WeldBar.ROWS - 1], "the row under the flame is cut through")
	assert_false(top.visible)
	assert_false(bar.cut[0], "the far row still holds")
	assert_gt(bar.heat[WeldBar.ROWS - 2], bar.heat[0], "the heat runs along the kerf from the cut")
	var slag := bar.find_children("*", "MeshInstance3D", false, false).filter(func(n: Node) -> bool: return n.has_meta("qa_float_ok"))
	assert_eq(slag.size(), 1, "its slag")
	for i in 60:
		bar._process(1.0 / 30.0)
	var drop := slag[0] as MeshInstance3D
	assert_almost_eq(drop.position.y, bar._ground_at(drop.position) + WeldBar.SLAG_R * 0.4, 0.002, "it fell and lies on the door's sill")
	assert_gt(drop.position.y, WeldBar.SILL_Y, "on top of the sill, not inside it")
	assert_true(bar.snap_rest(), "the rest gives when the leaf lets go")
	assert_true(bar.severed())


func test_hellem_pulls_it_open_after_the_cut() -> void:
	Sim.intent({"type": "mara.task", "task": "cut_k49"})
	Sim.sim.task["left"] = 0.01
	await wait_seconds(0.5)
	assert_true(Sim.sim.world.is_flag("k49.open"))
	assert_true(station._k49_open)
	assert_true(station._weld.severed(), "the kerf is through before anything else")
	var leaf := station.get_node("KDoor/Leaf") as Node3D
	var hellem := station._mara
	assert_eq(hellem.door_handle, station._k_handle, "she is sent to its handle")
	assert_eq(leaf.rotation_degrees.y, 0.0, "free, it stays shut until someone pulls it")
	assert_eq(hellem._wanted_spot(Sim.sim, ""), "k49_pull", "clear of its swing, at its latch edge")
	# her hand on the handle pulls it for a moment, then lets go: it swings on and stops by itself
	hellem.set_process(false)
	hellem.door_pull = "pull"
	await wait_seconds(0.6)
	assert_lt(leaf.rotation_degrees.y, -2.0, "it follows the pull")
	hellem.door_pull = "let_go"
	await wait_seconds(11.0)
	assert_almost_eq(leaf.rotation_degrees.y, -Station.K_OPEN_DEG, 1.5)
	assert_null(hellem.door_handle, "once it has stopped she is free to go")


func test_cut_crawls_down_the_kerf_row_by_row() -> void:
	# Allan 16/10: she approached the seam and heated and cut little by little until it was through (the torch
	# used to sway back and forth): the flame follows the first whole row from the top, a row at a time.
	var bar := station._weld
	var order: Array[int] = []
	var t := 0.0
	var seen := PackedInt32Array()
	assert_almost_eq(bar.next_row_y(), bar.to_global(Vector3(0, bar.cells[WeldBar.ROWS - 1].position.y, 0)).y, 0.001, "the top row first")
	while not bar.severed() and t < 200.0:
		var y := bar.next_row_y()
		var flame := Vector3(bar.to_global(Vector3(WeldBar.FACE_X + 0.015, 0.0, WeldBar.KERF_Z)).x, y, bar.to_global(Vector3(0, 0, WeldBar.KERF_Z)).z)
		bar.burn(flame, 0.1)
		t += 0.1
		for i in WeldBar.ROWS:
			if bar.cut[i] and not seen.has(i):
				seen.append(i)
				order.append(i)
	assert_true(bar.severed(), "through")
	assert_eq(order, [6, 5, 4, 3, 2, 1, 0], "from the top down, one row after another")
	assert_gt(t, 25.0, "not in a few seconds: a game minute for the kerf, give or take")
	assert_lt(t, 75.0, "and done well before the task's 180 game s run out")
