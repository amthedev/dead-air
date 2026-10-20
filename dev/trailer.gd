extends Node
## Dev: scripted trailer shots, recorded offline with Godot's Movie Maker.
##   $GODOT --path . --write-movie dev/out/trailer/<shot>.avi --fixed-fps 30 --resolution 1920x1080 \
##       res://dev/trailer.tscn -- --shot=<name>
## Shots: corridor, radio, anomaly, board, tape, robot, eco, hellem, grid, cut, gallery, street.
## Each quits itself when done. A cinema camera moves between two framings (yaw/pitch, or a point
## it keeps looking at); the game runs underneath with its real systems. The station's own dev
## arguments set the rest (--mission, --flag, --hellem, --robot ...), passed after --shot.
## With a fixed --cam: --dolly=dx,dy,dz moves it that far over the shot, --fill=x,y,z,energy lights
## the subject (the robot in the dark gallery). --speed=S runs the shot (and its sound) S times
## faster, slowed back down after recording (tools/trailer_speed.sh); --mute-voices keeps every voice
## and recorded line off.

const SHOTS := {
	"corridor": {"seconds": 8.0, "from": [-11.2, 1.55, 0.2, -90, -2], "to": [-6.6, 1.55, 0.1, -90, -1]},
	"radio": {"seconds": 8.0, "from": [0.9, 1.5, -5.4, 20, -10], "to": [-0.15, 1.28, -7.05, 0, -24]},
	"anomaly": {"seconds": 8.0, "focus": "cameras", "zoom": 2, "advance_to": "03:23:57"},
	"board": {"seconds": 8.0, "focus": "board"},
	"tape": {"seconds": 9.0, "focus": "tapes"},
	"robot": {"seconds": 9.0, "focus": "robot"},
	"eco": {"seconds": 9.0, "from": [0.7, 1.5, -4.4, 0, -10], "to": [0.3, 1.42, -5.5, 0, -13], "advance_to": "04:11:58"},
	# Hellem in her chair drinks (--mission=m02 --hellem=sit:y/Sit_and_Drink): the sip is 3–8 s in.
	"hellem": {"seconds": 10.0, "chapter": true, "from_pos": [0.75, 1.36, -2.75], "to_pos": [1.15, 1.28, -3.15], "at": [2.15, 1.0, -3.95], "fov": 44.0},
	# Framed by the station's own arguments (--cam, --focus ...): the trailer only hides the HUD.
	"street": {"seconds": 9.0, "station": true},    # chapter 3: CAM-04, the tram burning
	"timeline": {"seconds": 7.0, "station": true},  # chapter 3: the timeline wall
	"cut": {"seconds": 22.0, "station": true},      # chapter 4: Hellem cuts door K-49 (from ~13 s)
	"scar": {"seconds": 7.0, "station": true},      # chapter 4: the cut on her cheek
	"lab": {"seconds": 10.0, "station": true},      # chapter 4: the robot in lab 49/K, the projector
	"eye": {"seconds": 8.0, "station": true},       # chapter 5: CAM-03 in the radio room
	"breaker": {"seconds": 8.0, "station": true},   # chapter 5: the lab breaker pulled, dark
	"noar": {"seconds": 9.0, "station": true},      # chapter 5: on air on every frequency
	"amp": {"seconds": 7.0, "station": true},       # chapter 5: amplifier AP-49 on air, the room dark
	"riser": {"seconds": 7.0, "station": true},     # chapter 5: cable K cut in the K-49 shaft
	"valve": {"seconds": 13.0, "station": true},    # chapter 1: the robot drives up and its jaws turn valve V-3's wheel
	"port": {"seconds": 9.0, "station": true},      # chapter 1: the jaws lift the shutter on pier P2's crack
	"junction": {"seconds": 9.0, "station": true},  # chapter 1: the jaws swing VS-N1's cover open
	"place": {"seconds": 6.0, "station": true},     # chapter 4: the arm sets a repeater down
	"cam01": {"seconds": 6.0, "station": true},     # chapter 1: CAM-01, the frozen bridge
	"cam02": {"seconds": 6.0, "station": true},     # chapter 1: CAM-02, rain on the yard
	# The city grid board in the energy room: its lamp test at 3 s.
	"grid": {"seconds": 8.0, "from_pos": [-5.25, 1.6, 5.75], "to_pos": [-5.7, 1.55, 6.45], "at": [-5.9, 1.52, 7.36], "fov": 50.0},
}

var _station: Station
var _cam: Camera3D
var _shot: Dictionary
var _name: String = "corridor"
var _t: float = 0.0
var _dolly := Vector3.ZERO
var _dolly_cam: Camera3D
var _dolly_from: Vector3


func _ready() -> void:
	var mute_voices := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_name = arg.trim_prefix("--shot=")
		elif arg.begins_with("--speed="):
			Engine.time_scale = float(arg.trim_prefix("--speed="))
			AudioServer.playback_speed_scale = Engine.time_scale
		elif arg == "--mute-voices":
			mute_voices = true
	_shot = SHOTS[_name]
	Sim.new_game()
	if not _shot.get("chapter", false) and not _shot.get("station", false):
		_prepare_state()
	_station = load("res://scenes/station/station.tscn").instantiate()
	add_child(_station)
	await get_tree().process_frame
	for c in _station.player.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false   # no crosshair or prompts in the trailer
	# Nor subtitles and notes: the layer shows itself again every frame (it follows the pause), so
	# it stops for good here.
	var subs := _station._subtitles
	subs.process_mode = Node.PROCESS_MODE_DISABLED
	if RenderingServer.frame_pre_draw.is_connected(subs._follow_pause):
		RenderingServer.frame_pre_draw.disconnect(subs._follow_pause)
	subs.visible = false
	_station.hint.visible = false             # nor the optional objective line
	if mute_voices:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Voice"), true)
		for c in _station._subtitles.line_started.get_connections():   # (the radio plays the recorded lines)
			_station._subtitles.line_started.disconnect(c["callable"])
	if _shot.get("station", false):
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--dolly="):
				var d := arg.trim_prefix("--dolly=").split_floats(",")
				_dolly = Vector3(d[0], d[1], d[2])
			elif arg.begins_with("--lean="):   # lean in on that console's first screen (the robot's feed)
				var console_id := arg.trim_prefix("--lean=")
				get_tree().create_timer(0.7).timeout.connect(func() -> void:
					var screen: ScreenSurface = (_station.consoles[console_id] as Console).screens[0]
					_station.player.refocus(Transform3D(Basis(), screen.global_position + screen.global_transform.basis.z * 0.36).looking_at(screen.global_position, Vector3.UP)))
			elif arg.begins_with("--fill="):
				var f := arg.trim_prefix("--fill=").split_floats(",")
				var fill := OmniLight3D.new()
				fill.light_color = Color(0.85, 0.9, 1.0)
				fill.light_energy = f[3]
				fill.omni_range = 4.0
				_station.add_child(fill)
				fill.global_position = Vector3(f[0], f[1], f[2])
	elif _shot.has("focus"):
		_station.player.enter_focus(_station.consoles[_shot["focus"]])
		_after_focus.call_deferred()
	else:
		_station.player.body.show_body(false)   # the operator is not in these framings
		_cam = Camera3D.new()
		_cam.cull_mask = PlayerBody.others_mask()
		_cam.fov = float(_shot.get("fov", 58.0))
		add_child(_cam)
		_cam.make_current()
		_frame(0.0)
		_after_start.call_deferred()


func _prepare_state() -> void:
	var sim := Sim.sim
	sim.advance(sim.time_until("03:02:20"))
	sim.apply({"type": "radio.answer"})
	for id in ["S02", "S03", "S01", "S07", "S14", "S05"]:
		sim.apply({"type": "signal.observe", "id": id})
	sim.apply({"type": "signal.inspect", "id": "S01"})
	if _shot.has("advance_to"):
		sim.advance(maxf(0.0, sim.time_until(_shot["advance_to"])))
	match _name:
		"tape":
			sim.apply({"type": "power.switch", "load": "tape_deck", "on": true})
		"robot":
			sim.apply({"type": "power.switch", "load": "robot_charger", "on": false})


## Shots with a cinema camera: what happens in front of it.
func _after_start() -> void:
	match _name:
		"grid":
			await get_tree().create_timer(3.0).timeout
			for node in _station.get_children():
				if node is SectorMap:
					(node as SectorMap)._lamp_test()


func _after_focus() -> void:
	await get_tree().create_timer(0.6).timeout
	match _name:
		"anomaly":
			(_station.consoles["cameras"] as CameraBank)._toggle_zoom(int(_shot["zoom"]))
		"board":
			var board := _station.consoles["board"] as SignalBoard
			await get_tree().create_timer(2.5).timeout
			board._analyze("ponte.postes")
		"tape":
			var deck := _station.consoles["tapes"] as TapeDeckConsole
			deck._show_set(deck._rec_set)
			deck._set_mode("playing")
			deck._play_t = 5.0
			# Lean in on the playback monitor so the collapse fills the frame.
			var screen: ScreenSurface = deck.screens[0]
			var target := Transform3D(Basis(), screen.global_position + screen.global_transform.basis.z * 0.42).looking_at(screen.global_position, Vector3.UP)
			_station.player.refocus(target)
		"robot":
			var rc := _station.consoles["robot"] as RobotConsole
			var robot := rc.tunnel.robot
			rc.lift_state = "down"   # already down in the tunnel (which lies under the station)
			_station.lift.position.y = -Station.TUNNEL_DEPTH
			robot.global_position = rc.tunnel.to_global(Vector3(0, 0, -26.0))
			robot.set_light("lamp")
			# Halfway, the lamp beside the lens goes over to infrared: the feed turns to night vision.
			get_tree().create_timer(4.6).timeout.connect(func() -> void:
				robot.set_light("ir")
				AudioDirector.play_sfx("click", -10.0))
			rc.focused = true
			# Drive forward towards valve V-3 for the whole shot.
			var feed: ScreenSurface = rc.screens[0]
			_station.player.refocus(Transform3D(Basis(), feed.global_position + feed.global_transform.basis.z * 0.36).looking_at(feed.global_position, Vector3.UP))
			var drive := func() -> void: robot.command(1.0, 0.0, 0.2)
			for i in 40:
				get_tree().create_timer(i * 0.2).timeout.connect(drive)


func _process(delta: float) -> void:
	_t += delta
	if _dolly != Vector3.ZERO:
		if _dolly_cam == null:
			_dolly_cam = get_viewport().get_camera_3d()
			_dolly_from = _dolly_cam.global_position if _dolly_cam else Vector3.ZERO
		if _dolly_cam:
			_dolly_cam.global_position = _dolly_from + _dolly * smoothstep(0.0, 1.0, clampf(_t / float(_shot["seconds"]), 0.0, 1.0))
	if _cam:
		_frame(smoothstep(0.0, 1.0, clampf(_t / float(_shot["seconds"]), 0.0, 1.0)))
	if _t >= float(_shot["seconds"]):
		get_tree().quit()


## The cinema camera at `k` (0..1) of its move.
func _frame(k: float) -> void:
	if _shot.has("at"):
		var a: Array = _shot["from_pos"]
		var b: Array = _shot["to_pos"]
		var at: Array = _shot["at"]
		_cam.position = Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), k)
		_cam.look_at(Vector3(at[0], at[1], at[2]), Vector3.UP)
	else:
		_pose_lerp(_shot["from"], _shot.get("to", _shot["from"]), k)


func _pose_lerp(a: Array, b: Array, k: float) -> void:
	_cam.position = Vector3(lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	_cam.rotation_degrees = Vector3(lerpf(a[4], b[4], k), lerpf(a[3], b[3], k), 0.0)
