extends SceneTree
## Dev: size and direct children (pieces) of every model under a folder.
##   $GODOT --headless --path . -s dev/asset_report.gd -- res://assets/models/cc0

func _init() -> void:
	var root_dir := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://assets/models/cc0"
	for id in DirAccess.get_directories_at(root_dir):
		var path := "%s/%s/%s.gltf" % [root_dir, id, id]
		if not ResourceLoader.exists(path):
			print(id, ": not imported")
			continue
		var node := (load(path) as PackedScene).instantiate() as Node3D
		var box := _aabb(node, Transform3D.IDENTITY)
		var pieces: Array[String] = []
		var top := node.get_child(0) if node.get_child_count() == 1 and node.get_child(0).get_child_count() > 1 else node
		for c in top.get_children():
			if c is Node3D:
				var b := _aabb(c, (c as Node3D).transform)
				pieces.append("%s[%.2fx%.2fx%.2f]" % [c.name, b.size.x, b.size.y, b.size.z])
		print("%s: size %.2f x %.2f x %.2f  pieces=%d  %s" % [id, box.size.x, box.size.y, box.size.z, pieces.size(), ", ".join(pieces.slice(0, 14)) if pieces.size() > 1 else ""])
		node.free()
	quit()


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = xf * (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in n.get_children():
		if c is Node3D:
			var b := _aabb(c, xf * (c as Node3D).transform)
			if b.size != Vector3.ZERO:
				out = b if first else out.merge(b)
				first = false
	return out
