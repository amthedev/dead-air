extends Node
## Dev: sound against its cause, frame by frame. Runs one scripted action in the real station and
## writes a CSV: every frame the moving parts that should make a sound (feet, toggles, the breaker
## handle, the lift, the blast door, the tape reels...) and every one-shot AudioDirector started
## on that frame, plus how many players of each looping sound exist (nothing may pile up).
##   $GODOT --headless --path . --fixed-fps 60 res://dev/audio_sync.tscn -- --case=walk --out=dev/out/audio_sync
## Cases: walk, power, lift, door, k49, mara, tape. tools/audio_sync_report.py reads the CSVs.
## --nofocus: the power case watches the panel from the room (--view=...) instead of from the screen.
## Recorded with sound: tools/godot_slot.sh $GODOT --path . --write-movie dev/out/x.avi --fixed-fps 30
##   --resolution 960x540 res://dev/audio_sync.tscn -- --case=door

var _case := "walk"
var _out := "dev/out/audio_sync"
var _station: Station
var _frame: int = 0
var _t: float = 0.0
var _events: Array[String] = []
var _rows: PackedStringArray = []
var _cols: PackedStringArray = []
var _steps: Array = []   # [time, Callable]
var _length: float = 8.0
var _skel: Skeleton3D
var _focus := true


func _ready() -> void:
	var mission := "m01"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--case="):
			_case = arg.trim_prefix("--case=")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--mission="):
			mission = arg.trim_prefix("--mission=")
		elif arg == "--nofocus":
			_focus = false
	if _case in ["mara", "k49"]:
		mission = "m04"
	Sim.new_game(mission)
	_station = load("res://scenes/station/station.tscn").instantiate()
	add_child(_station)
	AudioDirector.played.connect(func(name: String, at: Variant) -> void:
		_events.append(name if at == null else "%s@%.2f,%.2f,%.2f" % [name, (at as Vector3).x, (at as Vector3).y, (at as Vector3).z]))
	await get_tree().process_frame
	await get_tree().process_frame
	_setup()


func _at(t: float, f: Callable) -> void:
	_steps.append([t, f])


func _setup() -> void:
	var player := _station.player
	match _case:
		"walk":
			_length = 7.0
			_skel = player.body.find_children("*", "Skeleton3D", true, false)[0]
			_cols = ["lfoot", "rfoot", "speed"]
			player.global_position = Vector3(-11.0, 0.05, 0.2)   # the corridor, facing down it (+x)
			player.rotation.y = -PI / 2.0
			_at(1.0, func() -> void: Input.action_press("move_forward"))
			_at(4.0, func() -> void: Input.action_release("move_forward"))
			_at(4.6, func() -> void: Input.action_press("sprint"); Input.action_press("move_forward"))
			_at(6.0, func() -> void: Input.action_release("move_forward"); Input.action_release("sprint"))
		"power":
			_length = 9.0
			var pc := _station.consoles["power"] as PowerConsole
			_cols = ["sw0", "sw1", "sw2", "sw3", "lever", "breaker_ok", "shown_ok", "lights"]
			if _focus:
				_at(0.5, func() -> void: player.enter_focus(pc))
			_at(2.0, func() -> void: _press_row(pc, 0))
			_at(3.0, func() -> void: _press_row(pc, 0))
			# overload: everything on at once trips it
			_at(4.0, func() -> void:
				for id in Sim.sim.power.ids():
					if not Sim.sim.power.is_switched(id):
						Sim.intent({"type": "power.switch", "load": id, "on": true}))
			_at(6.0, func() -> void:
				for id in Sim.sim.power.ids():
					if id != "lights":
						Sim.intent({"type": "power.switch", "load": id, "on": false})
				Sim.sim.power.lockout_left = 0.0)
			_at(6.5, func() -> void: pc._reset_breaker())
		"lift":
			_length = 16.0
			var rc := _station.consoles["robot"] as RobotConsole
			_cols = ["lift_y", "motor_db", "players3d"]
			_at(0.5, func() -> void: player.enter_focus(rc))
			_at(8.5, func() -> void: player.exit_focus())
		"door":
			_length = 13.0   # (the wheel throws the bolts home 2.2 s after the leaf lands)
			_cols = ["wheel", "door", "creak_speed"]
			player.global_position = Vector3(9.6, 0.05, 0.3)   # in the corridor, a couple of metres from it
			player.rotation.y = -PI / 2.0
			_at(0.5, func() -> void: _station.open_blast_door())
			_at(7.5, func() -> void: _station.close_blast_door())
		"k49":
			_length = 5.0
			_cols = ["leaf", "creak_speed", "open"]
			player.global_position = Vector3(-8.0, 0.05, -3.6)   # in the archive, facing the door (-x)
			player.rotation.y = PI / 2.0
			_at(0.5, func() -> void: Sim.sim.world.set_flag("k49.open", true))
		"tape":
			_length = 6.0
			var tc := _station.consoles.get("tapes") as Console
			_cols = ["reel", "tape_db"]
			_at(0.5, func() -> void:
				Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
				tc.set("_mode", "playing"))
			_at(3.0, func() -> void: tc.set("_mode", "list"))
		"mara":
			_length = 40.0
			_cols = ["lfoot", "rfoot", "walking", "torch"]
			_at(0.5, func() -> void: Sim.intent({"type": "mara.task", "task": "cut_k49"}))


func _press_row(pc: PowerConsole, i: int) -> void:
	var rows: LoadRows = pc.get("_load_rows")
	var b := rows.button(Sim.sim.power.ids()[i])
	b.button_pressed = not b.button_pressed


func _foot(skel: Skeleton3D, bone: String, origin: Node3D) -> float:
	var at := skel.global_transform * skel.get_bone_global_pose(skel.find_bone(bone)).origin
	return at.y - origin.global_position.y


func _process(delta: float) -> void:
	if _cols.is_empty():
		return
	_t += delta
	_frame += 1
	while not _steps.is_empty() and _t >= float(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	var vals: Array = []
	match _case:
		"walk":
			var v := _station.player.velocity
			vals = [_foot(_skel, "LeftFoot", _station.player), _foot(_skel, "RightFoot", _station.player), Vector2(v.x, v.z).length()]
		"power":
			var pc := _station.consoles["power"] as PowerConsole
			var sw: Array = pc.get("_switches")
			for i in 4:
				vals.append(float((sw[i] as Node3D).get_meta("angle", 0.0)) if sw[i] else 0.0)
			var lever: Node3D = pc.get("_main_lever")
			vals.append(float(lever.get_meta("angle", 0.0)) if lever else 0.0)
			vals.append(1 if Sim.sim.power.breaker_ok else 0)
			vals.append(1 if PowerConsole.breaker_shown() else 0)
			vals.append(1 if _station.get("_lights_on") else 0)
		"lift":
			var rc := _station.consoles["robot"] as RobotConsole
			var motor: AudioStreamPlayer3D = rc.get("_lift_motor")
			vals = [rc.lift.position.y, motor.volume_db if motor and motor.playing else -99.0,
				rc.find_children("*", "AudioStreamPlayer3D", true, false).size()]
		"door":
			var arrival: MaraArrival = _station.get("_arrival")
			var wheel := Console.joint(arrival.door_pivot.get_child(0) as Node3D, "wheel")
			var rest: Basis = wheel.get_meta("rest_basis", wheel.basis) if wheel else Basis()
			if wheel and not wheel.has_meta("rest_basis"):
				wheel.set_meta("rest_basis", wheel.basis)
			var hinge := arrival.door_pivot.get_node_or_null("HingeCreak") as HingeCreak
			vals = [rad_to_deg((rest.inverse() * wheel.basis).get_rotation_quaternion().get_angle()) if wheel else 0.0,
				arrival.door_pivot.rotation_degrees.y, hinge.speed if hinge else 0.0]
		"k49":
			var kdoor := _station.get_node_or_null("KDoor") as Node3D
			var leaf := kdoor.get_node("Leaf") as Node3D if kdoor else null
			var kh := kdoor.get_node_or_null("HingeCreak") as HingeCreak if kdoor else null
			vals = [leaf.rotation_degrees.y if leaf else 0.0, kh.speed if kh else 0.0, 1 if _station.get("_k49_open") else 0]
		"tape":
			var tc := _station.consoles.get("tapes") as Console
			var audio: AudioStreamPlayer3D = tc.get("_tape_audio")
			vals = [tc.get("_reel_speed"), audio.volume_db]
		"mara":
			var mara: MaraActor = _station.get("_mara")
			var sk: Skeleton3D = mara.get("_skel") if mara else null
			vals = [_foot(sk, "LeftFoot", mara) if sk else 0.0, _foot(sk, "RightFoot", mara) if sk else 0.0,
				0 if (mara.get("_path") as PackedVector3Array).is_empty() else 1, 1 if mara.torch_lit() else 0]
	var line := "%d,%.4f" % [_frame, _t]
	for v in vals:
		line += "," + (("%.4f" % v) if v is float else str(v))
	line += "," + "|".join(_events)
	_rows.append(line)
	_events.clear()
	if _t >= _length:
		DirAccess.make_dir_recursive_absolute(_out)
		var f := FileAccess.open("%s/%s.csv" % [_out, _case], FileAccess.WRITE)
		f.store_line("frame,t," + ",".join(_cols) + ",events")
		for r in _rows:
			f.store_line(r)
		f.close()
		print("audio_sync: wrote %s/%s.csv (%d frames)" % [_out, _case, _rows.size()])
		_cols = []
		get_tree().quit()
