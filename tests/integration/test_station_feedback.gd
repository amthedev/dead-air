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
