@tool
extends EditorScenePostImport
## Default post-import script for every imported 3D scene (set in project.godot importer_defaults).
## Fixes AI-generated meshes before they reach the game.


func _post_import(scene: Node) -> Object:
	var fixed := MeshFixes.ensure_normals(scene)
	if fixed > 0:
		print("meshy_post_import: generated normals on %d surface(s) in %s" % [fixed, get_source_file()])
	return scene
