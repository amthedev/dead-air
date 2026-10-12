extends Node3D
## Dev: shows one modular kit piece. --kit=<id> --piece=<name>
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else ""
	var mi := Kit.piece(self, args["kit"], args["piece"], Vector3.ZERO)
	var box := mi.get_aabb()
	print("piece_aabb: ", box)
	var cam := Camera3D.new()
	add_child(cam)
	var c := box.get_center()
	var side := -1.0 if args.has("back") else 1.0
	cam.position = c + Vector3(box.size.x * 0.6, 0.2, side * (maxf(box.size.x, box.size.y) * 1.3 + box.size.z))
	cam.look_at(c)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.15, 0.15, 0.15)
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(env)
