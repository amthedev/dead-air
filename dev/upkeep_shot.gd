extends Node
## Dev: the power room's upkeep in the real station (Allan, 20/10: refuelling from a counted can, the
## filter taken out, beaten clean and put back), played in real frames. PNGs from his own eyes, or
## from a witness camera, at the given real seconds after the action starts.
##   tools/godot_slot.sh $GODOT --path . --resolution 1280x720 res://dev/upkeep_shot.tscn -- \
##       --action=look|take|pour|filter|carry --out=dev/out/upkeep/x --at=0,1,2 [--mission=m03]
##       [--witness=1 --wcam=x,y,z --wlook=x,y,z] [--fuel=20] [--filter=10] [--dark=1] [--eyes=x,y,z --face=x,y,z]
## --dark=1 starves the generator first (the room on its emergency light); "look" only frames the room.

var args := {"out": "dev/out/upkeep/x", "at": "0", "witness": "0", "action": "look", "mission": "m02",
	"wcam": "-6.6,1.75,3.6", "wlook": "-9.6,0.8,6.3", "fuel": "20", "filter": "10", "dark": "0", "eyes": "", "face": "", "fill": "0", "walk": "0", "clean": "0", "wcam2": "", "dur": "6"}
var _cam: Camera3D
var station: Station
var _frames := 0
var _t := -INF
var _shots: Array[float] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (a document open pauses the game: the shots still come)
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			args[p[0]] = p[1]
	for s in str(args["at"]).split_floats(","):
		_shots.append(s)
	_shots.sort()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + str(args["out"]).get_base_dir()))


func _v(key: String) -> Vector3:
	var c := str(args[key]).split_floats(",")
	return Vector3(c[0], c[1], c[2])


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 2:
		Sim.new_game(str(args["mission"]))
		station = (load("res://scenes/station/station.tscn") as PackedScene).instantiate()
		add_child(station)
	elif _frames == 8:
		Sim.sim.upkeep.fuel = float(args["fuel"])   # (after the station: its own --mission starts the night again)
		Sim.sim.upkeep.filter = float(args["filter"])
		station.get_node("Upkeep").call("refresh")
		var mara := station.hellem()
		if mara:
			mara.global_position = MaraActor.SPOTS["home"]["pos"]
		if str(args["dark"]) == "1":
			Sim.sim.upkeep.fuel = 0.0
			Sim.sim.upkeep.update(0.1, Sim.sim.power, false)
		if str(args["eyes"]) != "":
			station.player.global_position = _v("eyes") - Vector3(0, 1.6, 0)
		if str(args["face"]) != "":
			var f := _v("face")
			station.player.look_toward(f) if station.player.has_method("look_toward") else station.player.look_at(Vector3(f.x, station.player.global_position.y, f.z), Vector3.UP)
		if str(args["fill"]) == "1":   # (a work light for looking at hands and contact: not the game's lighting)
			var fill := OmniLight3D.new()
			fill.omni_range = 7.0
			fill.light_energy = 1.4
			fill.shadow_enabled = true
			add_child(fill)
			fill.global_position = _v("wcam") + Vector3(0, 0.4, 0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # (the real mouse over the window must not turn him)
		if str(args["clean"]) == "1":   # (for a video: no notes, subtitles or crosshair over the picture)
			for cl: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
				cl.visible = false
		_start_action()
		if str(args["witness"]) == "1":
			var cam := Camera3D.new()
			add_child(cam)
			cam.global_position = _v("wcam")
			cam.look_at(_v("wlook"), Vector3.UP)
			cam.fov = 62
			cam.current = true
			_cam = cam
		_t = 0.0
	elif _t != -INF:
		_t += delta
		if str(args["clean"]) == "1":   # (notes come up later in the night: kept off every frame)
			for cl: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
				cl.visible = false
			var sub := station.get("_subtitles") as CanvasLayer
			if sub:
				sub.offset = Vector2(0, -10000)   # (it sets its own visible each frame: moved off the picture)
		if _cam and str(args["wcam2"]) != "":   # (a slow dolly from wcam to wcam2 over --dur seconds, eased)
			var k := smoothstep(0.0, 1.0, clampf(_t / float(args["dur"]), 0.0, 1.0))
			_cam.global_position = _v("wcam").lerp(_v("wcam2"), k)
			_cam.look_at(_v("wlook"), Vector3.UP)
		if str(args["walk"]) != "0" and _t > 0.4:   # (walks him forward, as the key would)
			Input.action_press("move_forward")
		if not _shots.is_empty() and _t >= _shots[0]:
			var at: float = _shots.pop_front()
			var img := get_viewport().get_texture().get_image()
			var path := "res://%s_%s.png" % [args["out"], ("%.2f" % at)]
			img.save_png(ProjectSettings.globalize_path(path))
			var up := Sim.sim.upkeep
			var bd := station.player.body
			var ph := station.player.global_transform.affine_inverse()
			print("hands local R %s L %s" % [ph * bd.right_fist(false).global_position, ph * bd.left_fist(false).global_position])
			print("shot %s  t=%.2f  fuel=%.1f filter=%.1f held=%s cans=%d out=%s  player %s yaw %.0f  task %.2f pitch %.1f cam %.1f" % [path, _t, up.fuel, up.filter, up.held, up.cans, up.filter_out, station.player.global_position, rad_to_deg(station.player.rotation.y), station.player.body.task_time(), rad_to_deg(station.player.head.rotation.x), rad_to_deg(station.player.camera.global_rotation.x)])
			if _shots.is_empty():
				get_tree().quit()


## The action, as the player starts it: through the same interactables he uses.
func _start_action() -> void:
	var act := str(args["action"])
	if act == "look":
		return
	if act == "ghost":   # (the refuel by nobody: he is out of the room, a can goes and the tank fills)
		station.player.global_position = Vector3(0.0, 0.0, -4.0)
		Sim.sim.upkeep.queue_ghost({"cans": 1, "fuel": 10})
		for sl: Dictionary in (station.get_node("Upkeep") as UpkeepRoom)._slots:
			if sl["can"] != null:
				print("slot ", (sl["can"] as Node3D).global_position)
		return
	if act == "log":   # (the diesel log with tonight's line already in it, for a can not yet taken)
		Sim.sim.upkeep.prophecy = "04:12"
		var room := station.get_node("Upkeep") as UpkeepRoom
		get_tree().root.add_child(DocumentProp.DocumentReader.new(tr("upkeep.log.title"), room.log_text()))
		return
	var u := station.get_node_or_null("Upkeep") as Node
	if u == null:
		push_error("upkeep_shot: no Upkeep node in the station")
		return
	u.call("dev_start", act, station.player)
