extends GutTest
## The power room's upkeep in the real station (UpkeepRoom; Allan, 20/10): the week's cans stand by the
## door as the stock stands, a bottom can is free only once the one on it has gone, the TURNO 213 can
## stands only on night 3, the diesel log says what was taken, and the refuel by nobody waits for the
## power room to be empty.

var station: Station


func _start(mission: String) -> void:
	Sim.new_game(mission)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_physics_frames(3)


func after_each() -> void:
	get_tree().paused = false


func _room() -> UpkeepRoom:
	return station.get_node("Upkeep") as UpkeepRoom


func _standing(room: UpkeepRoom) -> int:
	var n := 0
	for s: Dictionary in room._slots:
		if s["can"] != null:
			n += 1
	return n


func test_the_cans_by_the_door_are_the_stock() -> void:
	await _start("m02")
	var room := _room()
	assert_eq(room._slots.size(), 18, "room for the week's eighteen")
	assert_eq(_standing(room), Sim.sim.upkeep.cans, "what stands there is what is left")
	Sim.sim.upkeep.cans = 4
	room.refresh()
	assert_eq(_standing(room), 4, "taken away as the stock goes down")
	Sim.sim.upkeep.cans = 7
	room.refresh()
	assert_eq(_standing(room), 7)


func test_a_bottom_can_is_free_only_with_none_on_it() -> void:
	await _start("m02")
	var room := _room()
	for s: Dictionary in room._slots:
		var above := int(s.get("above", -1))
		if s["can"] == null:
			continue
		var covered := above >= 0 and room._slots[above]["can"] != null
		assert_eq((s["area"] as Interactable).enabled, not covered, "a can under another cannot be taken")


func test_stacks_fill_from_the_bottom() -> void:
	await _start("m02")
	var room := _room()
	for s: Dictionary in room._slots:
		var below := int(s.get("below", -1))
		if s["can"] != null and below >= 0:
			assert_not_null(room._slots[below]["can"], "no can stands on nothing")


func test_the_turno_213_can_stands_only_on_night_three() -> void:
	await _start("m03")
	assert_not_null(_room()._can213, "night 3: one too many")
	assert_true(_room()._area213.enabled)


func test_no_turno_213_can_on_other_nights() -> void:
	await _start("m02")
	assert_null(_room()._can213)
	assert_false(_room()._area213.enabled)


func test_the_log_says_what_was_taken() -> void:
	await _start("m02")
	var room := _room()
	assert_string_contains(room.log_text(), tr("upkeep.log.empty"))
	Sim.intent({"type": "upkeep.take_can"})
	var text := room.log_text()
	assert_string_contains(text, tr("upkeep.log.line") % [1, MissionClock.format(Sim.sim.clock.time_s)])


func test_the_refuel_by_nobody_waits_for_an_empty_room() -> void:
	await _start("m04")
	var room := _room()
	var stock := Sim.sim.upkeep.cans
	Sim.sim.upkeep.queue_ghost({"cans": 1, "fuel": 10})
	station.player.global_position = Vector3(-8.0, 0.0, 4.0)   # in the power room
	await wait_seconds(5.0)
	assert_eq(Sim.sim.upkeep.cans, stock, "not while he is in there")
	station.player.global_position = Vector3(0.0, 0.0, -4.0)   # out of it
	await wait_seconds(5.0)
	assert_eq(Sim.sim.upkeep.cans, stock - 1, "a can gone once nobody is there")
	assert_eq(_standing(room), stock - 1, "and gone from its stack")
	assert_eq(str((Sim.sim.upkeep.diesel_log.back() as Dictionary)["who"]), "ghost")


func test_the_day_tank_shows_the_diesel() -> void:
	await _start("m02")
	var room := _room()
	Sim.sim.upkeep.fuel = 25.0
	room._show_level(25.0)
	var low := room._glass_fluid.scale.y
	room._show_level(90.0)
	assert_gt(room._glass_fluid.scale.y, low * 3.0, "the sight glass rises with the tank")


## One thing in the hands at a time (Allan, 20/10: "se pegar o extintor e o galão ao mesmo tempo, buga
## tudo"): with a can, the extinguisher stays on its stand; with the extinguisher, no can comes off.
func test_no_extinguisher_with_a_can_in_hand() -> void:
	await _start("m02")
	Sim.intent({"type": "upkeep.take_can"})
	station.player.body.hauling = true
	var ext := station.get("_extinguisher") as Extinguisher
	ext._take()
	assert_false(ext.carried, "the can is in his hand: the extinguisher stays")


func test_no_can_with_the_extinguisher_in_hand() -> void:
	await _start("m02")
	var ext := station.get("_extinguisher") as Extinguisher
	ext._take()
	assert_true(ext.carried)
	var room := _room()
	var stock := Sim.sim.upkeep.cans
	for i in room._fill_order():
		if room._slots[i]["can"] != null:
			room._take(i)
			break
	await wait_seconds(1.5)
	assert_eq(Sim.sim.upkeep.held, "", "no can comes off with the extinguisher in his hands")
	assert_eq(Sim.sim.upkeep.cans, stock)
	assert_eq(room._job, "")


## On a job his eyes stay on the work: the look stick (as the mouse) does not turn him.
func test_the_view_does_not_turn_on_a_job() -> void:
	await _start("m02")
	var p := station.player
	p.task_lock = true
	var yaw := p.rotation.y
	Input.action_press("look_right", 1.0)
	for k in 10:
		p._physics_process(1.0 / 30.0)
	assert_almost_eq(p.rotation.y, yaw, 0.0001, "on a job: he does not turn")
	p.task_lock = false
	for k in 10:
		p._physics_process(1.0 / 30.0)
	Input.action_release("look_right")
	assert_ne(p.rotation.y, yaw, "off the job, the stick turns him again")
