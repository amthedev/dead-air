extends SceneTree
## Saves the animation clips of Meshy GLBs (outside the imported assets) as Godot animation
## libraries, so a character's extra clips don't each carry the whole model and its 4K textures.
##   $GODOT --headless --path . --script res://dev/extract_clips.gd -- <src.glb> <dst.res> [<src> <dst> ...]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(args[i]), state) != OK:
			printerr("cannot read ", args[i])
			continue
		var scene := doc.generate_scene(state) as Node3D
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var lib := AnimationLibrary.new()
		for clip in player.get_animation_list():
			lib.add_animation(clip, player.get_animation(clip).duplicate(true))
		var err := ResourceSaver.save(lib, args[i + 1], ResourceSaver.FLAG_COMPRESS)
		print("%s -> %s: %d clips (%s)" % [args[i], args[i + 1], lib.get_animation_list().size(), error_string(err)])
		scene.free()
	quit()
