extends Node
## Dev: frames of the reading aids (PLAYTEST_03 audit 15/10) in the real station, for a look:
## leaning in on the board / timeline wall / recorder, the tape skip, the chapter card's skip line,
## a long page's "more below", the ending card's "Repeat from the decision".
##
##   tools/godot_slot.sh $GODOT --path . --resolution 1280x720 res://dev/reading_shots.tscn -- \
##       --shot=board|timeline|recorder|screen|tapes|chapter|doc|ending [--console=radio --index=0] --out=dev/out/reading/x [--step=0.1]
## Each shot writes <out>_<n>.png frames (the glide in steps of --step seconds) and prints the paths.

var _args := {}
var _n := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	_run.call_deferred()


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://") + "%s_%02d.png" % [str(_args.get("out", "dev/out/reading/x")), _n]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("shot: ", path)
	_n += 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## Frames every `step` s for `seconds` (a glide, a fade), then one more.
func _frames(seconds: float) -> void:
	var step := float(_args.get("step", "0.15"))
	var t := 0.0
	while t < seconds:
		await _shot()
		await _wait(step)
		t += step
	await _shot()


func _run() -> void:
	var size := str(_args.get("size", "")).split("x")
	if size.size() == 2:
		get_window().size = Vector2i(int(size[0]), int(size[1]))
	get_window().always_on_top = true
	var shot := str(_args.get("shot", "board"))
	var mission: String = {"board": "m01", "timeline": "m03", "recorder": "m02", "tapes": "m01", "chapter": "m01",
		"doc": "m01", "ending": "m01"}.get(shot, "m01") as String
	Sim.new_game(str(_args.get("mission", mission)))
	var station := (load("res://scenes/station/station.tscn") as PackedScene).instantiate() as Station
	get_tree().root.add_child.call_deferred(station)
	await _wait(1.5)
	var sim := Sim.sim
	match shot:
		"board":
			sim.advance(sim.time_until("03:06"))
			Sim.intent({"type": "radio.answer"})
			for id in ["S01", "S02", "S03", "S04", "S05", "S07", "S11"]:
				if sim.signals.is_defined(id):
					sim.signals.discover(id, sim.clock.time_s)
			await _focus_and_zoom(station, "board", station.consoles["board"].get("_board"), Vector2(str(_args.get("at", "560,900")).split_floats(",")[0], str(_args.get("at", "560,900")).split_floats(",")[1]), SignalBoard.ZOOM_FONT)
		"timeline":
			sim.world.set_flag("teo.located", true)
			for id in ["R1", "R2", "R3", "R4", "R5"]:
				if sim.signals.is_defined(id):
					Sim.intent({"type": "signal.observe", "id": id})
			await _wait(1.0)
			await _focus_and_zoom(station, "timeline", station.consoles["timeline"].get("_board"), Vector2(600, 500), TimelineWall.ZOOM_FONT)
		"recorder", "screen":
			if shot == "recorder":
				sim.advance(sim.time_until("01:31"))
			var name := "recorder" if shot == "recorder" else str(_args.get("console", "radio"))
			var c := station.consoles[name] as Console
			var screen: ScreenSurface = c._reading_zoom.keys()[int(_args.get("index", "0"))]
			station.player.enter_focus(c)
			await _wait(4.0)
			await _shot()
			c.screen_pressed(screen, Vector2(screen.resolution) * 0.5)
			await _frames(0.6)
			await _wait(0.5)
			await _shot()
			c.screen_pressed(screen, Vector2(screen.resolution) * 0.5)
			await _frames(0.6)
		"tapes":
			Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
			var tapes := station.consoles["tapes"] as TapeDeckConsole
			station.player.enter_focus(tapes)
			await _wait(0.8)
			tapes._tx_tape = "tx_d4"
			tapes._set_mode("tx")
			await _wait(2.0)
			await _shot()
			tapes.skip_to_end()
			await _frames(0.3)
		"chapter":
			station._chapter_card()
			await _wait(0.5)
			await _shot()
			await _wait(0.8)
			await _shot()
			var key := InputEventKey.new()
			key.keycode = KEY_SPACE
			key.pressed = true
			station._input(key)
			await _frames(0.45)
		"doc":
			var reader := DocumentProp.DocumentReader.new(tr("doc.shift_notes.title"), StoryText.line(str(sim.mission_data().get("shift_notes_key", "doc.shift_notes.body"))))
			get_tree().root.add_child(reader)
			await _wait(0.6)
			await _shot()
			reader._scroll.scroll_vertical = 100000
			await _wait(0.4)
			await _shot()
		"ending":
			sim.advance(sim.time_until("03:02:30"))
			Sim.intent({"type": "radio.answer"})
			SaveSystem.save_decision("route")
			sim.advance(sim.time_until("04:13"))
			await _wait(4.0)
			await _shot()
	get_tree().quit()


func _focus_and_zoom(station: Station, name: String, screen: ScreenSurface, pixel: Vector2, font: float) -> void:
	var console := station.consoles[name] as Console
	station.player.enter_focus(console)
	await _wait(4.0)
	await _shot()   # the focus view
	console.paper_click(screen, pixel, font)
	await _frames(0.6)   # the glide in, frame by frame
	await _wait(0.5)
	await _shot()
	console.back_out()
	await _frames(0.6)   # and back out
