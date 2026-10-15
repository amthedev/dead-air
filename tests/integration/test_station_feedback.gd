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
	await _handle_landed()   # (the note comes as the breaker handle lands)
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


## Frames until the breaker handle has landed where the Simulation put it (at most 1.5 s).
func _handle_landed() -> void:
	var frames := 0
	while PowerConsole.breaker_shown() != Sim.sim.power.breaker_ok and frames < 90:
		await wait_process_frames(1)
		frames += 1


func test_the_lights_go_out_as_the_breaker_handle_lands_and_come_back_as_it_goes_home() -> void:
	# docs/ACABAMENTO.md, the effect after its cause: the Simulation trips at once, but the rooms went
	# dark (with a relay) before the handle had moved. They follow the handle now, both ways.
	var power := station.consoles["power"] as PowerConsole
	var lever: Node3D = power.get("_main_lever")
	var at_landing := {}   # the handle's angle and the lights, as the panel says it has landed
	power.breaker_landed.connect(func(ok: bool) -> void:
		at_landing[ok] = [float(lever.get_meta("angle")), station.get("_lights_on")])
	await wait_frames(2)
	Sim.sim.run_effects([{"blackout": 1}])
	assert_false(Sim.sim.power.breaker_ok, "the Simulation trips at once")
	assert_true(PowerConsole.fed("lights"), "lit while the handle is still up")
	await _handle_landed()
	assert_almost_eq(float(at_landing[false][0]), PowerConsole.LEVER_TRIPPED, 0.01, "dark only with the handle on its stop")
	assert_false(at_landing[false][1], "and dark on that very frame")
	assert_false(PowerConsole.fed("lights"))
	await wait_process_frames(1)
	assert_false(station.get("_lights_on"), "the rooms are dark")
	while Sim.sim.power.lockout_left > 0.0:
		Sim.sim.advance(1.0)
	power._reset_breaker()
	assert_true(Sim.sim.power.breaker_ok)
	await wait_process_frames(1)
	assert_false(PowerConsole.fed("lights"), "still dark while the handle rises")
	assert_eq(power._breaker.text, tr("power.breaker_tripped"), "and the screen does not call it OK yet")
	await _handle_landed()
	assert_almost_eq(float(at_landing[true][0]), 0.0, 0.01, "lit only with the handle home")
	assert_true(at_landing[true][1], "and lit on that very frame")
	await wait_process_frames(1)
	assert_true(station.get("_lights_on"), "the rooms are lit again")


## The main breaker's lever answers when there is nothing to reset (audit 15/10: it did nothing).
func test_the_breaker_lever_says_it_is_already_on() -> void:
	var power := station.consoles["power"] as PowerConsole
	assert_true(Sim.sim.power.breaker_ok)
	power._reset_breaker()
	assert_true(_all_notes().has(tr("note.breaker_already_on")))


## A note stays as long as it takes to read, whatever its caller asked (audit 15/10: the chapter
## intros had 7 s for up to 32 words; "switch something off and reset it" had 3 s).
func test_a_note_stays_long_enough_to_read() -> void:
	var subs := station._subtitles
	var words := "um dois três quatro cinco seis sete oito nove dez onze doze treze catorze quinze"
	subs._note_left = 0.0
	subs.show_note(words, 3.0)
	assert_almost_eq(subs._note_left, 1.0 + 15.0 / Subtitles.WORDS_PER_SECOND, 0.01)
	subs._note_left = 0.0
	subs.show_note("Salvo", 3.0)
	assert_eq(subs._note_left, 3.0, "a short note keeps its caller's time")


## The same note again renews its time instead of queueing copies (inspection 15/10: five pulls on
## the lever made 20 s of one sentence).
func test_the_same_note_twice_is_not_queued() -> void:
	var subs := station._subtitles
	subs._note_left = 0.0
	subs._notes.clear()
	subs.show_note("Carga 13/12 U", 3.0)
	subs.show_note("Salvo", 3.0)
	subs.show_note("Carga 13/12 U", 3.0)
	subs.show_note("Salvo", 3.0)
	assert_eq(subs._notes.size(), 1, "one copy of each")
