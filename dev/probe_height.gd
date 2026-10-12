extends Node3D
## Dev: height of a model's surface under given x,z points (model as imported, scale included).
##   $GODOT --headless --path . res://dev/probe_height.tscn -- --model=res://... x,z x,z ...
func _ready() -> void:
	var path := ""
	var points: Array[Vector2] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="):
			path = a.trim_prefix("--model=")
		else:
			var f := a.split_floats(",")
			points.append(Vector2(f[0], f[1]))
	var model := (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).create_trimesh_collision()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for p in points:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.0, p.y), Vector3(p.x, -1.0, p.y)))
		print("height at (%.2f, %.2f): %s" % [p.x, p.y, ("%.3f" % hit["position"].y) if not hit.is_empty() else "none"])
	get_tree().quit()
