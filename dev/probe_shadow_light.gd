extends Node3D
## Dev: which light draws a given patch of the picture? Captures the view, then turns each
## shadowed light's shadow off in turn and prints how much the patch changes.
##   $GODOT --path . res://dev/probe_shadow_light.tscn -- --focus=map --rect=500,0,600,250

var _args := {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	get_window().size = Vector2i(1600, 900)
	get_window().always_on_top = true
	var station := (load("res://scenes/station/station.tscn") as PackedScene).instantiate() as Station
	add_child(station)
	await get_tree().create_timer(3.0).timeout
	var r := (str(_args.get("rect", "500,0,600,250"))).split_floats(",")
	var rect := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
	var base := await _grab(rect)
	for l in station.find_children("*", "Light3D", true, false):
		var light := l as Light3D
		if light is DirectionalLight3D or not light.shadow_enabled or not light.is_visible_in_tree():
			continue
		light.shadow_enabled = false
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := await _grab(rect)
		light.shadow_enabled = true
		var diff := 0.0
		for y in rect.size.y:
			for x in rect.size.x:
				diff += absf(img.get_pixel(x, y).get_luminance() - base.get_pixel(x, y).get_luminance())
		diff /= rect.size.x * rect.size.y
		if diff > 0.002:
			print("light %s %s at %s  patch change %.4f  angle %s range %s" % [light.name, light.get_class(), light.global_position.snapped(Vector3.ONE * 0.01), diff,
				(light as SpotLight3D).spot_angle if light is SpotLight3D else "-", (light as SpotLight3D).spot_range if light is SpotLight3D else (light as OmniLight3D).omni_range])
	get_tree().quit()


func _grab(rect: Rect2i) -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image().get_region(rect)
