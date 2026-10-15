extends Node
## Dev: how tall the print on every console's screens and papers stands on a 1280×720 frame, from
## its focus view (and leaned in, where the console has the reading zoom). Headless:
##   $GODOT --headless --path . res://dev/text_audit.tscn [-- --mission=m01]
## Prints one line per screen: console, screen, smallest Control font (px), on-screen px at 720p.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var missions := ["m01", "m02", "m03", "m04", "m05"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mission="):
			missions = [arg.trim_prefix("--mission=")]
	var fov := float(Settings.get_value("video/fov"))
	for m in missions:
		Sim.new_game(m)
		var station := (load("res://scenes/station/station.tscn") as PackedScene).instantiate() as Station
		get_tree().root.add_child(station)
		for i in 3:
			await get_tree().process_frame
		for name in station.consoles:
			var c := station.consoles[name] as Console
			if not (c is Console):
				continue
			for k in c.screens.size():
				var s: ScreenSurface = c.screens[k]
				var smallest := 999
				var where := ""
				for n in s.viewport.find_children("*", "Control", true, false):
					var ctl := n as Control
					var fs := 0
					if ctl is RichTextLabel:
						fs = ctl.get_theme_font_size("normal_font_size")
					elif ctl is Label or ctl is Button:
						if (ctl.get("text") as String).strip_edges() == "":
							continue
						fs = ctl.get_theme_font_size("font_size")
					if fs > 0 and fs < smallest:
						smallest = fs
						where = str(ctl.get("text")).substr(0, 24).replace("\n", " ")
				if smallest == 999:
					continue
				var d := absf((c.focus.global_transform.affine_inverse() * s.global_position).z)
				var mpp := s.size_m.x / float(s.resolution.x)
				print("text_audit %s %-12s screen%d font=%2d  focus %.2f m -> %.1f px @720  ('%s')" % [m, name, k, smallest, d,
					Console.text_px_at(mpp, smallest, d, fov), where])
		station.free()
	get_tree().quit()
