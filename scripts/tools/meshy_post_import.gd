@tool
extends EditorScenePostImport
## Default post-import script for every imported 3D scene (set in project.godot importer_defaults).
## Fixes AI-generated meshes before they reach the game.

const FIXES_PATH := "res://data/asset_fixes.json"


func _post_import(scene: Node) -> Object:
	var fixed := MeshFixes.ensure_normals(scene)
	if fixed > 0:
		print("meshy_post_import: generated normals on %d surface(s) in %s" % [fixed, get_source_file()])
	var fixes := _fixes_for(get_source_file())
	if fixes.has("drop_islands"):   # area fraction: loose flakes (MeshFixes)
		var n := MeshFixes.drop_islands(scene, float(fixes["drop_islands"]))
		print("meshy_post_import: dropped %d loose triangle(s) in %s" % [n, get_source_file()])
	if fixes.has("smooth"):   # [rounds, edge degrees]: Meshy's crumpled shading (MeshFixes)
		var sm: Array = fixes["smooth"]
		var n := MeshFixes.smooth_crumples(scene, int(sm[0]), float(sm[1]))
		print("meshy_post_import: smoothed crumples on %d surface(s) in %s" % [n, get_source_file()])
	if not fixes.is_empty():
		if fixes.has("scale") and scene is Node3D:
			(scene as Node3D).scale *= float(fixes["scale"])
		var changed := MeshFixes.apply_material_fixes(scene, fixes)
		print("meshy_post_import: applied material fixes to %d material(s) in %s" % [changed, get_source_file()])
	return scene


func _fixes_for(source: String) -> Dictionary:
	if not FileAccess.file_exists(FIXES_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXES_PATH))
	if data is Dictionary and (data as Dictionary).has(source):
		return (data as Dictionary)[source]
	return {}
