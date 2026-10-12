extends Node3D
## Dev: dumps several consecutive frames of fixed views so tools/noise_report.py can measure what
## flickers between frames (z-fighting, shadow or AO shimmer, fog crawl) and the fine grain on
## flat surfaces (Allan: "conserte qualquer ruído, por menor que seja").
##
##   $GODOT --path . res://dev/noise_audit.tscn -- [--frames=8] [--warm=3] [--only=<view>] [station args]
##   uv run --with numpy --with pillow python3 tools/noise_report.py dev/out/noise
## --pan=<deg per frame> turns the camera slowly while it records, to measure shimmer in motion
## (the report's "motion" column: frame-to-frame change on edges and fine detail).
##
## Station args (--quality=, --probe=, --mission=...) reach the station as usual. The player is
## parked out of the way; each view gets its own camera.

const VIEWS := {
	"radio_room": [Vector3(3.3, 1.6, -1.9), Vector3(-1.0, 1.0, -7.0)],
	"radio_desk": [Vector3(0.0, 1.55, -5.4), Vector3(0.0, 1.1, -8.3)],
	"corridor": [Vector3(11.0, 1.6, 0.0), Vector3(-6.0, 1.2, 0.0)],
	"archive": [Vector3(-5.9, 1.6, -1.8), Vector3(-10.5, 1.0, -5.5)],
	"energy": [Vector3(-5.0, 1.6, 6.9), Vector3(-10.0, 1.1, 2.0)],
	"workshop": [Vector3(4.9, 1.7, 1.7), Vector3(9.5, 0.6, 6.5)],
	"cameras": [Vector3(-2.6, 1.5, -2.5), Vector3(-3.4, 1.1, -6.0)],
	"floor_close": [Vector3(1.0, 1.0, -3.0), Vector3(1.5, 0.0, -4.5)],
}

var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	get_window().size = Vector2i(1600, 900)
	get_window().always_on_top = true
	var station := (load("res://scenes/station/station.tscn") as PackedScene).instantiate() as Station
	add_child(station)
	await get_tree().process_frame
	station.player.global_position = Vector3(0, -20, 0)   # parked below the floor, out of every view
	station.player.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.cull_mask = PlayerBody.others_mask()
	add_child(cam)
	cam.make_current()
	var frames := int(_args.get("frames", "8"))
	var warm := float(_args.get("warm", "3"))
	var tag := str(_args.get("tag", "base"))
	for view in VIEWS:
		if _args.has("only") and not str(view).contains(str(_args["only"])):
			continue
		var spec: Array = VIEWS[view]
		cam.global_position = spec[0]
		cam.look_at(spec[1], Vector3.UP)
		await get_tree().create_timer(warm).timeout
		var pan := float(_args.get("pan", "0"))   # degrees per frame: shimmer while the view moves
		for k in frames:
			if pan != 0.0:
				cam.rotate_y(deg_to_rad(pan))
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://dev/out/noise/%s__%s__%02d.png" % [tag, view, k])
		print("noise_audit: %s/%s %d frames" % [tag, view, frames])
	get_tree().quit()
