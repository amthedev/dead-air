extends GutTest
## Every 3D object in every world the player sees stands on something (or is fixed to a wall or
## ceiling) and clips through nothing (WorldQa, dev/world_qa.gd). Allan: "check every 3D object:
## is it floating, or clashing with another?"

const WORLDS := [["bridge", "m01"], ["yard", "m01"], ["metro", "m01"], ["tunnel", "m01"],
	["tunnel", "m02"], ["station", "m01"], ["station", "m02"], ["aurora", "m03"], ["station", "m03"]]


func after_all() -> void:
	Station.merge_geometry = true


func test_no_floating_or_clashing_objects() -> void:
	Station.merge_geometry = false
	for spec in WORLDS:
		Sim.new_game(spec[1])
		var root := WorldQa.build(spec[0])
		add_child(root)
		await wait_frames(2)
		var qa := WorldQa.new()
		qa.prepare(root)
		await wait_physics_frames(2)
		var found := qa.problems()
		assert_eq(found.size(), 0, "%s (%s): %s" % [spec[0], spec[1], "\n".join(found)])
		assert_gt(qa.object_count(), 10, "%s has objects to check" % spec[0])
		root.queue_free()
		await wait_frames(1)
