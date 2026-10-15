extends Node
## Dev: drives the robot from the station's console as a player would (keys held for so long, one
## after the other) and saves the whole window after each step: the route as the player sees it on
## the CRT, the tunnel plan drawing itself. The station reads its own arguments (--mission, --robot,
## --focus=robot ...). Opens a window: run it through tools/godot_slot.sh.
##   $GODOT --path . res://dev/robot_route.tscn -- --mission=m02 --robot=0,-1.5,0,1 --focus=robot \
##       --size=1280x720 --drive="w:4,a:0.5,w:2,l,look:-40" --shot=dev/out/kc/route
## Steps (comma separated, from 2 s in): w|a|s|d|wa|wd...:seconds (hold those keys), l (the lamp's
## next mode), look:degrees (turn the camera head with the mouse, + right), mid (head straight
## ahead), wait:seconds. Saves <shot>_<n>.png after each step (--feed: also the feed's own 640×480
## picture, <shot>_<n>_feed.png), then quits.

var _args := {}
const KEYS := {"w": "move_forward", "s": "move_back", "a": "move_left", "d": "move_right"}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var size := str(_args.get("size", "1280x720")).split("x")
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	get_window().always_on_top = true
	Engine.set_meta("human_play", true)   # (focus lost to another window does not pause the night)
	add_child((load("res://scenes/station/station.tscn") as PackedScene).instantiate())
	await get_tree().create_timer(2.0).timeout
	var steps := str(_args.get("drive", "")).split(",", false)
	var shot := str(_args.get("shot", "dev/out/route"))
	for i in steps.size():
		var step := steps[i].strip_edges().split(":")
		var what := step[0]
		var amount := float(step[1]) if step.size() > 1 else 0.0
		if what == "l":
			_tap("robot_light")
			await get_tree().create_timer(0.3).timeout
		elif what == "mid":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_MIDDLE
			e.pressed = true
			Input.parse_input_event(e)
			await get_tree().create_timer(0.3).timeout
		elif what == "look":
			for k in 20:   # a hand's turn
				var m := InputEventMouseMotion.new()
				var sens := float(Settings.get_value("controls/mouse_sensitivity"))
				m.relative = Vector2(deg_to_rad(amount) / 20.0 / maxf(sens, 0.0001), 0)
				Input.parse_input_event(m)
				await get_tree().process_frame
			await get_tree().create_timer(0.3).timeout
		elif what == "wait":
			await get_tree().create_timer(amount).timeout
		else:
			var actions: Array[String] = []
			for ch in what:
				actions.append(KEYS[ch])
			var t := 0.0
			while t < amount:   # re-pressed each frame (an unfocused window drops them)
				for a in actions:
					Input.action_press(a)
				await get_tree().process_frame
				t += get_process_delta_time()
			for a in actions:
				Input.action_release(a)
			await get_tree().create_timer(0.6).timeout   # (coasting to a stop)
		await _save("%s_%02d.png" % [shot, i])
		var st := get_child(0) as Station
		var rc := st.consoles["robot"] as RobotConsole
		var r := rc.tunnel.robot
		if _args.has("feed"):   # the feed's own picture (640×480, before the CRT and the room)
			rc._feed.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://%s_%02d_feed.png" % [shot, i]))
		print("route: step %d %s at %s yaw %.0f dirs %s cells %d duct %s light %s" % [i, steps[i], rc.tunnel.to_local(r.global_position).snapped(Vector3.ONE * 0.01), r.rotation_degrees.y, rc._plan_dirs(r), rc.plan.revealed.size(), rc.plan.revealed.has(Vector2i(-4, -12)), r.light_mode])
	get_tree().quit()


func _tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var abs_path := ProjectSettings.globalize_path("res://" + path) if not path.is_absolute_path() else path
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	image.save_png(abs_path)
	print("route: saved ", path)
