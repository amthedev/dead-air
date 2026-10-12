extends SceneTree
## Dev: bounding box (raw GLB, times a scale) of models given as path:scale pairs.
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split(":")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path("res://" + parts[0]), state)
		var root := doc.generate_scene(state) as Node3D
		var box := AABB()
		var first := true
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var xf := Transform3D()
			var p: Node = m
			while p != root:
				xf = (p as Node3D).transform * xf
				p = p.get_parent()
			var b := xf * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var s := float(parts[1])
		print("%-60s min %s max %s" % [parts[0].get_file() + " " + parts[0].get_base_dir().get_file(), (box.position * s).snapped(Vector3.ONE * 0.001), (box.end * s).snapped(Vector3.ONE * 0.001)])
		root.free()
	quit()
