extends GutTest
## Chapter 4 in the real station scene (CHAPTER_04): the gallery built from the K graph under Sala
## K, the robot reporting its position, repeaters on the floor, the map, door K-49 and Hellem.

var station: Station


func before_each() -> void:
	Sim.new_game("m04")
	# door K-49 found behind the archive shelf on an earlier night (it is never found for you: Allan 17/10)
	Sim.sim.world.set_flag("k49.found", true)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	get_tree().paused = false
	Sim.fast_forward = false


func _put_robot(x: float, z: float, y: float = -3.0) -> void:
	var tunnel := station.tunnel
	(station.consoles["robot"] as RobotConsole).lift_state = "down"
	station.lift.position.y = -Station.TUNNEL_DEPTH
	station.robot.global_position = tunnel.to_global(Vector3(x, y + 0.02, z))


func test_the_gallery_is_built_under_sala_k() -> void:
	var tunnel := station.tunnel
	assert_not_null(tunnel.line_k, "Line K gallery")
	assert_not_null(tunnel.get_node_or_null("KRack"), "Sala K is there too")
	# A floor under the robot all along the way to the lab (cast down from above each node).
	var space := tunnel.get_world_3d().direct_space_state
	var probes: Array[Vector2] = []
	for id in ["N0", "N1", "N3", "N6", "N7", "N8", "LAB"]:
		probes.append(Sim.sim.knet.nodes[id])
	for e in Sim.sim.knet.edges:   # mid-tunnel too, not only the junction cells
		if e["a"] != "SK" and e["b"] != "SK":
			probes.append((Sim.sim.knet.nodes[e["a"]] as Vector2).lerp(Sim.sim.knet.nodes[e["b"]], 0.5))
	for p in probes:
		var id := str(p)
		var from := tunnel.to_global(Vector3(p.x, -1.0, p.y))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -4, 0)))
		assert_false(hit.is_empty(), "floor at %s" % id)
		if not hit.is_empty():
			assert_almost_eq(tunnel.to_local(hit["position"]).y, -3.0, 0.05, "gallery floor at %s" % id)


func test_robot_reports_its_position_and_hears_the_chain() -> void:
	var rc := station.consoles["robot"] as RobotConsole
	var n1: Vector2 = Sim.sim.knet.nodes["N1"]
	_put_robot(n1.x, n1.y)
	rc._refresh(0.1)
	assert_true(Sim.sim.robot_in_k)
	assert_almost_eq(rc._strength, Sim.sim.k_signal(), 0.001)
	assert_gt(rc._strength, 0.05, "Sala K's rack alone: weak, but it hears (the antenna makes it strong)")


func test_repeaters_appear_on_the_floor() -> void:
	var rc := station.consoles["robot"] as RobotConsole
	var n1: Vector2 = Sim.sim.knet.nodes["N1"]
	_put_robot(n1.x, n1.y)
	rc._refresh(0.1)
	var drop := InputEventAction.new()
	drop.action = "robot_repeater"
	drop.pressed = true
	rc.focus_input(drop)
	assert_eq(Sim.sim.repeaters.size(), 1)
	station.tunnel.line_k.sync(Sim.sim)
	assert_eq(station.tunnel.line_k.find_children("Repeater", "Node3D", false, false).size(), 1)


func test_lost_link_backs_the_robot_up() -> void:
	var rc := station.consoles["robot"] as RobotConsole
	var n5: Vector2 = Sim.sim.knet.nodes["N5"]
	station.robot._trail = PackedVector3Array([station.tunnel.to_global(Vector3(n5.x, -2.98, n5.y + 20.0))])
	_put_robot(n5.x, n5.y)
	for i in 20:
		rc._refresh(0.1)
	assert_true(rc._backtracking, "no signal at the collapse: it backs up its trail")


func test_lab_targets_are_reachable_by_the_robot() -> void:
	var targets: Dictionary = Sim.sim.mission_data()["k_network"]["targets"]
	var tunnel := station.tunnel
	for id in targets:
		var t: Array = targets[id]
		var spot := Vector3(float(t[0]), -3.0, float(t[2]) + 1.2)
		var found := tunnel.target_near(tunnel.to_global(spot), tunnel.global_basis * Vector3(0, 0, -1))
		assert_eq(found, id, "the robot facing %s from 1.2 m" % id)
		if str(id).begins_with("lab_"):   # (the cells are reached along their tunnel, not from the north)
			assert_true(_robot_fits(spot), "room for the robot in front of %s (the lab's furniture is solid)" % id)


## True when the robot's body (0.5 x 0.42 x 0.62 m) standing at `spot` touches nothing but the floor.
func _robot_fits(spot: Vector3) -> bool:
	var tunnel := station.tunnel
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.36, 0.62)
	query.shape = box
	query.transform = Transform3D(tunnel.global_basis, tunnel.to_global(spot + Vector3(0, 0.25, 0)))
	query.exclude = [station.robot.get_rid()]
	return tunnel.get_world_3d().direct_space_state.intersect_shape(query, 4).is_empty()


func test_hellem_opens_door_k49() -> void:
	Sim.intent({"type": "mara.task", "task": "cut_k49"})
	Sim.sim.advance(181.0)
	assert_true(Sim.sim.world.is_flag("k49.open"))
	station._update_k_door(Sim.sim)
	assert_true(station._k49_open)
	var mara := station.get_node("Hellem") as MaraActor
	mara._process(0.1)
	assert_not_null(mara._scar, "the cut on her left cheek")


## PLAYTEST 03 n4 #5: the map in the feed's corner covered part of the lab's slide.
func test_the_map_steps_aside_while_the_slides_show() -> void:
	var rc := station.consoles["robot"] as RobotConsole
	var n1: Vector2 = Sim.sim.knet.nodes["N1"]
	_put_robot(n1.x, n1.y)
	rc._refresh(0.1)
	assert_true(rc._map.visible, "in the gallery, the map")
	Sim.sim.world.set_flag("lab.playing", true)
	rc._refresh(0.1)
	assert_false(rc._map.visible, "a slide on the wall: the picture is what matters")
	Sim.sim.world.set_flag("lab.playing", false)
	rc._refresh(0.1)
	assert_true(rc._map.visible, "and back after the video")


## The name on the last slide gets its own large line (it was the slide's small type, a blur on the
## robot's feed).
func test_the_operator_s_name_is_large_on_the_last_slide() -> void:
	var lk := station.tunnel.line_k
	Sim.sim.world.set_flag("lab.playing", true)
	Sim.sim.world.set_flag("lab.play_left", 100.0)
	lk.sync(Sim.sim)
	assert_false(lk._slide_name.visible, "the first slides carry no name")
	var body_size: int = lk._slides.font_size
	Sim.sim.world.set_flag("lab.play_left", 20.0)
	lk.sync(Sim.sim)
	assert_true(lk._slide_name.visible)
	assert_eq(lk._slide_name.text, StoryText.operator_name())
	assert_false(lk._slides.text.contains(StoryText.operator_name()), "only once, large")
	assert_gte(lk._slide_name.font_size, body_size * 2, "twice the slides' type")


## The reveal's note goes up at once and holds long enough to read; what it covered comes after.
func test_the_reveal_note_goes_first_and_holds() -> void:
	var subs := station._subtitles
	subs._notes.clear()
	subs._note_left = 0.0
	subs.show_note("Salvo", 3.0)
	Sim.sim.signals.discover("L2", Sim.sim.clock.time_s)
	assert_true(subs._note.text.contains("L2"), subs._note.text)
	assert_true(subs._note.text.contains(StoryText.operator_name()), "the name, filled in")
	assert_gte(subs._note_left, 9.0)
	assert_eq(str(subs._notes[0]["text"]), "Salvo", "the note it covered waits its turn")


## Allan, 15/10: the robot could be driven off its platform in the workshop. Up there it never moves.
func test_the_robot_stays_on_its_deck_up_in_the_workshop() -> void:
	var rc := station.consoles["robot"] as RobotConsole
	rc.lift_state = "up"
	station.lift.position.y = 0.0
	station.robot.global_position = Station.DOCK + Vector3(0, 0.02, 0)
	rc.focused = true
	var start := station.robot.global_position
	Input.action_press("move_forward")
	for i in 30:
		rc._refresh(0.1)
		await wait_physics_frames(1)
	Input.action_release("move_forward")
	rc.focused = false
	var moved := Vector2(station.robot.global_position.x - start.x, station.robot.global_position.z - start.z).length()
	assert_lt(moved, 0.05, "up in the workshop the levers do nothing")
	assert_true(station.has_node("LiftGuard"), "and a rail closes the shaft all round")
