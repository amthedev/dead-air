extends GutTest
## Tests and dev runs never touch the player's profile (14/10/2026: a test run deleted Allan's saves
## and rewrote his campaign): they write under a folder of their own, gone at exit.


func test_a_test_run_writes_under_its_own_folder() -> void:
	assert_true(UserDir.is_dev_run(), "headless")
	var own := UserDir.DEV + "%d/" % OS.get_process_id()
	assert_eq(UserDir.root(), own)
	assert_true(SaveSystem.DIR.begins_with(own), "saves")
	assert_true(SaveSystem.CAMPAIGN.begins_with(own), "the campaign")
	assert_true(Settings.PATH.begins_with(own), "settings")
	assert_true(DirAccess.dir_exists_absolute(own))


func test_a_dead_runs_folder_is_cleared() -> void:
	var stale := UserDir.DEV + "999999/"
	DirAccess.make_dir_recursive_absolute(stale + "saves")
	FileAccess.open(stale + "saves/quick.json", FileAccess.WRITE).store_string("{}")
	UserDir._prune()
	assert_false(DirAccess.dir_exists_absolute(stale))
	assert_true(DirAccess.dir_exists_absolute(UserDir.root()), "a live run's folder stays")
