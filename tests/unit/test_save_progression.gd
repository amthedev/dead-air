extends GutTest
## The story goes on by itself (no chapter select): after a night ends the next one is where
## "Continue" goes, a save of the night in progress is resumed, a new shift clears the week.
## The real campaign and saves are moved aside (rename keeps their dates) and put back after.

const ASIDE := ".test_aside"


func _paths() -> Array[String]:
	var out: Array[String] = []
	for path in [SaveSystem.CAMPAIGN, SaveSystem.DIR + "quick.json", SaveSystem.DIR + "auto.json"]:
		out.append_array([path, path + ".bak", path + ".tmp"])   # the safe writes' backup and scratch file
	return out


func before_each() -> void:
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, path + ASIDE)


func after_each() -> void:
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		if FileAccess.file_exists(path + ASIDE):
			DirAccess.rename_absolute(path + ASIDE, path)


func _write_save(slot: String, mission: String, version: int = Simulation.SAVE_VERSION) -> void:
	DirAccess.make_dir_recursive_absolute(SaveSystem.DIR)
	var f := FileAccess.open(SaveSystem.DIR + slot + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": version, "sim": {"mission": mission}}))
	f.close()


func test_nothing_to_continue_before_the_first_shift() -> void:
	assert_eq(SaveSystem.next_chapter(), "")
	assert_eq(SaveSystem.resume(), {})


func test_a_new_shift_starts_on_night_one_and_clears_the_week() -> void:
	SaveSystem.record_campaign("m01", {"outcome": "silencio"})
	_write_save(SaveSystem.AUTO, "m02")
	SaveSystem.start_over()
	assert_eq(SaveSystem.next_chapter(), "m01")
	assert_false(SaveSystem.has_save(SaveSystem.AUTO), "old saves are gone")
	assert_eq(SaveSystem.campaign_results("m01"), {}, "old results are gone")
	assert_eq(SaveSystem.resume(), {"mission": "m01"})


func test_each_night_leads_to_the_next_and_the_last_to_the_end() -> void:
	SaveSystem.start_over()
	for i in SaveSystem.CHAPTERS.size() - 1:
		SaveSystem.advance_after(SaveSystem.CHAPTERS[i])
		assert_eq(SaveSystem.next_chapter(), SaveSystem.CHAPTERS[i + 1])
		assert_eq(SaveSystem.resume(), {"mission": SaveSystem.CHAPTERS[i + 1]})
	SaveSystem.advance_after("m05")
	assert_eq(SaveSystem.next_chapter(), "end")
	assert_eq(SaveSystem.resume(), {}, "after the last night there is nothing to continue")


func test_continue_resumes_the_night_in_progress() -> void:
	SaveSystem.start_over()
	SaveSystem.record_campaign("m01", {"outcome": "silencio"})
	SaveSystem.advance_after("m01")
	_write_save(SaveSystem.AUTO, "m02")
	assert_eq(SaveSystem.resume(), {"slot": SaveSystem.AUTO})


func test_a_finished_nights_save_is_not_resumed() -> void:
	SaveSystem.start_over()
	_write_save(SaveSystem.AUTO, "m01")
	SaveSystem.record_campaign("m01", {"outcome": "silencio"})
	SaveSystem.advance_after("m01")
	assert_eq(SaveSystem.resume(), {"mission": "m02"}, "the night ended: go on to the next")


func test_a_save_from_another_version_is_skipped() -> void:
	SaveSystem.start_over()
	_write_save(SaveSystem.QUICK, "m01", Simulation.SAVE_VERSION + 1)   # and no intents to replay
	assert_eq(SaveSystem.resume(), {"mission": "m01"})


func test_a_save_from_another_version_with_its_intents_is_resumed() -> void:
	SaveSystem.start_over()
	DirAccess.make_dir_recursive_absolute(SaveSystem.DIR)
	var f := FileAccess.open(SaveSystem.DIR + "quick.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": Simulation.SAVE_VERSION + 1, "sim": {"mission": "m01", "intent_log": []}}))
	f.close()
	assert_eq(SaveSystem.resume(), {"slot": SaveSystem.QUICK}, "it will be replayed (Sim.replay_state)")


func test_results_are_kept_beside_the_next_night() -> void:
	SaveSystem.start_over()
	SaveSystem.record_campaign("m01", {"trust": 55.0})
	SaveSystem.advance_after("m01")
	assert_eq(SaveSystem.campaign_results("m01"), {"trust": 55.0}, "the next chapter still carries them")
	assert_eq(SaveSystem.campaign_results(SaveSystem.NEXT_KEY), {}, "the pointer is not a chapter")


func test_a_campaign_from_before_the_pointer_continues_at_the_first_unfinished_night() -> void:
	var f := FileAccess.open(SaveSystem.CAMPAIGN, FileAccess.WRITE)
	f.store_string(JSON.stringify({"m01": {"outcome": "silencio"}, "m02": {"outcome": "x"}}))
	f.close()
	assert_eq(SaveSystem.next_chapter(), "m03")
	assert_eq(SaveSystem.resume(), {"mission": "m03"})


func test_a_damaged_campaign_falls_back_to_the_last_good_one() -> void:
	SaveSystem.start_over()
	SaveSystem.record_campaign("m01", {"outcome": "silencio"})
	SaveSystem.advance_after("m01")
	var f := FileAccess.open(SaveSystem.CAMPAIGN, FileAccess.WRITE)   # a crash halfway through a write
	f.store_string('{"m01": {"outcome": "sil')
	f.close()
	assert_eq(SaveSystem.campaign_results("m01"), {"outcome": "silencio"}, "night 1 survives in the backup")
	assert_false(FileAccess.file_exists(SaveSystem.CAMPAIGN + ".tmp"), "no scratch file left behind")


func test_writing_keeps_the_previous_campaign_as_backup() -> void:
	SaveSystem.start_over()
	SaveSystem.record_campaign("m01", {"outcome": "silencio"})
	SaveSystem.record_campaign("m02", {"outcome": "no_ar"})
	var backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.CAMPAIGN + ".bak"))
	assert_true((backup as Dictionary).has("m01"))
	assert_false((backup as Dictionary).has("m02"), "the backup is the save before the last write")


func test_a_new_shift_also_clears_the_saves_backups() -> void:
	_write_save(SaveSystem.QUICK, "m03")
	SaveSystem._write_safely(SaveSystem.DIR + "quick.json", JSON.stringify({"version": Simulation.SAVE_VERSION, "sim": {"mission": "m03"}}))
	assert_true(FileAccess.file_exists(SaveSystem.DIR + "quick.json.bak"))
	SaveSystem.start_over()
	assert_false(FileAccess.file_exists(SaveSystem.DIR + "quick.json.bak"), "an old night cannot come back from its backup")
