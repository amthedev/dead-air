extends Node
## Dev (temporário): a porta K-49 de perto, fechada e soldada, na estação real (noite 4, estante afastada).
##   tools/godot_slot.sh $GODOT --path . res://dev/_tmp_door.tscn -- --out=dev/out/door --cam=x,y,z --at=x,y,z
var args := {"out": "dev/out/door", "cam": "-9.4,1.4,-3.3", "at": "-10.9,1.1,-3.3", "fill": "1"}
var station: Station
var _frames := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			args[p[0]] = p[1]

func _process(_d: float) -> void:
	_frames += 1
	if _frames == 2:
		Sim.new_game("m04")
		Sim.sim.world.set_flag("k49.found", true)
		if str(args.get("open","0")) == "1":
			Sim.sim.world.set_flag("k49.open", true)
		station = (load("res://scenes/station/station.tscn") as PackedScene).instantiate()
		add_child(station)
	elif _frames == 8:
		var c := str(args["cam"]).split_floats(",")
		var t := str(args["at"]).split_floats(",")
		var cam := Camera3D.new()
		add_child(cam)
		cam.global_position = Vector3(c[0], c[1], c[2])
		cam.look_at(Vector3(t[0], t[1], t[2]), Vector3.UP)
		cam.fov = 55
		cam.current = true
		if str(args["fill"]) == "1":
			var l := OmniLight3D.new()
			l.omni_range = 4.0
			l.light_energy = 1.5
			add_child(l)
			l.global_position = cam.global_position + Vector3(0, 0.3, 0)
	elif _frames == 40:
		var img := get_viewport().get_texture().get_image()
		var path := ProjectSettings.globalize_path("res://%s.png" % args["out"])
		img.save_png(path)
		print("saved ", path)
		get_tree().quit()
