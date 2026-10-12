class_name MeshFixes
## Repairs common problems in AI-generated meshes. Shared by the import script and dev tools.


## Meshy untextured outputs (e.g. meshy-t2 previews) ship without vertex normals, which renders
## them flat and blown out. Regenerates smooth normals on every surface that lacks them.
## Returns how many surfaces were fixed.
static func ensure_normals(root: Node) -> int:
	var fixed := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null:
			continue
		var rebuilt := ArrayMesh.new()
		var changed := false
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var normals = arrays[Mesh.ARRAY_NORMAL]
			var st := SurfaceTool.new()
			st.create_from(mesh, s)
			if normals == null or normals.is_empty():
				st.generate_normals()
				changed = true
				fixed += 1
			st.set_material(mesh.surface_get_material(s))
			st.commit(rebuilt)
			rebuilt.surface_set_name(s, mesh.surface_get_name(s))
		if changed:
			instance.mesh = rebuilt
	return fixed
