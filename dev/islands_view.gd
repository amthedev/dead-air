extends Node3D
## Dev: a model's loose pieces (meshy-t2 "native parts" come as separate islands of one mesh),
## each painted its own colour, seen from --cam towards --at (orthographic with --ortho=<h>);
## --textured shows the real texture instead. Prints the pieces, largest first.
##   $GODOT --path . res://dev/capture.tscn -- --scene=res://dev/islands_view.tscn --glb=<path> ...

func _ready() -> void:
	var a := {"cam": "0,1,3", "at": "0,0.8,0"}
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://" + str(a["glb"])), state)
	var src := doc.generate_scene(state) as Node3D
	add_child(src)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pieces: Array = []
	for node in src.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var out := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var topo := MeshFixes._topology(v, idx)
			var weld: PackedInt32Array = topo[0]
			var fa: PackedFloat32Array = topo[3]
			var parent := {}
			var find := func(x: int) -> int:
				while parent.get(x, x) != x:
					x = parent[x]
				return x
			for f in idx.size() / 3:
				var r0: int = find.call(weld[idx[f * 3]])
				for k in [1, 2]:
					var r1: int = find.call(weld[idx[f * 3 + k]])
					if r0 != r1:
						parent[r1] = r0
			var groups := {}
			for f in idx.size() / 3:
				var r: int = find.call(weld[idx[f * 3]])
				if not groups.has(r):
					groups[r] = {"tris": PackedInt32Array(), "area": 0.0, "box": AABB(v[idx[f * 3]], Vector3.ZERO)}
				var g: Dictionary = groups[r]
				var tris: PackedInt32Array = g["tris"]   # packed arrays are values: write it back
				tris.append_array([idx[f * 3], idx[f * 3 + 1], idx[f * 3 + 2]])
				g["tris"] = tris
				g["area"] = float(g["area"]) + fa[f]
				for k in 3:
					g["box"] = (g["box"] as AABB).expand(v[idx[f * 3 + k]])
			var biggest := 0.0
			for r in groups:
				biggest = maxf(biggest, float(groups[r]["area"]))
			for r in groups:
				var g: Dictionary = groups[r]
				pieces.append(g)
				if a.has("body") and float(g["area"]) < biggest:
					continue   # --body: only the largest piece (what is behind the moving parts?)
				if a.has("textured") and not a.has("body"):
					continue
				var part := arr.duplicate()
				part[Mesh.ARRAY_INDEX] = g["tris"]
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color.from_hsv(rng.randf(), 0.75, 0.95)
				if a.has("textured"):
					mat = mi.mesh.surface_get_material(s)
				out.surface_set_material(out.get_surface_count() - 1, mat)
		if not a.has("textured") or a.has("body"):
			mi.mesh = out
	pieces.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["area"]) > float(y["area"]))
	print("islands: %d" % pieces.size())
	for i in mini(pieces.size(), int(a.get("list", "25"))):
		var g: Dictionary = pieces[i]
		var b: AABB = g["box"]
		print("  %2d  area %.4f m²  tris %5d  centre %s  size %s" % [i, g["area"], (g["tris"] as PackedInt32Array).size() / 3, b.get_center().snapped(Vector3.ONE * 0.001), b.size.snapped(Vector3.ONE * 0.001)])
	var cam := Camera3D.new()
	add_child(cam)
	var c := (a["cam"] as String).split_floats(",")
	var t := (a["at"] as String).split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(t[0], t[1], t[2]))
	if a.has("ortho"):
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(a["ortho"])
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.12, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	add_child(env)
