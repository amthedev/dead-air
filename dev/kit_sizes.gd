extends SceneTree
## Dev: prints the size and local bounds of CC0 models and kit pieces.
##   $GODOT --headless --path . -s res://dev/kit_sizes.gd -- id1 id2 kit/piece ...
func _init() -> void:
	for id in OS.get_cmdline_user_args():
		if id.contains("/"):
			var parts := id.split("/")
			var root := Kit.scene(parts[0]).instantiate()
			var mi := root.find_child(parts[1], true, false) as MeshInstance3D
			print("%s  aabb=%s" % [id, mi.get_aabb() if mi else "missing"])
			root.free()
		else:
			var node := Kit.scene(id).instantiate() as Node3D
			print("%s  local=%s" % [id, Kit._local_aabb(node)])
			node.free()
	quit()
