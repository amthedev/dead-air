extends Node
## Dev: renders one city set straight to the window (no CCTV filter) to debug its layout.
##   $GODOT --path . res://dev/capture.tscn -- --scene=res://dev/city_view.tscn --set=bridge|yard|metro
##        [--advance=<s>] [--intents=<json;json>] [--orbit=x,y,z] (free camera position, looks at set origin)

func _ready() -> void:
	Sim.new_game()
	var which := "bridge"
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() < 2:
			continue
		match parts[0]:
			"set":
				which = parts[1]
			"advance":
				Sim.sim.advance(float(parts[1]))
			"intents":
				for raw in parts[1].split(";"):
					var parsed: Variant = JSON.parse_string(raw)
					if parsed is Dictionary:
						Sim.intent(parsed)
	var set: CitySet
	match which:
		"yard":
			set = RailYard.new()
		"metro":
			set = LinhaNorte.new()
		_:
			set = BridgeEast.new()
	add_child(set)
	set.sync(Sim.sim)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--orbit="):
			var v := arg.trim_prefix("--orbit=").split_floats(",")
			set.camera.position = Vector3(v[0], v[1], v[2])
			set.camera.look_at(Vector3(v[3], v[4], v[5]) if v.size() >= 6 else Vector3.ZERO, Vector3.UP)
	if OS.get_cmdline_user_args().has("--raw"):
		return   # as the station renders it (before the CCTV shader)
	for c in set.get_children():
		if c is WorldEnvironment:
			(c as WorldEnvironment).environment.ambient_light_energy = 0.6
