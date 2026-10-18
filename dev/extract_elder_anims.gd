extends SceneTree
## Dev: the elder's Meshy text-to-motion clips (assets_src/meshy/elder-stare, elder-tilt) as bare
## Animation resources for the figure (MindEffects), without a second copy of his mesh and textures.
##   $GODOT --headless --path . --script res://dev/extract_elder_anims.gd
const OUT := "res://assets/models/characters/elder_anims/%s.res"
const SRC := {"Stare": "elder-stare", "Tilt": "elder-tilt"}


func _init() -> void:
	var ref: Node = (load("res://assets/models/characters/elder.glb") as PackedScene).instantiate()
	var ref_ap := ref.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var ref_paths := {}
	var idle := ref_ap.get_animation("Idle")
	for i in idle.get_track_count():
		ref_paths[str(idle.track_get_path(i))] = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/characters/elder_anims"))
	for name: String in SRC:
		var dir := "res://assets_src/meshy/%s" % SRC[name]
		var file := ""
		for d in DirAccess.get_directories_at(dir):
			if d.begins_with("animations_"):
				file = "%s/%s/result_animation.glb" % [dir, d]
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path(file), state)
		var scene := doc.generate_scene(state)
		var ap := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var anim := (ap.get_animation(ap.get_animation_list()[0]) as Animation).duplicate(true) as Animation
		var miss := 0
		for i in anim.get_track_count():
			if not ref_paths.has(str(anim.track_get_path(i))):
				miss += 1
		print(name, ": ", anim.get_track_count(), " tracks, ", miss, " not in elder.glb, length ", anim.length)
		ResourceSaver.save(anim, OUT % name.to_lower())
	quit()
