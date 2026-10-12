extends SceneTree
func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		var n := (load(path) as PackedScene).instantiate() as Node3D
		var box := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var xf := Transform3D()
			var p: Node = m
			while p != null and p != n.get_parent():
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var b := xf * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		print(path.get_file(), " min ", box.position.snapped(Vector3.ONE * 0.001), " max ", box.end.snapped(Vector3.ONE * 0.001))
		n.free()
	quit()
