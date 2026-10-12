extends Node3D
## Dev: height of a model's surface under given x,z points (model as imported, scale included).
##   $GODOT --headless --path . res://dev/probe_height.tscn -- --model=res://... "x,z;x,z;..."
func _ready() -> void:
	var path := ""
	var points: Array[Vector2] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="):
			path = a.trim_prefix("--model=")
		else:   # "x,z" or several "x,z;x,z;..." in one argument
			for one in a.split(";"):
				var f := one.split_floats(",")
				if f.size() == 2:
					points.append(Vector2(f[0], f[1]))
	var model := (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).create_trimesh_collision()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--front="):   # "y,z": a ray along −X from far +X at that height (a sign's face)
			var f := a.trim_prefix("--front=").split_floats(",")
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(20, f[0], f[1]), Vector3(-20, f[0], f[1])))
			print("front at (y %.2f, z %.2f): %s" % [f[0], f[1], ("%.3f" % h["position"].x) if not h.is_empty() else "none"])
	var up_from := -INF
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--up="):   # also look up from this height: the underside above (a canopy)
			up_from = float(a.trim_prefix("--up="))
	for p in points:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 20.0, p.y), Vector3(p.x, -5.0, p.y)))
		var line := "height at (%.2f, %.2f): %s" % [p.x, p.y, ("%.3f" % hit["position"].y) if not hit.is_empty() else "none"]
		if up_from > -INF:
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, up_from, p.y), Vector3(p.x, 20.0, p.y))
			q.hit_back_faces = false
			var above := space.intersect_ray(q)
			line += "  underside %s" % (("%.3f" % above["position"].y) if not above.is_empty() else "none")
		print(line)
	get_tree().quit()
