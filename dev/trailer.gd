extends Node
## Dev: scripted trailer shots, recorded offline with Godot's Movie Maker.
##   $GODOT --path . --write-movie dev/out/trailer/<shot>.avi --fixed-fps 30 --resolution 1920x1080 \
##       res://dev/trailer.tscn -- --shot=<name>
## Shots: corridor, radio, anomaly, board, tape, robot, eco. Each quits itself when done.
## A cinema camera moves between two framings; the game runs underneath with its real systems.

const SHOTS := {
	"corridor": {"seconds": 8.0, "from": [-11.2, 1.55, 0.2, -90, -2], "to": [-6.6, 1.55, 0.1, -90, -1]},
	"radio": {"seconds": 8.0, "from": [0.9, 1.5, -5.4, 20, -10], "to": [-0.15, 1.28, -7.05, 0, -24]},
	"anomaly": {"seconds": 8.0, "focus": "cameras", "zoom": 2, "advance_to": "03:23:57"},
	"board": {"seconds": 8.0, "focus": "board"},
	"tape": {"seconds": 9.0, "focus": "tapes"},
	"robot": {"seconds": 9.0, "focus": "robot"},
	"eco": {"seconds": 9.0, "from": [0.7, 1.5, -4.4, 0, -10], "to": [0.3, 1.42, -5.5, 0, -13], "advance_to": "04:11:58"},
}

var _station: Station
var _cam: Camera3D
var _shot: Dictionary
var _name: String = "corridor"
var _t: float = 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_name = arg.trim_prefix("--shot=")
	_shot = SHOTS[_name]
	Sim.new_game()
	_prepare_state()
	_station = load("res://scenes/station/station.tscn").instantiate()
	add_child(_station)
	await get_tree().process_frame
	for c in _station.player.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false   # no crosshair or prompts in the trailer
	_station._subtitles.visible = false       # nor system notes
	_station.hint.visible = false             # nor the optional objective line
	if _shot.has("focus"):
		_station.player.enter_focus(_station.consoles[_shot["focus"]])
		_after_focus.call_deferred()
	else:
		_cam = Camera3D.new()
		_cam.cull_mask = PlayerBody.others_mask()
		_cam.fov = 58.0
		add_child(_cam)
		_cam.make_current()
		_pose(_shot["from"])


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
			robot.headlight.visible = true
			rc.focused = true
			# Drive forward towards valve V-3 for the whole shot.
			var feed: ScreenSurface = rc.screens[0]
			_station.player.refocus(Transform3D(Basis(), feed.global_position + feed.global_transform.basis.z * 0.36).looking_at(feed.global_position, Vector3.UP))
			var drive := func() -> void: robot.command(1.0, 0.0, 0.2)
			for i in 40:
				get_tree().create_timer(i * 0.2).timeout.connect(drive)


func _process(delta: float) -> void:
	_t += delta
	if _cam and _shot.has("to"):
		var k := smoothstep(0.0, 1.0, clampf(_t / float(_shot["seconds"]), 0.0, 1.0))
		_pose_lerp(_shot["from"], _shot["to"], k)
	if _t >= float(_shot["seconds"]):
		get_tree().quit()


func _pose(p: Array) -> void:
	_pose_lerp(p, p, 0.0)


func _pose_lerp(a: Array, b: Array, k: float) -> void:
	_cam.position = Vector3(lerpf(a[0], b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k))
	_cam.rotation_degrees = Vector3(lerpf(a[4], b[4], k), lerpf(a[3], b[3], k), 0.0)
