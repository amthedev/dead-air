extends GutTest
## What the station tells the player (13/10 UX audit): Hellem's trust shows as how she takes what
## you say, never as a number; the wall clocks keep the mission's time.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	Sim.stop()


func _all_notes() -> Array[String]:
	var subs := station._subtitles
	var out: Array[String] = [subs._note.text]
	for n in subs._notes:
		out.append(str(n["text"]))
	return out


func test_a_refused_argument_shows_her_hesitating() -> void:
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	Sim.intent({"type": "signal.observe", "id": "S02"})
	Sim.intent({"type": "radio.contest", "evidence": "S02"})
	assert_true(_all_notes().has(tr("note.trust_down")))


func test_the_wall_clocks_keep_mission_time() -> void:
	assert_eq(station._clocks.size(), 2, "radio room and archive")
	Sim.sim.advance(Sim.sim.time_until("03:30"))
	station._update_clocks(Sim.sim)
	var minute := station._clocks[0]["minute"] as Node3D
	var turned := wrapf(float(minute.get_meta("rest")) - minute.rotation.z, 0.0, TAU)
	assert_almost_eq(turned, PI, 0.01, "half past: the minute hand at 6")


func test_a_load_that_would_overload_asks_first() -> void:
	var field := station.consoles["field"] as FieldControl
	field._refresh(0.1)
	var p := Sim.sim.power
	Sim.intent({"type": "power.switch", "load": "sg_n2", "on": true})   # 10 U on at the start + 2 = 12 of 12
	assert_true(p.breaker_ok)
	var row: Button = field._load_rows.button("elevator")
	assert_lt(p.free_units(), p.units("elevator"), "the elevator would not fit")
	row.toggled.emit(true)
	assert_false(p.is_switched("elevator"), "first press: only the warning")
	assert_true(p.breaker_ok)
	field._load_rows.refresh(p)
	assert_string_contains(row.text, tr("power.overload") % [p.units("elevator"), maxi(p.free_units(), 0)])
	row.toggled.emit(true)
	assert_true(p.is_switched("elevator"), "second press: on, and over")
	assert_false(p.breaker_ok, "the breaker trips")


func test_a_refused_reset_says_why() -> void:
	var p := Sim.sim.power
	for id in ["pump", "elevator"]:
		Sim.intent({"type": "power.switch", "load": id, "on": true})
	assert_false(p.breaker_ok)
	while p.lockout_left > 0.0:
		Sim.sim.advance(1.0)
	Sim.intent({"type": "power.reset_breaker"})
	assert_true(_all_notes().has(tr("note.reset_refused") % [p.demand(), p.capacity]))
