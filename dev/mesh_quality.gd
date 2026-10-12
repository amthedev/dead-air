extends SceneTree
## Dev: how crumpled each model's shading is (MeshFixes.crumple_index, degrees), as imported and
## after MeshFixes.smooth_crumples, with the time it takes.
##   $GODOT --headless --path . --script res://dev/mesh_quality.gd [-- --only=<name part>]

func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var paths: Array[String] = []
	for dir in ["res://assets/models/station", "res://assets/models/city", "res://assets/models/tunnel", "res://assets/models/robot", "res://assets/models/props", "res://assets/models/characters"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".glb") and (only == "" or f.contains(only)):
				paths.append(dir + "/" + f)
	print("%-48s %8s %8s %7s %8s" % ["model", "before", "after", "tris", "seconds"])
	for path in paths:
		var scene := (load(path) as PackedScene).instantiate()
		var before := MeshFixes.crumple_index(scene)
		var tris := 0
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				tris += m.surface_get_array_index_len(s) / 3
		var t0 := Time.get_ticks_msec()
		MeshFixes.smooth_crumples(scene)
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		var after := MeshFixes.crumple_index(scene)
		print("%-48s %8.2f %8.2f %7d %8.1f" % [path.trim_prefix("res://assets/models/"), before, after, tris, secs])
		scene.free()
	quit()
