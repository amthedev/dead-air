extends Node3D
## Dev-only capture tool: renders a scene or a raw model file to PNG so it can be inspected.
##
## Scene:  $GODOT --path . res://dev/capture.tscn -- --scene=res://scenes/x.tscn --out=dev/out/x.png [--wait=1.5]
## Model:  $GODOT --path . res://dev/capture.tscn -- --model=assets_src/meshy/<slug>/<dir>/model.glb [--angles=4]
##         [--anim=<clip name>] [--anim-time=0.5] [--out=dev/out/model.png]
## Common: [--size=1600x900]
##
## Model mode loads the file with GLTFDocument (no import needed), lights it on a neutral stage,
## frames it automatically and prints a "capture_report:" JSON line with triangle count, size,
## materials and animation clips.

var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var size := str(_args.get("size", "1600x900")).split("x")
	await _windowed(Vector2i(int(size[0]), int(size[1])))
	# macOS stops drawing a window that is covered, and the capture would wait forever.
	get_window().always_on_top = true

	if _args.has("scene"):
		await _capture_scene(_args["scene"])
	elif _args.has("model"):
		await _capture_model(_args["model"])
	else:
		push_error("capture: pass --scene=res://... or --model=path")
	get_tree().quit()


## The window at exactly this size. A player's "fullscreen" setting (applied by Settings at start)
## would ignore --size, and macOS finishes going fullscreen a moment later, undoing an early request.
func _windowed(want: Vector2i) -> void:
	var since := -1.0
	for i in 2000:
		var w := get_window()
		if w.mode == Window.MODE_WINDOWED and w.size == want:
			var now := Time.get_ticks_msec() / 1000.0
			since = now if since < 0.0 else since
			if now - since >= 1.5:   # held a moment: no fullscreen transition still under way
				return
		else:
			since = -1.0
			w.mode = Window.MODE_WINDOWED
			w.size = want
		await get_tree().process_frame


func _capture_scene(path: String) -> void:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("capture: cannot load scene %s" % path)
		return
	add_child(packed.instantiate())
	await get_tree().create_timer(float(_args.get("wait", "1.5"))).timeout
	await _save_frame(_out_path("dev/out/scene.png"))


func _capture_model(path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(_abs_path(path), state)
	if err != OK:
		push_error("capture: cannot load %s (%s)" % [path, error_string(err)])
		return
	var model := doc.generate_scene(state) as Node3D
	add_child(model)
	var fixed := MeshFixes.ensure_normals(model)
	if fixed > 0:
		print("capture: generated missing normals on %d surface(s)" % fixed)
	_build_stage()
	_pose(model)

	var aabb := _world_aabb(model)
	_report(model, aabb)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 35.0
	var center := aabb.get_center()
	var radius := maxf(aabb.size.length() * 0.5, 0.01)
	var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * 0.9
	cam.near = dist * 0.01
	cam.far = dist * 10.0

	if _args.has("front"):
		await _capture_front(model, aabb, cam)
		return
	var angles := int(_args.get("angles", "4"))
	var base := _out_path("dev/out/model.png").get_basename()
	for i in angles:
		var yaw := TAU * i / angles + deg_to_rad(30.0)
		cam.position = center + Vector3(sin(yaw), 0.35, cos(yaw)).normalized() * dist
		cam.look_at(center, Vector3.UP)
		await _save_frame("%s_%d.png" % [base, i])


## Orthographic front view (looking down -Z) with a 10 cm grid, for measuring positions on a model.
## Prints the mapping so pixel coordinates can be converted back to model meters.
func _capture_front(_model: Node3D, aabb: AABB, cam: Camera3D) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var extent := maxf(aabb.size.y, aabb.size.x * 900.0 / 1600.0) * 1.1
	cam.size = extent
	var center := aabb.get_center()
	cam.position = Vector3(center.x, center.y, aabb.end.z + 2.0)
	cam.near = 0.01
	cam.far = 10.0
	cam.look_at(Vector3(center.x, center.y, aabb.position.z), Vector3.UP)
	var grid := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.2, 0.2, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var z := aabb.end.z + 0.5
	var x0 := snappedf(aabb.position.x - 0.2, 0.1)
	var y0 := snappedf(aabb.position.y - 0.2, 0.1)
	for i in int((aabb.size.x + 0.4) / 0.1) + 2:
		im.surface_add_vertex(Vector3(x0 + i * 0.1, y0, z))
		im.surface_add_vertex(Vector3(x0 + i * 0.1, aabb.end.y + 0.2, z))
	for i in int((aabb.size.y + 0.4) / 0.1) + 2:
		im.surface_add_vertex(Vector3(x0, y0 + i * 0.1, z))
		im.surface_add_vertex(Vector3(aabb.end.x + 0.2, y0 + i * 0.1, z))
	im.surface_end()
	grid.mesh = im
	add_child(grid)
	var size := get_window().size
	var px_per_m := float(size.y) / extent
	print("capture_front: center=(%.3f, %.3f) px_per_m=%.1f image=%dx%d (x_m = cx + (px - w/2)/k, y_m = cy - (py - h/2)/k)" % [center.x, center.y, px_per_m, size.x, size.y])
	await _save_frame(_out_path("dev/out/front.png"))


func _pose(model: Node) -> void:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or not _args.has("anim"):
		return
	var player := players[0] as AnimationPlayer
	player.play(_args["anim"])
	player.seek(float(_args.get("anim-time", "0.5")), true)
	player.pause()


func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.165, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.55)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Key, fill and rim lights, kept below clipping so form and texture detail stay readable.
	for spec in [[Vector3(-35, -40, 0), 0.9, true], [Vector3(-15, 130, 0), 0.3, false],
			[Vector3(-20, 190, 0), 0.6, false]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.shadow_enabled = spec[2]
		add_child(light)


func _world_aabb(root: Node) -> AABB:
	# Skinned characters: the mesh AABB is in bind space (often centimetres under a 0.01 armature);
	# the bones say where the body really is.
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var sk := skeletons[0] as Skeleton3D
		var box := AABB(sk.global_transform * sk.get_bone_global_pose(0).origin, Vector3.ZERO)
		for i in sk.get_bone_count():
			box = box.expand(sk.global_transform * sk.get_bone_global_pose(i).origin)
		return box.grow(0.12)
	var result := AABB()
	var first := true
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		var box: AABB = vi.global_transform * vi.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _report(root: Node, aabb: AABB) -> void:
	var triangles := 0
	var materials := {}
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var indices = arrays[Mesh.ARRAY_INDEX]
			var verts = arrays[Mesh.ARRAY_VERTEX]
			triangles += (indices.size() if indices != null else verts.size()) / 3
			var mat := mesh.surface_get_material(s)
			if mat:
				materials[mat.resource_name if mat.resource_name else "%s#%d" % [mat.get_class(), s]] = true
	var clips := []
	for player in root.find_children("*", "AnimationPlayer", true, false):
		clips.append_array((player as AnimationPlayer).get_animation_list())
	var report := {
		"meshes": meshes.size(),
		"triangles": triangles,
		"materials": materials.keys(),
		"size_m": [snappedf(aabb.size.x, 0.001), snappedf(aabb.size.y, 0.001), snappedf(aabb.size.z, 0.001)],
		"skeletons": root.find_children("*", "Skeleton3D", true, false).size(),
		"animations": clips,
	}
	print("capture_report: ", JSON.stringify(report))


func _save_frame(path: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	image.save_png(path)
	print("capture: saved ", path)


func _out_path(default: String) -> String:
	return _abs_path(str(_args.get("out", default)))


func _abs_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	return ProjectSettings.globalize_path("res://").path_join(path)
