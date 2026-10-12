extends Node3D
## Dev: an articulated scene with every joint moved by --angle (degrees), seen from --cam=x,y,z
## towards --at=x,y,z (model space), lit; to check pivots and axes.
func _ready() -> void:
	var a := {"angle": "30", "cam": "0.6,1.2,1.4", "at": "0,0.8,0"}
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	var scene := (load(a["art"]) as PackedScene).instantiate() as Node3D
	add_child(scene)
	if a.has("smooth"):   # --smooth[=rounds,edge_deg]: MeshFixes.smooth_crumples first
		var sp := (str(a["smooth"]) if str(a["smooth"]) != "1" else "6,28").split_floats(",")
		MeshFixes.smooth_crumples(scene, int(sp[0]), sp[1])
	# --nonormal / --flat / --albedo: switch off the normal map / lighting detail, to see where a
	# blemish lives (geometry, normal map or colour texture).
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			mat = mat.duplicate() as StandardMaterial3D
			if a.has("nonormal"):
				mat.normal_enabled = false
			if a.has("albedo"):
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if a.has("flat"):
				mat.albedo_texture = null
				mat.albedo_color = Color(0.6, 0.6, 0.6)
				mat.normal_enabled = false
				mat.roughness_texture = null
				mat.metallic_texture = null
			m.set_surface_override_material(s, mat)
	var joints: Dictionary = scene.get_meta("joints", {})
	for pivot in scene.find_children("pivot_*", "Node3D", true, false):
		var name := str(pivot.name).trim_prefix("pivot_")
		var axis: Vector3 = pivot.get_meta("axis")
		var ang := float(a["angle"]) * (4.0 if str(joints[name]["type"]) == "spin" else 1.0)
		if str(joints[name]["type"]).begins_with("slide"):   # sliding joints: --angle in centimetres
			(pivot as Node3D).position += (pivot as Node3D).basis * axis.normalized() * ang * 0.01
		else:
			(pivot as Node3D).basis = Basis(axis.normalized(), deg_to_rad(ang)) * (pivot as Node3D).basis
	var cam := Camera3D.new()
	add_child(cam)
	var c := (a["cam"] as String).split_floats(",")
	var t := (a["at"] as String).split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(t[0], t[1], t[2]))
	if a.has("ortho"):   # --ortho=<height in metres>: a straight front view to measure parts
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(a["ortho"])
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.12, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	add_child(env)
