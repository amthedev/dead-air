extends SceneTree
## Dev: the parts of an Auto Split result (one object per part): index, name, triangles, box.
##   $GODOT --headless --path . --script res://dev/split_parts.gd -- <split model.glb>
func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://" + path), state)
	var root := doc.generate_scene(state) as Node3D
	var k := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := Transform3D()
		var p: Node = m
		while p != root:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b := xf * m.get_aabb()
		var tris := 0
		for s in m.mesh.get_surface_count():
			tris += m.mesh.surface_get_array_index_len(s) / 3
		print("part %2d %-28s tris %6d  centre %s  size %s" % [k, m.name, tris, b.get_center().snapped(Vector3.ONE * 0.001), b.size.snapped(Vector3.ONE * 0.001)])
		k += 1
	root.free()
	quit()
