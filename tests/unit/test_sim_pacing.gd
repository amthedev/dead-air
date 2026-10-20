extends GutTest
## The clock's pace (scripts/autoload/sim.gd): the skip to the Eco is for the night Hellem walks to
## the station and arrives safe (chapter 1), never for a night she only left (audit 13/10: with
## Hellem gone, chapter 5 ran to its end in about a minute).


func after_each() -> void:
	Sim.stop()


func _skip_after(seconds: float) -> bool:
	for i in int(seconds):
		Sim._update_skip(1.0)
	return Sim.skip_to_eco


func test_chapter_1_skips_once_she_is_safe() -> void:
	Sim.new_game("m01")
	assert_false(_skip_after(12.0), "still out in the city")
	Sim.sim.mara.state = MaraAgent.ARRIVED
	assert_true(_skip_after(12.0), "she made it: nothing left to decide")


func test_chapter_5_without_hellem_does_not_skip() -> void:
	Sim.new_game("m05")
	Sim.sim.world.set_flag("hellem.left", true)
	Sim.sim.world.set_flag("mara.in_station", false)
	assert_false(_skip_after(30.0), "the final night is played, not skipped")


func test_chapter_4_walk_out_does_not_skip() -> void:
	Sim.new_game("m04")
	Sim.sim.world.set_flag("mara.in_station", false)   # she walked out (low trust)
	assert_false(_skip_after(30.0), "the robot may still be down in the gallery")


func test_a_settled_night_offers_the_wait() -> void:
	Sim.new_game("m02")
	assert_false(Sim.sim.night_settled())
	Sim.sim.world.set_flag("k.cut", true)
	assert_false(Sim.sim.night_settled(), "Teo's last window is still ahead")
	Sim.sim.advance(Sim.sim.time_until("03:22"))
	assert_true(Sim.sim.night_settled())
	Sim.wait_for_eco = true
	Sim._update_skip(1.0)
	assert_true(Sim.skip_to_eco)
	Sim.sim.advance(Sim.sim.time_until("04:12:30"))
	Sim._update_skip(1.0)
	assert_false(Sim.skip_to_eco, "back to normal once the Eco begins")


func test_speech_stops_the_fast_forward() -> void:
	Sim.new_game("m01")
	Sim.fast_forward = true
	Sim.sim.line_requested.emit("m01.mara.first", true)
	assert_false(Sim.fast_forward)


## Chapter 1's CAM-03 anomaly (03:24, 20 game seconds) is played at the clock's own pace: no walk's
## 4×, no 12× wait, no skip (playtest 13/10: 2.5 real seconds, missed by everyone).
func test_cam03_anomaly_is_never_hurried() -> void:
	Sim.new_game("m01")
	Sim.traveling = true
	assert_eq(Sim.pace(), Sim.TRAVEL_SPEEDUP, "a walk hurries the clock")
	Sim.fast_forward = true
	assert_eq(Sim.pace(), Sim.WAIT_SPEEDUP, "and so does waiting")
	Sim.sim.advance(Sim.sim.time_until("03:24:01"))
	assert_true(Sim.sim.world.is_flag("cam03.anomaly"), "the anomaly is on")
	assert_true(Sim.live_moment())
	assert_eq(Sim.pace(), 1.0, "neither the walk nor the wait hurries it")
	Sim.skip_to_eco = true
	assert_eq(Sim.pace(), 1.0, "nor the skip to the Eco")
	Sim.skip_to_eco = false
	Sim._process(0.1)
	assert_false(Sim.fast_forward, "the wait stops, as when someone speaks")
	Sim.sim.advance(Sim.sim.time_until("03:24:21"))
	assert_false(Sim.live_moment(), "over after its 20 seconds")
	Sim.traveling = true
	assert_eq(Sim.pace(), Sim.TRAVEL_SPEEDUP, "the walk hurries again")


func test_other_chapters_have_no_live_moment_by_default() -> void:
	Sim.new_game("m02")
	Sim.sim.world.set_flag("cam03.anomaly", true)
	assert_false(Sim.live_moment(), "only where mission.json asks for it")


## After the Eco nothing is left to decide: its first moments at their own pace, then the closing
## minutes hurry wherever the player is (playtest 13/10: ~90 real seconds of waiting).
func test_the_closing_minutes_hurry_after_the_eco() -> void:
	for mission in ["m01", "m02", "m03", "m04"]:
		Sim.new_game(mission)
		Sim.sim.advance(Sim.sim.time_until("04:12:01"))
		assert_true(Sim.sim.eco_active, "%s: the Eco has begun" % mission)
		for i in int(Sim.ECO_GRACE) - 1:
			Sim._update_after_eco(1.0)
		assert_eq(Sim.pace(), 1.0, "%s: the Eco itself at its own pace" % mission)
		Sim._update_after_eco(2.0)
		assert_true(Sim.hurry_after_eco, mission)
		assert_eq(Sim.pace(), Sim.WAIT_SPEEDUP, "%s: then the rest of the night hurries" % mission)


func test_the_last_chapter_plays_its_eco_out() -> void:
	Sim.new_game("m05")
	Sim.sim.advance(Sim.sim.time_until("04:12:01"))
	assert_true(Sim.sim.eco_active)
	Sim._update_after_eco(60.0)
	assert_false(Sim.hurry_after_eco, "its last three minutes still count (resolve_at_end)")
	assert_eq(Sim.pace(), 1.0)

## After the Eco the objective no longer waits for it (playtest 13/10: "Wait for the Eco at 04:12"
## through the closing minutes), in every chapter.
func test_the_objective_knows_the_eco_has_begun() -> void:
	for mission in ["m01", "m02", "m03", "m04", "m05"]:
		Sim.new_game(mission)
		var hint := ObjectiveHint.new()
		add_child_autofree(hint)
		Sim.sim.advance(Sim.sim.time_until("04:12:01"))
		assert_true(Sim.sim.eco_active, mission)
		var text := hint.current()
		assert_false(text.contains("04:12"), "%s: %s" % [mission, text])
		var expected := "obj.m05.eco" if mission == "m05" else "obj.eco_started"
		if mission == "m05" and int(Sim.sim.world.flag("ensaio.hold")) <= 0:
			expected = "obj.m05.d1"
		assert_eq(text, "▸ " + InputHints.format(ObjectiveHint.line(expected)), mission)


## Night 5 says what the two endings need with time left to do them (audit 15/10: from 03:50 there
## were 22 minutes, and Hellem's trip to the lab alone takes 25).
func test_the_last_night_tells_the_endings_in_time() -> void:
	Sim.new_game("m05")
	var hint := ObjectiveHint.new()
	add_child_autofree(hint)
	Sim.sim.advance(Sim.sim.time_until("03:21"))
	Sim.sim.world.set_flag("teo.contacted", true)   # (his call, if unanswered, comes first)
	assert_eq(hint.current(), "▸ " + InputHints.format(ObjectiveHint.line("obj.m05.choose")))
	var task_s := float((Sim.sim.mission_data()["tasks"] as Dictionary)["descend_k"]["seconds"])
	assert_gt(Sim.sim.seconds_to_eco(), task_s + 180.0, "time for the doors and Hellem's descent")
