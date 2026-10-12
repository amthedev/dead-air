extends SceneTree
## Dev: prints local bounds of imported scenes.   -s res://dev/glb_bounds.gd -- res://a.glb ...
func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var node := (load(path) as PackedScene).instantiate() as Node3D
		print("%s  local=%s" % [path.get_file(), Kit._local_aabb(node)])
		node.free()
	quit()
