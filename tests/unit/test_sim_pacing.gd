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
