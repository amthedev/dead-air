extends Node
## Dev: night 4's reveal (the lab video's last slide, the operator's name) as the player sees it at
## the robot console, in the real station: the robot in lab 49/K facing the screen, the chain of
## repeaters holding, the video two slides from the end. PNGs at the given real seconds after the
## name is received (L2), through Hellem's answer (PLAYTEST 03, night 4 #5).
##   tools/godot_slot.sh $GODOT --path . --resolution 1280x720 res://dev/reveal_shot.tscn -- \
##       --out=dev/out/reveal/720 --at=-6,0.5,4,8.5,11.5,14 [--trust=65] [--side=0.8] [--back=3.2]
## Negative times are before L2 (the slides before the name).

var args := {"out": "dev/out/reveal/shot", "at": "-6,0.5,4,8.5,11.5,14", "trust": "65", "side": "0.8", "back": "3.2"}
var station: Station
var _t: float = -INF
var _shots: Array[float] = []
var _frames: int = 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			args[p[0]] = p[1]
	for s in str(args["at"]).split_floats(","):
		_shots.append(s)
	_shots.sort()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + str(args["out"]).get_base_dir()))


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 2:
		Sim.new_game("m04")
		station = (load("res://scenes/station/station.tscn") as PackedScene).instantiate()
		add_child(station)
	elif _frames == 6:
		_stage(Sim.sim)
	elif _frames > 6:
		var sim: Simulation = Sim.sim
		if _t == -INF and sim.signals.is_discovered("L2"):
			_t = 0.0
		elif _t != -INF:
			_t += delta
		# Before L2: the time left to it from the received seconds (2 game s per real s).
		var now := _t if _t != -INF else -(90.0 - float(sim.world.flag("lab.received") if sim.world.flag("lab.received") != null else 0.0)) / 2.0
		if not _shots.is_empty() and now >= _shots[0]:
			var at: float = _shots.pop_front()
			var img := get_viewport().get_texture().get_image()
			var path := "res://%s_%s.png" % [args["out"], ("%.1f" % at).replace("-", "m")]
			img.save_png(ProjectSettings.globalize_path(path))
			print("shot %s  t=%.2f  note='%s'  line=%s" % [path, now, station._subtitles._note.text if station._subtitles._note.visible else "",
				station._subtitles._label.text.substr(0, 90) if station._subtitles._panel.visible else ""])
			if _shots.is_empty():
				get_tree().quit()


## The robot in the lab facing the screen, the chain holding, the video 40 s from its end.
func _stage(sim: Simulation) -> void:
	sim.advance(sim.time_until("03:10"))   # the night's opening lines said (and cleared below)
	sim.world.trust = int(args["trust"])
	sim.world.set_flag("k.antenna", true)
	for id in ["N3", "N6", "N7"]:   # the repeaters where the gallery turns (as the round-trip test)
		var n: Vector2 = sim.knet.nodes[id]
		sim.apply({"type": "robot.at", "x": n.x, "z": n.y})
		sim.apply({"type": "robot.drop_repeater"})
	var tunnel: TunnelSet = station.tunnel
	var lk: Node3D = tunnel.line_k
	var screen: Node3D = lk.get("_screen")
	var s := tunnel.to_local(screen.global_position)
	var spot := Vector3(s.x + float(args["side"]), -3.0 + 0.02, s.z + float(args["back"]))
	var rc: RobotConsole = station.consoles["robot"]
	rc.lift_state = "down"
	station.lift.position.y = -Station.TUNNEL_DEPTH
	var robot: RobotBody = station.robot
	robot.global_position = tunnel.to_global(spot)
	var look := tunnel.to_global(Vector3(s.x, -3.0, s.z))
	robot.look_at(Vector3(look.x, robot.global_position.y, look.z), Vector3.UP)
	sim.apply({"type": "robot.at", "x": spot.x, "z": spot.z})
	sim.world.set_flag("lab.reached", true)
	sim.signals.discover("L1", sim.clock.time_s)
	sim.world.set_flag("lab.playing", true)
	sim.world.set_flag("lab.play_left", 45.0)
	sim.world.set_flag("lab.received", 75.0)
	sim.advance(0.5)   # what the staging set off (the gallery's signals, Hellem's lines) ...
	var subs := station._subtitles   # ... is cleared: only the reveal and what follows it
	subs._queue.clear()
	subs._notes.clear()
	subs._note_left = 0.0
	subs._time_left = 0.0
	station.player.enter_focus(rc)
	print("robot at %s  signal %.2f" % [spot, sim.k_signal()])
