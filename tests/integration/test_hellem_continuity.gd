extends GutTest
## Hellem is a person through the week (Allan 18/10): the leg she hurt at the bridge on night 1
## stays hurt the nights after (she limps, stands off it, won't climb the K-49 shaft), and she
## reacts when the night reveals something instead of standing still.


func after_each() -> void:
	Sim.sim = null


func test_the_leg_hurt_on_night_1_is_carried_through_every_night() -> void:
	var m01 := Simulation.create("m01")
	m01.mara.injured = true
	var r1 := m01.campaign_results()
	assert_true(bool(r1.get("injured", false)), "night 1 reports her hurt")
	var m02 := Simulation.create("m02")
	m02.apply_carry(r1)
	assert_true(m02.world.is_flag("hellem.leg"), "night 2: still hurt")
	var m03 := Simulation.create("m03")
	m03.apply_carry(m02.campaign_results())
	assert_true(m03.world.is_flag("hellem.leg"), "night 3")
	var m04 := Simulation.create("m04")
	m04.apply_carry(m03.campaign_results())
	assert_true(m04.world.is_flag("hellem.leg"), "night 4")
	var m05 := Simulation.create("m05")
	m05.apply_carry_all({"m01": r1})
	assert_true(m05.world.is_flag("hellem.leg"), "night 5 (from night 1's results)")


func test_a_healthy_night_1_leaves_her_leg_alone() -> void:
	var m01 := Simulation.create("m01")
	var m02 := Simulation.create("m02")
	m02.apply_carry(m01.campaign_results())
	assert_false(m02.world.is_flag("hellem.leg"))


func test_with_the_leg_hurt_she_will_not_climb_down_the_shaft() -> void:
	var sim := Simulation.create("m05")
	var said: Array[String] = []
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: said.append(key))
	sim.world.set_flag("hellem.leg", true)
	sim.world.set_flag("k49.open", true)
	sim.world.set_flag("robot.lost", true)
	sim.world.trust = 90
	var r := sim._start_task("descend_k")
	assert_false(bool(r.get("accepted", true)), "she says no")
	assert_true(said.has("m05.mara.descend_leg"), "with her own reason")


func test_in_the_station_she_limps_and_stands_off_the_leg() -> void:
	Sim.new_game("m02")
	Sim.sim.world.set_flag("hellem.leg", true)
	var station: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_process_frames(10)
	var mara := station._mara
	assert_not_null(mara)
	assert_true(mara._limp)
	mara._play("Idle")
	assert_eq(mara._clip, MaraActor.HURT_IDLE, "standing: her weight off the hurt leg")
	assert_not_null(mara._splint, "a splint on the hurt shin")
	var sk: Skeleton3D = mara._model.find_children("*", "Skeleton3D", true, false)[0]
	var knee := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightLeg"))).origin
	var foot := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightFoot"))).origin
	var mid := knee.lerp(foot, MaraActor.SPLINT_AT)
	var centre := Vector3.ZERO
	for mi: MeshInstance3D in mara._splint.find_children("*", "MeshInstance3D", true, false):
		centre = (mi.global_transform * mi.get_aabb()).get_center()
	assert_lt(centre.distance_to(mid), 0.06, "on the shin, between knee and ankle")
	mara._turning = true
	mara._play("Idle")
	assert_true(mara._clip.begins_with("z/hurt_turn"), "turning on the spot: hops on the good leg")
	mara._turning = false


func test_a_revelation_makes_her_turn_and_react() -> void:
	Sim.new_game("m02")
	var station: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_process_frames(10)
	var mara := station._mara
	Sim.event_emitted.emit("hellem_react_stunned")
	assert_eq(mara._reacts.size(), 1, "the reaction waits for her")
	var shown := false
	for i in 400:
		await wait_process_frames(1)
		if mara._once == MaraActor.REACT_CLIPS["stunned"]:
			shown = true
			break
	assert_true(shown, "she shows it once she is free")


func test_on_the_hurt_leg_an_errand_waits_for_her_to_get_there() -> void:
	var sim := Simulation.create("m02")
	sim.world.set_flag("hellem.leg", true)
	var there := [false]
	sim.mara_at_task_spot = func(_id: String) -> bool: return there[0]
	sim._start_task("reset_breaker")
	assert_false(sim.task.is_empty())
	sim._update_task(500.0)
	assert_false(sim.task.is_empty(), "still limping down the corridor: not done")
	there[0] = true
	sim._update_task(500.0)
	assert_true(sim.task.is_empty(), "there, it gets done")
