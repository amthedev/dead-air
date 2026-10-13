extends GutTest
## Leaving the game pauses the night (PauseMenu.auto_pause): the window losing focus (Alt+Tab,
## minimising) or the Steam overlay opening. The night runs in real time, so the clock must stop.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	get_tree().paused = false


func _clock_stops() -> void:
	# (no waiting here: GUT itself stands still in a paused tree)
	assert_false(Sim.can_process(), "the mission clock (Sim steps it every frame) stands still")


func test_losing_the_window_pauses_the_night() -> void:
	assert_false(PauseMenu.dev_run(), "a plain test run counts as the player's game")
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(get_tree().paused)
	assert_true(station._pause._root.visible, "the pause menu is up when the player comes back")
	_clock_stops()


func test_the_steam_overlay_pauses_the_night() -> void:
	SteamService.overlay_opened.emit()
	assert_true(get_tree().paused)
	assert_true(station._pause._root.visible)
	_clock_stops()


func test_an_ending_card_or_a_document_is_not_covered() -> void:
	get_tree().paused = true   # what the ending card and the document reader do
	station._pause.auto_pause()
	assert_false(station._pause._root.visible, "the night was already paused: nothing opens over it")


func test_a_game_left_behind_draws_slowly() -> void:
	Settings._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(Engine.max_fps, Settings.FPS_BEHIND, "nobody is watching: a few frames a second")
	Settings._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(Engine.max_fps, Settings._fps_cap(), "back: the player's own rate")
	var own := int(Settings.get_value("video/max_fps"))   # the player's own cap wins (this machine's settings)
	assert_eq(Settings._fps_cap(), own if own > 0 else (0 if Settings.get_value("video/vsync") else Settings.FPS_CAP_NO_VSYNC))
