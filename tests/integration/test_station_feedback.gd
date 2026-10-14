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


func test_a_locked_out_reset_counts_down_and_says_why() -> void:
	# Playtest 13/10: four RESET presses in four seconds on a locked-out breaker, and nothing on the
	# console said why or for how long.
	var p := Sim.sim.power
	for id in ["pump", "elevator"]:
		Sim.intent({"type": "power.switch", "load": id, "on": true})
	assert_false(p.breaker_ok)
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	assert_eq(power._breaker.text, tr("power.breaker_over"), "still over capacity while it cools: it says so")
	for id in ["pump", "elevator"]:
		Sim.intent({"type": "power.switch", "load": id, "on": false})
	power._refresh(0.1)
	assert_true(power._reset.visible)
	assert_false(power._reset_ready, "a reset that cannot work is not lit")
	assert_eq(power._reset.text, tr("power.reset_locked") % PowerConsole.mmss(p.lockout_left))
	assert_eq(power._breaker.text, tr("power.breaker_cooling"))
	var left := PowerConsole.mmss(p.lockout_left)
	assert_eq(str(Sim.intent({"type": "power.reset_breaker"}).get("reason", "")), "locked_out")
	assert_true(_all_notes().has(tr("note.reset_locked") % left), "the refusal says for how long")
	Sim.sim.advance(10.0)
	power._refresh(0.1)
	assert_eq(power._reset.text, tr("power.reset_locked") % PowerConsole.mmss(p.lockout_left), "it counts down")
	while p.lockout_left > 0.0:
		Sim.sim.advance(1.0)
	power._refresh(0.1)
	assert_true(power._reset_ready, "lit once a reset can work")
	assert_eq(power._reset.text, tr("power.reset"))
	power._reset_breaker()
	assert_true(p.breaker_ok)


func test_a_trip_with_nothing_to_switch_off_says_to_wait() -> void:
	# The generator trap trips the breaker for five minutes with the load within capacity: "switch
	# something off" was the wrong advice.
	Sim.sim.run_effects([{"blackout": 300}])
	await wait_frames(1)
	assert_true(_all_notes().has(tr("note.breaker_locked") % PowerConsole.mmss(Sim.sim.power.lockout_left)))
	assert_false(_all_notes().has(tr("note.breaker") % [Sim.sim.power.demand(), Sim.sim.power.capacity]))


func test_a_refused_reset_says_why() -> void:
	var p := Sim.sim.power
	for id in ["pump", "elevator"]:
		Sim.intent({"type": "power.switch", "load": id, "on": true})
	assert_false(p.breaker_ok)
	while p.lockout_left > 0.0:
		Sim.sim.advance(1.0)
	Sim.intent({"type": "power.reset_breaker"})
	assert_true(_all_notes().has(tr("note.reset_refused") % [p.demand(), p.capacity]))
