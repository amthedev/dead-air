extends GutTest
## A night resumed from a save is built as that night: "Continue" used to build night 1's station
## and then load a later night into it (no load recorder on night 2, night 1's objective).

const SLOT := "resume_test"
var station: Station


func after_each() -> void:
	if FileAccess.file_exists(SaveSystem.DIR + SLOT + ".json"):
		DirAccess.remove_absolute(SaveSystem.DIR + SLOT + ".json")
	if Engine.get_main_loop().has_meta("load_slot"):
		Engine.get_main_loop().remove_meta("load_slot")


func _save_night(mission: String) -> void:
	Sim.new_game(mission)
	Sim.sim.advance(Sim.sim.time_until("01:31") if mission == "m02" else 300.0)
	assert_true(SaveSystem.save(SLOT))


func test_continue_builds_the_saved_nights_station() -> void:
	_save_night("m02")
	Sim.new_game()   # what the main menu had running: night 1
	Engine.get_main_loop().set_meta("load_slot", SLOT)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	assert_eq(Sim.sim.mission_id, "m02")
	assert_true(station.consoles.has("recorder"), "night 2's load recorder is in the radio room")
	assert_true(station.consoles.has("works_log"), "night 1's works log stays on the archive desk")
	assert_eq(Sim.sim.locks.state("plan_1971"), Locks.OPEN, "and night 2's plan is out of its tube")
	assert_almost_eq(Sim.sim.clock.time_s, MissionClock.parse("01:31"), 2.0, "the save's time")
	var rules: Array = station.hint._rules
	assert_gt(rules.size(), 0)
	assert_string_contains(JSON.stringify(rules), "obj.m02", "the objective follows night 2's rules")


func test_mission_of_reads_the_save() -> void:
	_save_night("m02")
	assert_eq(SaveSystem.mission_of(SLOT), "m02")
	assert_eq(SaveSystem.mission_of("no_such_slot"), "")
