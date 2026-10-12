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


## Meshy's PBR maps often make painted surfaces read as bare chrome. Godot multiplies the texture
## channels by the scalar values, so "metallic" and "roughness" below 1.0 scale the maps down.
## Keys: metallic, roughness, specular, normal_scale (floats). "scale" is applied by the import
## script to the scene root. Returns how many materials were changed.
static func apply_material_fixes(root: Node, fixes: Dictionary) -> int:
	var changed := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			if fixes.has("metallic"):
				mat.metallic = float(fixes["metallic"])
			if fixes.has("roughness"):
				mat.roughness = float(fixes["roughness"])
			if fixes.has("normal_scale"):
				mat.normal_scale = float(fixes["normal_scale"])
			if fixes.has("specular"):
				mat.metallic_specular = float(fixes["specular"])
			changed += 1
	return changed
