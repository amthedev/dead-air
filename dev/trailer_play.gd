extends "res://dev/human_play.gd"
## Dev: a gameplay take for the trailer. The player's own hands (dev/human_play.gd's actions: walk,
## turn, click, keys) follow a plan written in advance, then the take quits. Recorded with the
## Movie Maker, usually sped up and slowed back down afterwards (tools/trailer_speed.sh):
##   $GODOT --path . --write-movie dev/out/trailer3/<take>.avi --fixed-fps 30 --resolution 1920x1080 \
##       --script res://dev/trailer_play.gd -- --plan=dev/trailer_plans/<take>.txt --speed=2 [station args]
## --speed=S runs the game and its sound S times faster (Engine.time_scale and the audio's
## playback speed), so the take takes 1/S of the frames; --place=x,z,yaw puts the operator there;
## --scene= another scene (the main menu); --hud=0 hides the crosshair and prompts. The voices are
## off (the trailer has none) and so are the subtitles and the objective line. Any other argument
## goes to the station (--mission, --flag, --intents ...).

var _plan: Array[String] = []
var _speed: float = 1.0
var _place: PackedFloat64Array = []
var _hud: bool = true


func _initialize() -> void:
	Engine.set_meta("human_play", true)   # a covered window must not pause the night
	DirAccess.make_dir_recursive_absolute(DIR)
	var scene := "res://scenes/station/station.tscn"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene = arg.trim_prefix("--scene=")
		elif arg.begins_with("--plan="):
			var path := arg.trim_prefix("--plan=")
			for line in FileAccess.get_file_as_string(path if path.begins_with("res://") else "res://" + path).split("\n"):
				var l := line.strip_edges()
				if l != "" and not l.begins_with("#"):
					_plan.append(l)
		elif arg.begins_with("--speed="):
			_speed = float(arg.trim_prefix("--speed="))
		elif arg.begins_with("--place="):
			_place = arg.trim_prefix("--place=").split_floats(",")
		elif arg == "--hud=0":
			_hud = false
	Engine.time_scale = _speed
	AudioServer.playback_speed_scale = _speed
	change_scene_to_file(scene)


## The plan is the only batch; asked for a second one, the take is over.
func _wait_for_batch() -> void:
	_batch += 1
	if _batch > 1:
		quit()
		_queue.append("wait 10")
		return
	_prepare()
	_queue.append_array(_plan)
	if _queue.is_empty():
		_queue.append("wait 0")


## One more action besides human_play's: "do EXPR", a GDScript expression run at once with
## `station`, `Sim` and `AudioDirector` in reach (what the take needs set up off camera, e.g.
## do Sim.intent({"type": "power.switch", "load": "pump", "on": true})).
func _start(line: String) -> void:
	if not line.begins_with("do "):
		super(line)
		return
	var e := Expression.new()
	if e.parse(line.substr(3), ["station", "Sim", "AudioDirector"]) != OK:
		push_error("trailer_play: %s: %s" % [line, e.get_error_text()])
	else:
		e.execute([current_scene, root.get_node("Sim"), root.get_node("AudioDirector")], null, false)
		if e.has_execute_failed():
			push_error("trailer_play: %s failed" % line)
	_cur = {"verb": "wait", "args": ["0"], "t": 0.0, "line": line}


func _report() -> void:
	pass


func _prepare() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Voice"), true)
	_mouse = Vector2(960, 540)   # (the frame is 1920x1080 here)
	# (untyped: a --script loads before the autoloads the station's classes name)
	var station: Node = current_scene
	if station == null or station.get("player") == null:
		return
	var subtitles: CanvasLayer = station.get("_subtitles")
	subtitles.visible = false
	(subtitles.get("_panel") as CanvasItem).modulate.a = 0.0   # what is said stays unseen; the system notes stay
	(station.get("hint") as Object).set("visible", false)
	var started: Signal = subtitles.get("line_started")
	for c in started.get_connections():   # no recorded lines through the radio
		started.disconnect(c["callable"])
	var player: Node3D = station.get("player")
	if not _hud:
		for c in player.get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = false
	if _place.size() >= 2:
		player.global_position = Vector3(_place[0], player.global_position.y, _place[1])
		if _place.size() >= 3:
			player.rotation.y = deg_to_rad(_place[2])
