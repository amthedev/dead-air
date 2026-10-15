extends GutTest
## What was boring to read or to wait for (PLAYTEST_03, "Mais coisas chatas", audit 15/10): small
## print on the board, the timeline wall and the recorder (click to lean in), tapes and the chapter
## card that could not be skipped, long pages without a sign of more below, "On my way." from a
## Hellem already at the panel, and the menu's fade from black after closing the settings.

var station: Station


func after_each() -> void:
	get_tree().paused = false
	Sim.fast_forward = false


func _station(mission: String) -> void:
	Sim.new_game(mission)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


## How tall `font_px` of the surface stands on a 720-line frame, seen from `view`.
func _px(screen: ScreenSurface, view: Transform3D, font_px: float) -> float:
	var d := absf((view.affine_inverse() * screen.global_position).z)
	return Console.text_px_at(screen.size_m.x / float(screen.resolution.x), font_px, d, float(Settings.get_value("video/fov")))


## Where a pixel of the surface lands on a 1280×720 frame seen from `view`.
func _on_frame(screen: ScreenSurface, view: Transform3D, pixel: Vector2) -> Vector2:
	var local := view.affine_inverse() * screen.to_world_pos(pixel)
	var t := tan(deg_to_rad(float(Settings.get_value("video/fov"))) * 0.5)
	return Vector2((1.0 + local.x / (-local.z * t * 16.0 / 9.0)) * 640.0, (1.0 - local.y / (-local.z * t)) * 360.0)


## The subtitles' box stands this high over the frame's foot at 720p (Subtitles.SUB_BOTTOM + a line).
const SUBTITLE_BAND := 140.0


func _click(screen: ScreenSurface, pixel: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pixel
		ev.global_position = pixel
		screen.viewport.push_input(ev, true)
	await wait_frames(1)


func test_the_board_leans_in_on_a_click_and_its_smallest_print_reads() -> void:
	await _station("m01")
	var board := station.consoles["board"] as SignalBoard
	var fov := float(Settings.get_value("video/fov"))
	assert_lt(_px(board._board, board.focus.global_transform, SignalBoard.ZOOM_FONT), 12.0,
		"from the focus view the notes' print was too small (the audit's ~8.5 px)")
	station.player.enter_focus(board)
	await wait_frames(2)
	await _click(board._board, Vector2(1000, 600))   # bare cork in the middle of the board
	assert_true(board.is_zoomed(), "a click on the paper leans in")
	var view := Console.zoom_transform(board._board, board.zoom_pixel, SignalBoard.ZOOM_FONT, fov, Vector2(1280, 720))
	assert_gte(_px(board._board, view, SignalBoard.ZOOM_FONT), 16.0, "the smallest print reads ≥ 16 px at 720p")
	assert_true(station.player._leave_hint.text.contains(tr("ui.zoom_out").get_slice("{", 0)), "the footer says how to lean back")
	await _click(board._board, Vector2(1000, 600))   # the middle of the view
	assert_false(board.is_zoomed(), "a click in the middle leans back")
	await _click(board._board, Vector2(1000, 600))
	assert_true(board.back_out(), "Esc leans back first")
	assert_false(board.is_zoomed())
	assert_false(board.back_out(), "and then leaves the console")
	board.zoom_to(board._board, Vector2(1000, 600), SignalBoard.ZOOM_FONT)
	station.player.exit_focus()
	assert_false(board.is_zoomed(), "leaving the console forgets the zoom")


func test_a_card_pressed_on_the_board_is_leaned_in_on_and_the_view_stays_on_the_cork() -> void:
	await _station("m01")
	var board := station.consoles["board"] as SignalBoard
	Sim.sim.signals.discover("S07", Sim.sim.clock.time_s)
	board._refresh(0.1)
	station.player.enter_focus(board)
	await wait_frames(2)
	var card: Button = null
	for b in board._cards.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			card = b
	assert_not_null(card)
	card.pressed.emit()
	assert_true(board.is_zoomed(), "a card pressed in the focus view is leaned in on")
	assert_eq(board._selected, "S07", "and selected, as before")
	var fov := float(Settings.get_value("video/fov"))
	var view := Console.zoom_transform(board._board, board.zoom_pixel, SignalBoard.ZOOM_FONT, fov, Vector2(1280, 720))
	var cam := Camera3D.new()
	cam.fov = fov
	add_child_autofree(cam)
	cam.global_transform = view
	# The frame's corners land on the cork (no bare wall beside the board), at 16:9.
	var half_h := tan(deg_to_rad(fov) * 0.5)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var dir := view.basis * Vector3(corner.x * half_h * 16.0 / 9.0, corner.y * half_h, -1.0)
		var plane := Plane(board._board.global_transform.basis.z, board._board.global_position)
		var hit: Variant = plane.intersects_ray(view.origin, dir)
		assert_not_null(hit)
		var px := board._board.to_viewport_pos(hit)
		assert_between(px.x, -2.0, float(SignalBoard.BOARD_RES.x) + 2.0, "corner %s inside the board's width" % corner)
		assert_between(px.y, -2.0, float(SignalBoard.BOARD_RES.y) + 2.0, "corner %s inside the board's height" % corner)


func test_the_timeline_wall_leans_in_to_readable_print() -> void:
	await _station("m03")
	var wall := station.consoles["timeline"] as TimelineWall
	var fov := float(Settings.get_value("video/fov"))
	assert_lt(_px(wall._board, wall.focus.global_transform, TimelineWall.ZOOM_FONT), 16.0)
	station.player.enter_focus(wall)
	await wait_frames(2)
	await _click(wall._board, Vector2(1000, 600))
	assert_true(wall.is_zoomed())
	var view := Console.zoom_transform(wall._board, wall.zoom_pixel, TimelineWall.ZOOM_FONT, fov, Vector2(1280, 720))
	assert_gte(_px(wall._board, view, TimelineWall.ZOOM_FONT), 16.0)
	station.player.exit_focus()


func test_the_recorder_paper_leans_in_whole() -> void:
	await _station("m02")
	var recorder := station.consoles["recorder"] as RecorderConsole
	var screen := recorder.screens[0]
	var fov := float(Settings.get_value("video/fov"))
	assert_lt(_px(screen, recorder.focus.global_transform, RecorderConsole.ZOOM_FONT), 12.0, "the audit's ~9 px hour marks")
	station.player.enter_focus(recorder)
	await wait_frames(2)
	recorder.screen_pressed(screen, Vector2(320, 240))   # (the player's pointer path, after the viewport had it)
	assert_true(recorder.is_zoomed())
	var view := Console.zoom_transform(screen, recorder.zoom_pixel, RecorderConsole.ZOOM_FONT, fov, Vector2(1280, 720), true)
	assert_gte(_px(screen, view, RecorderConsole.ZOOM_FONT), 16.0)
	# The whole tube in the frame: its height fits the view's.
	var d := absf((view.affine_inverse() * screen.global_position).z)
	assert_gte(2.0 * d * tan(deg_to_rad(fov) * 0.5), screen.size_m.y, "the whole paper shows")
	assert_lte(_on_frame(screen, view, Vector2(320, 480)).y, 720.0 - SUBTITLE_BAND, "the hour marks over the subtitles' band")
	recorder.screen_pressed(screen, Vector2(100, 100))
	assert_false(recorder.is_zoomed(), "nothing on it is a button: any click leans back")
	station.player.exit_focus()


func test_a_transcript_shows_whole_on_a_click() -> void:
	await _station("m01")
	var tapes := station.consoles["tapes"] as TapeDeckConsole
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	tapes._tx_tape = "tx_d4"
	tapes._set_mode("tx")
	tapes._refresh(0.1)
	var full := StoryText.line("tapes.tx_transcript")
	assert_lt(tapes._transcript.text.length(), full.length())
	assert_true(tapes._skip_hint.visible, "it says a click skips")
	tapes.skip_to_end()
	tapes._refresh(0.05)
	assert_eq(tapes._transcript.text, full, "the whole text at once")
	assert_true(Sim.sim.world.is_flag("tape.tx_d4"), "and the tape counts as heard")
	tapes._refresh(0.05)
	assert_false(tapes._skip_hint.visible, "nothing left to skip")


func test_a_recording_skips_only_once_it_was_seen() -> void:
	await _station("m01")
	var tapes := station.consoles["tapes"] as TapeDeckConsole
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	tapes._show_set(tapes._yard_set)
	tapes._set_mode("yard")
	tapes._refresh(0.1)
	tapes.skip_to_end()
	assert_lt(tapes._play_t, 1.0, "the first viewing is the clue: no skipping it")
	Sim.sim.world.set_flag("tape.cam02_d3", true)
	tapes._set_mode("yard")
	tapes._refresh(0.1)
	tapes.skip_to_end()
	assert_eq(tapes._play_t, TapeDeckConsole.PLAYBACK_SECONDS, "seen before: straight to its end")


func test_the_chapter_card_lifts_on_a_key_after_a_second() -> void:
	await _station("m01")
	station._chapter_card()
	var layer: Node = station._card["layer"]
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	station._input(key)
	assert_false(station._card.is_empty(), "too early: it stays (a key already held at the start)")
	station._card["at"] = Time.get_ticks_msec() - int(Station.CARD_SKIP_AFTER * 1000.0) - 50   # (a second on: GUT's waits run short)
	station._input(key)
	assert_true(station._card.is_empty(), "lifted")
	await wait_seconds(0.4)
	assert_false(is_instance_valid(layer), "faded out in 0.3 s")


func test_a_long_page_says_there_is_more_below() -> void:
	await _station("m01")
	var body := ""
	for i in 60:
		body += "Linha %d do relatório de turno, com palavras bastantes para ocupar a largura.\n" % i
	var reader := DocumentProp.DocumentReader.new("TESTE", body)
	get_tree().root.add_child(reader)
	await wait_frames(4)
	var cues := reader.find_children("*", "ScrollCue", true, false)
	assert_eq(cues.size(), 1)
	var cue := cues[0] as ScrollCue
	await wait_frames(2)
	assert_eq(cue.modulate.a, 1.0, "more below: the cue shows")
	for i in 3:   # (each layout pass may still grow the page under the scroll)
		reader._scroll.scroll_vertical = 100000
		await wait_frames(2)
	assert_eq(cue.modulate.a, 0.0, "at the end: it goes")
	reader.queue_free()
	await wait_frames(1)
	get_tree().paused = false


func test_hellem_does_not_say_on_my_way_where_she_already_is() -> void:
	await _station("m02")
	var sim := Sim.sim
	assert_true(sim.mara_at_task_spot.is_valid(), "the station tells the Simulation where she stands")
	var mara := station._mara
	mara._at = "panel"
	mara._path = PackedVector3Array()
	assert_true(mara.at_task_spot("reset_breaker"), "at the panel for a panel task")
	assert_false(mara.at_task_spot("follow_cable"), "the cable is followed in the archive")
	assert_eq(sim.task_start_line("reset_breaker", {}), "m02.mara.on_it_here")
	assert_eq(sim.task_start_line("follow_cable", {}), "m02.mara.on_it")
	mara._at = "home"
	assert_eq(sim.task_start_line("reset_breaker", {}), "m02.mara.on_it", "from home she goes")
	mara._at = "k49"
	assert_eq(sim.task_start_line("lower_antenna", {"start_line": "m04.mara.antenna_go"}), "m04.mara.antenna_go",
		"a task's own words stay its own")
	assert_ne(tr("m02.mara.on_it_here"), "m02.mara.on_it_here")


func test_closing_the_settings_comes_back_without_the_fade() -> void:
	MainMenu._quiet_reload = tr("menu.settings").to_upper()
	var menu := load("res://scenes/main_menu.tscn").instantiate() as MainMenu
	add_child_autofree(menu)
	await wait_frames(2)
	assert_eq(menu._fade.color.a, 0.0, "no black to fade out of")
	assert_eq(MainMenu._quiet_reload, "", "only that once")
	var focused := menu.get_viewport().gui_get_focus_owner() as Button
	if focused:
		assert_eq(focused.text, tr("menu.settings").to_upper(), "back on the entry that was used")
	var fresh := load("res://scenes/main_menu.tscn").instantiate() as MainMenu
	add_child_autofree(fresh)
	await wait_frames(2)
	assert_gt(fresh._fade.color.a, 0.5, "a normal start still fades in from black")


## The other CRTs with small print (tapes, power, field, radio: 13–15 px from their focus views) lean
## in on a press that no button took; a press on a button only presses it.
func test_the_small_crts_lean_in_off_their_buttons() -> void:
	await _station("m02")
	var fov := float(Settings.get_value("video/fov"))
	for name in ["tapes", "power", "field", "radio"]:
		var console := station.consoles[name] as Console
		assert_false(console._reading_zoom.is_empty(), name + " reads by leaning in")
		var screen: ScreenSurface = console._reading_zoom.keys()[0]
		var font := float(console._reading_zoom[screen])
		station.player.enter_focus(console)
		await wait_frames(1)
		assert_lt(_px(screen, console.focus.global_transform, font), 16.0, name + ": small from the focus view")
		console.screen_pressed(screen, Vector2(screen.resolution) * 0.5)
		assert_true(console.is_zoomed(), name)
		var view := Console.zoom_transform(screen, console.zoom_pixel, font, fov, Vector2(1280, 720), true)
		assert_gte(_px(screen, view, font), 16.0, name + ": ≥ 16 px leaned in")
		var d := absf((view.affine_inverse() * screen.global_position).z)
		assert_gte(2.0 * d * tan(deg_to_rad(fov) * 0.5), screen.size_m.y, name + ": the whole tube in the frame")
		var top := _on_frame(screen, view, Vector2(screen.resolution.x * 0.5, 0))
		var foot := _on_frame(screen, view, Vector2(screen.resolution.x * 0.5, screen.resolution.y))
		assert_gte(top.y, 0.0, name + ": its top in the frame")
		assert_lte(foot.y, 720.0 - SUBTITLE_BAND, name + ": its foot over the subtitles' band")
		console.screen_pressed(screen, Vector2(screen.resolution) * 0.5)
		assert_false(console.is_zoomed(), name + ": and back")
		station.player.exit_focus()
	var button := Button.new()
	var inside := Label.new()
	button.add_child(inside)
	assert_true(Console.interactive(button))
	assert_true(Console.interactive(inside), "a label on a button is the button")
	var plain := Label.new()
	assert_false(Console.interactive(plain))
	assert_false(Console.interactive(null))
	button.free()
	plain.free()
