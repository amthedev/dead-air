extends Node3D
## Dev: shows a Meshy Auto Split result with every part in its own colour and its index, from the
## front, and prints each part's bounds — to tell which part is the lever, the door leaf, the knob.
##   $GODOT --path . res://dev/capture.tscn -- --scene=res://dev/split_view.tscn --split=assets_src/meshy/<slug>/auto-split_<id>/model.glb --out=dev/out/split_<slug>.png

const COLORS := [Color(0.9, 0.2, 0.2), Color(0.2, 0.8, 0.3), Color(0.25, 0.4, 0.95), Color(0.95, 0.8, 0.2),
	Color(0.8, 0.3, 0.9), Color(0.2, 0.85, 0.9), Color(1.0, 0.55, 0.15), Color(0.6, 0.6, 0.6),
	Color(0.5, 0.25, 0.1), Color(0.1, 0.45, 0.3), Color(0.95, 0.5, 0.7), Color(0.4, 0.4, 0.1),
	Color(0.1, 0.1, 0.5), Color(0.6, 0.9, 0.5)]


func _ready() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--split="):
			path = a.trim_prefix("--split=")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://" + path), state)
	var root := doc.generate_scene(state) as Node3D
	add_child(root)
	var box := AABB()
	var first := true
	var i := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var b := (mi.global_transform * mi.get_aabb()).abs()
		box = b if first else box.merge(b)
		first = false
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORS[i % COLORS.size()]
		mi.material_override = mat
		var tris := 0
		for s in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("split_part %d %s tris=%d aabb=%s centre=%s" % [i, mi.name, tris, b, b.get_center()])
		var label := Label3D.new()
		label.text = str(i)
		label.font_size = 64
		label.pixel_size = 0.0012
		label.no_depth_test = true
		label.outline_size = 16
		label.position = b.get_center() + Vector3(0, 0, b.size.z * 0.5 + 0.05)
		add_child(label)
		i += 1
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.x, box.size.y) * 1.08
	cam.position = box.get_center() + Vector3(0, 0, box.size.z + 2.0)
	add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 20, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.08, 0.08, 0.08)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	add_child(env)
