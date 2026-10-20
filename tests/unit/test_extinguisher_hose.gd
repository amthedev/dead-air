extends GutTest
## The extinguisher in the hand (Allan 16/10): the body low on the right, the discharge hose hanging
## from its valve and the nozzle held ahead in the other hand (hands not shown), the powder out of
## the horn; the stand stays on the floor.

var ext: Extinguisher
var player: Player


func before_each() -> void:
	Sim.new_game("m01")
	player = Player.new()
	add_child_autofree(player)
	ext = Extinguisher.new()
	ext.player = player
	add_child_autofree(ext)
	await wait_process_frames(2)


func test_taking_it_splits_the_model_into_stand_body_nozzle_and_hose() -> void:
	ext._take()
	await wait_process_frames(3)
	assert_true(ext.carried)
	assert_not_null(ext._held, "the body in the hand")
	assert_not_null(ext._nozzle, "the nozzle in the other")
	assert_not_null(ext._hose.mesh, "the hose hangs between")
	var stand := (ext._model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
	assert_lt(stand.end.y, Extinguisher.STAND_TOP + 0.01, "only the stand stays on the floor")
	var body := (ext._held.get_child(0) as MeshInstance3D).get_aabb()
	assert_gt(body.position.y, Extinguisher.STAND_TOP - 0.01, "the body carries no stand")
	# no hose left strapped to the body: nothing out at the hose's old line below the valve
	var meshes := ext._held.get_child(0) as MeshInstance3D
	var strapped := 0
	for s in meshes.mesh.get_surface_count():
		var v: PackedVector3Array = meshes.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			if p.y > 0.2 and p.y < Extinguisher.OUTLET.y - 0.02 and Vector2(p.x, p.z).distance_to(Extinguisher.AXIS) > Extinguisher.BODY_R + 0.01 and p.x < -0.07:
				strapped += 1
	assert_lt(strapped, 8, "the model's own strapped hose is gone (the rope is the hose now; a stray corner of a boundary triangle may remain)")


func test_hose_joins_valve_and_horn_and_hangs() -> void:
	ext._take()
	for i in 90:
		ext._process(1.0 / 60.0)
	var a := ext._outlet.global_position
	var b := ext._tail.global_position
	assert_lt(ext._rope[0].distance_to(a), 0.001, "pinned at the valve's outlet")
	assert_lt(ext._rope[Extinguisher.ROPE_N - 1].distance_to(b), 0.001, "and at the horn's rear")
	var low := 1e9
	var len_sum := 0.0
	for i in Extinguisher.ROPE_N - 1:
		len_sum += ext._rope[i].distance_to(ext._rope[i + 1])
		low = minf(low, ext._rope[i].y)
	assert_lt(low, minf(a.y, b.y) - 0.02, "it sags under its own weight")
	assert_almost_eq(len_sum, Extinguisher.ROPE_LEN, 0.03, "it does not stretch")


func test_powder_comes_out_of_the_horn_and_stops_with_the_trigger() -> void:
	ext._take()
	assert_false(ext._jet.emitting)
	ext._spray(true)
	assert_true(ext._jet.emitting)
	assert_true(ext._cloud.emitting)
	# its mouth, in his raised right fist, points at what the crosshair looks at 3 m ahead
	var target := player.camera.global_transform * Vector3(0, 0, -3.0)
	var out := -ext._mouth.global_basis.z
	assert_gt((target - ext._mouth.global_position).normalized().dot(out), 0.99, "the horn aims where he looks")
	assert_gt(-player.camera.global_basis.z.dot(out), 0.9, "ahead, not off to the side")
	ext._spray(false)
	assert_false(ext._jet.emitting)


func test_putting_it_down_gives_the_stand_its_body_back() -> void:
	ext._take()
	await wait_process_frames(2)
	ext._put_down()
	await wait_process_frames(2)
	assert_false(ext.carried)
	var m := (ext._model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
	assert_gt(m.end.y, 0.5, "the whole extinguisher stands again")
