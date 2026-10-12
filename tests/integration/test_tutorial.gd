extends GutTest
## The shift procedure teaches chapter 1 step by step, holds the clock until it ends, then the
## "what to do now" line follows the mission.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	Sim.hold = false
	Sim.fast_forward = false


func _tick() -> void:
	station.tutorial._process(0.1)


func test_shift_procedure_walks_through_the_basics() -> void:
	var t := station.tutorial
	var p := station.player
	t.start(true)
	assert_true(t.active)
	assert_true(Sim.hold, "the clock waits while the player learns")
	p.rotation.y += 2.5   # look around
	_tick()
	p.global_position = station.consoles["radio"].global_position + Vector3(0, 0, 1.2)   # walk to the radio
	_tick()
	p.enter_focus(station.consoles["radio"])
	_tick()
	Sim.intent({"type": "signal.observe", "id": "S01"})   # tuned to the bulletin
	_tick()
	p.exit_focus()
	_tick()
	Sim.intent({"type": "signal.observe", "id": "S02"})   # watched CAM-01
	_tick()
	p.enter_focus(station.consoles["board"])
	_tick()
	p.exit_focus()
	_tick()
	p.enter_focus(station.consoles["field"])
	_tick()
	Sim.fast_forward = true   # held the wait key
	_tick()
	assert_false(t.active, "every step done")
	assert_false(Sim.hold, "the mission clock runs again")


func test_what_to_do_now_follows_the_mission() -> void:
	var t := station.tutorial
	_tick()
	assert_eq(t._objective.text, "▸ " + Tutorial.format(tr("obj.m01.wait_call")))
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	_tick()
	assert_eq(t._objective.text, "▸ " + Tutorial.format(tr("obj.m01.answer")))


func test_skipping_releases_the_clock() -> void:
	var t := station.tutorial
	t.start(true)
	t.skip()
	assert_false(t.active)
	assert_false(Sim.hold)


func test_manual_has_every_page() -> void:
	for page in OperatorManual.PAGES:
		assert_ne(tr("manual.%s.title" % page), "manual.%s.title" % page)
		assert_ne(tr("manual.%s.body" % page), "manual.%s.body" % page)
