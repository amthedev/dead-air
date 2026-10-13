extends Node3D
## Dev: one city set (WorldQa.build: bridge | yard | metro | tunnel | aurora) seen from --cam=x,y,z
## towards --at=x,y,z with its own camera turned off (--setcam keeps the set's own CCTV camera).
## --open holds the Linha Norte elevator open. Rua Aurora: --frame=R2|R3|R4|R5 poses a frame of the
## other version; --mission=m03 runs that chapter (the default for aurora). --color=1 takes the
## people's night-vision glow off (it is for the CCTV feed; a colour shot shows their own textures).
func _ready() -> void:
	var a := {"set": "metro", "cam": "2,1.6,2", "at": "-1.5,1.1,-3"}
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	Sim.new_game(str(a.get("mission", "m03" if a["set"] == "aurora" else "m01")))
	var set := WorldQa.build(str(a["set"]))
	add_child(set)
	if a.has("frame") and set is AuroraStreet:
		(set as AuroraStreet).pose_frame.call_deferred(str(a["frame"]))
		a["static"] = "1"
	if set is LinhaNorte and a.has("open"):
		(set as LinhaNorte)._open_until = Time.get_ticks_msec() + 60000
	if set is CitySet and not a.has("static"):
		var tick := Timer.new()
		tick.wait_time = 0.2
		tick.autostart = true
		tick.timeout.connect(func() -> void: (set as CitySet).sync(Sim.sim))
		add_child(tick)
	if a.has("color"):
		_strip_ir.call_deferred(set)
	if a.has("setcam"):
		return
	var cam := Camera3D.new()
	add_child(cam)
	var c := (a["cam"] as String).split_floats(",")
	var t := (a["at"] as String).split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(t[0], t[1], t[2]))
	cam.make_current()
	if a.has("lamp"):   # --lamp: a work light at the camera (dark places: the K gallery)
		var lamp := OmniLight3D.new()
		lamp.omni_range = 9.0
		lamp.light_energy = float(a["lamp"]) if str(a["lamp"]) != "1" else 1.5
		lamp.shadow_enabled = true
		cam.add_child(lamp)


func _strip_ir(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var overlay := (node as MeshInstance3D).material_overlay as ShaderMaterial
		if overlay and overlay.shader and overlay.shader.resource_path.ends_with("ir_reflect.gdshader"):
			(node as MeshInstance3D).material_overlay = null
