extends Node
## Turns a static Meshy model into an articulated scene (Allan: "animate objects without a rig").
## Meshy's Auto Split API cuts the model into parts but loses the texture; this tool keeps the
## original textured model and uses the split only to know which triangle belongs to which part.
##
##   $GODOT --headless --path . res://dev/articulate.tscn [-- --only=<model stem>]
##
## For every model in data/articulation.json:
##   1. loads the imported model (textured, with its import fixes) and the split (raw GLB);
##   2. labels every textured triangle with the nearest split part (spatial hash on the split's
##      vertices and triangle centres);
##   3. per moving part: keeps the requested triangles (a lever's narrow handle, one half of a
##      merged pair, a door's leaves inside box(x0,y0,x1,y1), all but a rectangle with
##      not_box(...)), and finds its joint:
##        hinge_x       the base where the part meets the body (contact points), axis = model X;
##        hinge_y_left  the part's left edge, axis = model Y (a door leaf on its hinges);
##        spin          the part's centre, axis = the facing direction of its front faces;
##   4. closes the hole each part leaves in the body with the split's cut faces (they exist only
##      in the split), coloured like the body around them;
##   5. writes the scene: root (same transform as the import) > Body + one pivot per part, the
##      part's mesh in pivot space, parts nested as asked ("parent"). Meta on the root:
##      source_model (the GLB, for console_fits.json) and joints {name: {type, axis}}.
##
## Meshy T2 models (smart topology) come in loose textured pieces, so they need no split: a spec
## without "split" picks each part as the pieces ("islands") whose centre lies inside
## "box": [x0, y0, x1, y1] (front view, raw model metres) and in front of "min_z", never the body
## (the largest piece). Nothing is cut, so there are no holes to close.

const CELL := 0.01


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/articulation.json"))
	for path in spec:
		if str(path).begins_with("_") or (only != "" and not str(path).contains(only)):
			continue
		_articulate(str(path), spec[path])
	get_tree().quit()


func _articulate(path: String, spec: Dictionary) -> void:
	var src := (load(path) as PackedScene).instantiate() as Node3D
	var islands := not spec.has("split")
	var split: Node3D = Node3D.new() if islands else _load_raw(str(spec["split"]))
	# ---- split parts: points (vertices + triangle centres) in model space, hashed
	var split_meshes: Array[MeshInstance3D] = []
	for n in split.find_children("*", "MeshInstance3D", true, false):
		split_meshes.append(n as MeshInstance3D)
	var grid := {}   # Vector3i -> Array[[point, part]]
	for k in split_meshes.size():
		var mi := split_meshes[k]
		var xf := _to_root(mi, split)
		for tri in _triangles(mi.mesh):
			var a: Vector3 = xf * tri[0]
			var b: Vector3 = xf * tri[1]
			var c: Vector3 = xf * tri[2]
			for p in [a, b, c, (a + b + c) / 3.0]:
				_hash_add(grid, p, k)
	# ---- textured triangles, labelled
	var src_meshes: Array[MeshInstance3D] = []
	for n in src.find_children("*", "MeshInstance3D", true, false):
		src_meshes.append(n as MeshInstance3D)
	var want := {}   # split index -> [part names]
	var anywhere: Array[String] = []   # parts with "split_parts": "all" (picked by their keep box)
	for name in spec["parts"]:
		if islands:
			continue
		if spec["parts"][name]["split_parts"] is String:
			anywhere.append(str(name))
			continue
		for k in spec["parts"][name]["split_parts"]:
			if not want.has(int(k)):
				want[int(k)] = []
			(want[int(k)] as Array).append(name)
	# per part: list of [mesh index, surface, triangle index]; body = the rest
	var parts := {}
	for name in spec["parts"]:
		parts[name] = []
	var labelled := 0
	if islands:
		labelled = _pick_islands(src_meshes, src, spec["parts"], parts)
	for m in (0 if islands else src_meshes.size()):
		var mi := src_meshes[m]
		var xf := _to_root(mi, src)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in idx.size() / 3:
				var centre: Vector3 = xf * ((verts[idx[t * 3]] + verts[idx[t * 3 + 1]] + verts[idx[t * 3 + 2]]) / 3.0)
				var k := _nearest(grid, centre)
				for name in anywhere:
					(parts[name] as Array).append([m, s, t, centre])
				if want.has(k):
					for name in want[k]:
						(parts[name] as Array).append([m, s, t, centre])
					labelled += 1
	# ---- refine each part (keep), find its joint
	var joints := {}
	for name in spec["parts"]:
		var ps: Dictionary = spec["parts"][name]
		var tris: Array = parts[name]
		tris = _keep(tris, str(ps.get("keep", "")))
		parts[name] = tris
		joints[name] = _joint(tris, str(ps["joint"]), src_meshes, src)
		if str(ps.get("pivot", "")) == "bottom":   # a lever turns at the foot of its handle
			var lowest := INF
			for t in tris:
				lowest = minf(lowest, t[3].y)
			joints[name]["pivot"] = Vector3(joints[name]["pivot"].x, lowest, joints[name]["pivot"].z)
		if ps.has("pivot_at"):   # given outright, e.g. a chair's seat on its column
			joints[name]["pivot"] = Vector3(ps["pivot_at"][0], ps["pivot_at"][1], ps["pivot_at"][2])
		if ps.has("axis"):   # given outright, e.g. [0, 1, 0] for a carousel lying flat on top
			joints[name]["axis"] = Vector3(ps["axis"][0], ps["axis"][1], ps["axis"][2])
		if ps.has("axis_from_fit"):   # the panel's own facing, measured by dev/fit_overlays
			var fit := Console.fit_data(path, str(ps["axis_from_fit"]))
			joints[name]["axis"] = Vector3(fit["z"][0], fit["z"][1], fit["z"][2])
		var j: Dictionary = joints[name]
		print("articulate: %s %-11s %5d tris  joint %-12s pivot %s axis %s" % [path.get_file(), name, tris.size(), ps["joint"], (j["pivot"] as Vector3).snapped(Vector3.ONE * 0.001), (j["axis"] as Vector3).snapped(Vector3.ONE * 0.01)])
	# ---- build the scene
	var taken := {}   # "m/s/t" -> part name
	for name in parts:
		for tri in parts[name]:
			taken["%d/%d/%d" % [tri[0], tri[1], tri[2]]] = name
	# "strays": {"to": part, "outside": [x0, y0, x1, y1]}: body triangles centred outside that front
	# rectangle join the part (bits of an arm the split left unlabelled stay in the air otherwise).
	if spec.has("strays"):
		var to := str(spec["strays"]["to"])
		var keep_r: Array = spec["strays"]["outside"]
		var moved := 0
		for m in src_meshes.size():
			var mi := src_meshes[m]
			var xf := _to_root(mi, src)
			for s in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for t in idx.size() / 3:
					var key := "%d/%d/%d" % [m, s, t]
					if taken.has(key):
						continue
					var centre: Vector3 = xf * ((verts[idx[t * 3]] + verts[idx[t * 3 + 1]] + verts[idx[t * 3 + 2]]) / 3.0)
					if centre.x < keep_r[0] or centre.x > keep_r[2] or centre.y < keep_r[1] or centre.y > keep_r[3]:
						taken[key] = to
						(parts[to] as Array).append([m, s, t, centre])
						moved += 1
		print("articulate: %d stray body triangles join %s" % [moved, to])
	# "holes": [[x0, y0, z0, x1, y1, z1], ...] (raw model metres): body triangles centred inside are
	# dropped (a doorway opened through the back of a door block, a plate cut back).
	for hb in spec.get("holes", []):
		var box := AABB(Vector3(hb[0], hb[1], hb[2]), Vector3(hb[3] - hb[0], hb[4] - hb[1], hb[5] - hb[2]))
		for m in src_meshes.size():
			var mi := src_meshes[m]
			var xf := _to_root(mi, src)
			for s in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for t in idx.size() / 3:
					var key := "%d/%d/%d" % [m, s, t]
					if taken.has(key):
						continue
					var centre: Vector3 = xf * ((verts[idx[t * 3]] + verts[idx[t * 3 + 1]] + verts[idx[t * 3 + 2]]) / 3.0)
					if box.has_point(centre):
						taken[key] = "(hole)"
	var root := Node3D.new()
	root.name = path.get_file().get_basename()
	root.transform = src.transform
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _build_mesh(src_meshes, src, func(m: int, s: int, t: int) -> bool: return not taken.has("%d/%d/%d" % [m, s, t]), Transform3D.IDENTITY)
	if spec.get("body_two_sided", false):   # a hollow shell seen from behind its lip (the door's frame from the vestibule)
		for i in body.mesh.get_surface_count():
			var bm := body.mesh.surface_get_material(i) as BaseMaterial3D
			if bm:
				var two := bm.duplicate() as BaseMaterial3D
				two.cull_mode = BaseMaterial3D.CULL_DISABLED
				body.mesh.surface_set_material(i, two)
	root.add_child(body)
	body.owner = root
	# Cut faces from the split close the holes behind every moving part.
	var patch: ArrayMesh = _cut_faces(split_meshes, split, src_meshes, src, want) if spec.get("close_cuts", false) else null
	if patch != null:
		var cap := MeshInstance3D.new()
		cap.name = "CutFaces"
		cap.mesh = patch
		cap.material_override = StationBuilder.paint(_body_tone(src_meshes), 0.8, 0.3)
		root.add_child(cap)
		cap.owner = root
	var pivots := {}
	var order: Array = spec["parts"].keys()
	order.sort_custom(func(a: String, b: String) -> bool: return not spec["parts"][a].has("parent") and spec["parts"][b].has("parent"))
	for name in order:
		var ps: Dictionary = spec["parts"][name]
		var j: Dictionary = joints[name]
		var pivot := Node3D.new()
		pivot.name = "pivot_" + name
		var parent: Node3D = pivots.get(str(ps.get("parent", "")), root)
		var world := Transform3D(Basis(), j["pivot"])
		pivot.transform = (_model_xf(parent, root)).affine_inverse() * world
		parent.add_child(pivot)
		pivot.owner = root
		pivot.set_meta("axis", j["axis"])
		pivot.set_meta("type", str(ps["joint"]))
		var mine := {}
		for tri in parts[name]:
			mine["%d/%d/%d" % [tri[0], tri[1], tri[2]]] = true
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = _build_mesh(src_meshes, src, func(m: int, s: int, t: int) -> bool: return mine.has("%d/%d/%d" % [m, s, t]), world.affine_inverse())
		pivot.add_child(mi)
		mi.owner = root
		pivots[name] = pivot
	# "tubes": [{"in": part or "" (the body), "rrect": [x0,y0,x1,y1,r], "z": [z0,z1], "inward": bool}]:
	# the side wall of a rounded slab (a door leaf's edge, or the frame's opening: inward). The
	# textured model is a hollow shell, so a part cut out of it has no thickness without this.
	var tube_mat := StationBuilder.paint(_body_tone(src_meshes), 0.8, 0.3)
	tube_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for tb in spec.get("tubes", []):
		var host: Node3D = root
		var offset := Vector3.ZERO
		if str(tb.get("in", "")) != "":
			host = pivots[str(tb["in"])]
			offset = -(joints[str(tb["in"])]["pivot"] as Vector3)
		var mesh := _tube_mesh(tb["rrect"], tb["z"], bool(tb.get("inward", false)), offset)
		var tm := MeshInstance3D.new()
		tm.name = "Tube" + str(tb.get("in", "Body")).capitalize()
		tm.mesh = mesh
		tm.material_override = tube_mat
		host.add_child(tm)
		tm.owner = root
	# "bands": [{"in", "outer": rrect, "inner": rrect, "z", "facing": ±1}]: a flat black gasket ring
	# between two outlines, laid over the ragged line where a part was cut out of the shell (a door
	# leaf's rim and the frame it leaves; Meshy's cut follows the triangles, not the outline).
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.025, 0.025, 0.028)
	band_mat.roughness = 0.9
	band_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for bd in spec.get("bands", []):
		var bhost: Node3D = root
		var boffset := Vector3.ZERO
		if str(bd.get("in", "")) != "":
			bhost = pivots[str(bd["in"])]
			boffset = -(joints[str(bd["in"])]["pivot"] as Vector3)
		var bmi := MeshInstance3D.new()
		bmi.name = "Band" + str(bd.get("in", "Body")).capitalize()
		bmi.mesh = _band_mesh(bd["outer"], bd["inner"], float(bd["z"]), float(bd["facing"]), boffset)
		bmi.material_override = band_mat
		bhost.add_child(bmi)
		bmi.owner = root
	var meta := {}
	for name in joints:
		meta[name] = {"type": spec["parts"][name]["joint"], "axis": joints[name]["axis"]}
	root.set_meta("joints", meta)
	root.set_meta("source_model", path)
	DirAccess.make_dir_recursive_absolute(str(spec["out"]).get_base_dir())
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, str(spec["out"]), ResourceSaver.FLAG_COMPRESS)
	print("articulate: %s -> %s (%s), %d textured triangles labelled as moving" % [path.get_file(), spec["out"], error_string(err), labelled])
	root.free()
	src.free()
	split.free()   # (an empty node for T2 models)


# ---------------------------------------------------------------- parts and joints

## T2 models: every textured triangle labelled by its loose piece; each part takes the pieces whose
## centre is in its "box" (and in front of "min_z"), except the body (the largest piece).
func _pick_islands(src_meshes: Array[MeshInstance3D], src: Node3D, specs: Dictionary, parts: Dictionary) -> int:
	var pieces: Array = []   # {"tris": [[m, s, t, centre]], "area", "box"}
	for m in src_meshes.size():
		var mi := src_meshes[m]
		var xf := _to_root(mi, src)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var v := PackedVector3Array()
			v.resize(raw.size())
			for i in raw.size():
				v[i] = xf * raw[i]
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
				var centre := (v[idx[f * 3]] + v[idx[f * 3 + 1]] + v[idx[f * 3 + 2]]) / 3.0
				if not groups.has(r):
					groups[r] = {"tris": [], "area": 0.0, "box": AABB(centre, Vector3.ZERO)}
				var g: Dictionary = groups[r]
				(g["tris"] as Array).append([m, s, f, centre])
				g["area"] = float(g["area"]) + fa[f]
				for k in 3:
					g["box"] = (g["box"] as AABB).expand(v[idx[f * 3 + k]])
			pieces.append_array(groups.values())
	var body: Dictionary = pieces[0]
	for g in pieces:
		if float(g["area"]) > float(body["area"]):
			body = g
	var labelled := 0
	for name in specs:
		var ps: Dictionary = specs[name]
		var r: Array = ps["box"]
		var min_z := float(ps.get("min_z", -INF))
		var count := 0
		for g in pieces:
			if g == body:
				continue
			var c := (g["box"] as AABB).get_center()
			if c.x >= float(r[0]) and c.x <= float(r[2]) and c.y >= float(r[1]) and c.y <= float(r[3]) and c.z >= min_z:
				(parts[name] as Array).append_array(g["tris"])
				labelled += (g["tris"] as Array).size()
				count += 1
		print("articulate: %-11s %d piece(s)" % [name, count])
	return labelled


func _keep(tris: Array, mode: String) -> Array:
	if mode.contains("+"):
		for m in mode.split("+"):
			tris = _keep(tris, m)
		return tris
	if mode == "" or tris.is_empty():
		return tris
	var box := AABB(tris[0][3], Vector3.ZERO)
	for t in tris:
		box = box.expand(t[3])
	if mode.begins_with("not_box("):
		# not_box(x0,y0,x1,y1): all but that front rectangle (the rest goes to another part that
		# takes it with box(), e.g. a cable hanging off one arm link along the next one).
		var nr := mode.trim_prefix("not_box(").trim_suffix(")").split_floats(",")
		return tris.filter(func(t: Array) -> bool:
			return not (t[3].x >= nr[0] and t[3].x <= nr[2] and t[3].y >= nr[1] and t[3].y <= nr[3]))
	if mode.begins_with("box("):
		# box(x0,y0,x1,y1): only triangles centred in that front rectangle (model space), e.g. a
		# door's leaves when the split merged them with their frame.
		var r := mode.trim_prefix("box(").trim_suffix(")").split_floats(",")
		return tris.filter(func(t: Array) -> bool:
			return t[3].x >= r[0] and t[3].x <= r[2] and t[3].y >= r[1] and t[3].y <= r[3])
	if mode.begins_with("rrect("):
		# rrect(x0,y0,x1,y1,r): triangles centred inside that rounded rectangle (front view, any
		# depth): a door leaf cut from its frame along a clean outline instead of Meshy's ragged one.
		var rr := mode.trim_prefix("rrect(").trim_suffix(")").split_floats(",")
		return tris.filter(func(t: Array) -> bool: return _in_rrect(Vector2(t[3].x, t[3].y), rr))
	if mode.begins_with("zmax(") or mode.begins_with("zmin("):
		# One side of the model only (a tram's door on its -z flank, not the one opposite).
		var v := float(mode.substr(5).trim_suffix(")"))
		var below := mode.begins_with("zmax")
		return tris.filter(func(t: Array) -> bool: return (t[3].z <= v) if below else (t[3].z >= v))
	if mode == "left" or mode == "right":
		var mid := box.get_center().x
		return tris.filter(func(t: Array) -> bool: return (t[3].x < mid) == (mode == "left"))
	if mode == "proud":
		# A toggle's handle stands well off its plate: keep what is above 40% of the part's depth.
		var cut_z := box.position.z + box.size.z * 0.4
		return tris.filter(func(t: Array) -> bool: return t[3].z >= cut_z)
	if mode == "narrow_top":
		# Widths by height slice; the handle is where the part is narrower than 45% of its widest.
		var slices := 24
		var lo: Array = []
		var hi: Array = []
		for i in slices:
			lo.append(INF)
			hi.append(-INF)
		for t in tris:
			var i := clampi(int((t[3].y - box.position.y) / box.size.y * slices), 0, slices - 1)
			lo[i] = minf(lo[i], t[3].x)
			hi[i] = maxf(hi[i], t[3].x)
		var widest := 0.0
		for i in slices:
			widest = maxf(widest, hi[i] - lo[i])
		var cut := box.end.y
		for i in range(slices - 1, -1, -1):
			if hi[i] - lo[i] > widest * 0.45:
				cut = box.position.y + box.size.y * (i + 1) / float(slices)
				break
		return tris.filter(func(t: Array) -> bool: return t[3].y >= cut)
	return tris


func _joint(tris: Array, kind: String, src_meshes: Array[MeshInstance3D], src: Node3D) -> Dictionary:
	var box := AABB(tris[0][3], Vector3.ZERO)
	var sum := Vector3.ZERO
	for t in tris:
		box = box.expand(t[3])
		sum += t[3]
	var centre: Vector3 = sum / tris.size()
	match kind:
		"hinge_x":
			# The base: the part's lowest-z (deepest, against the panel) points, centred.
			var deep := box.position.z + box.size.z * 0.25
			var base := Vector3.ZERO
			var n := 0
			for t in tris:
				if t[3].z <= deep:
					base += t[3]
					n += 1
			base = base / n if n > 0 else centre
			return {"pivot": Vector3(box.get_center().x, base.y, base.z), "axis": Vector3.RIGHT}
		"slide_x":
			return {"pivot": box.get_center(), "axis": Vector3.RIGHT}
		"slide_z":   # a drawer pulled out towards the front
			return {"pivot": box.get_center(), "axis": Vector3.BACK}
		"hinge_y_left":
			return {"pivot": Vector3(box.position.x, box.get_center().y, box.get_center().z), "axis": Vector3.UP}
		"hinge_y_right":
			return {"pivot": Vector3(box.end.x, box.get_center().y, box.get_center().z), "axis": Vector3.UP}
		"spin":
			# Facing direction: area-weighted normal of the part's front-facing triangles.
			var normal := Vector3.ZERO
			for t in tris:
				var tri := _tri_world(src_meshes, src, t)
				var nrm: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
				if nrm.z > 0.0:
					normal += nrm
			normal = normal.normalized() if normal.length() > 0.0 else Vector3.BACK
			return {"pivot": Vector3(box.get_center().x, box.get_center().y, centre.z), "axis": normal}
	return {"pivot": centre, "axis": Vector3.UP}


# ---------------------------------------------------------------- meshes

func _build_mesh(src_meshes: Array[MeshInstance3D], src: Node3D, take: Callable, to_local: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for m in src_meshes.size():
		var mi := src_meshes[m]
		var xf := to_local * _to_root(mi, src)
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in idx.size() / 3:
				if take.call(m, s, t):
					keep.append(idx[t * 3])
					keep.append(idx[t * 3 + 1])
					keep.append(idx[t * 3 + 2])
			if keep.is_empty():
				continue
			# Only the vertices these triangles use (a part must not carry the whole model: its
			# bounds and its vertex cost would be the whole model's).
			var remap := {}
			var order := PackedInt32Array()
			for i in keep.size():
				if not remap.has(keep[i]):
					remap[keep[i]] = order.size()
					order.append(keep[i])
				keep[i] = remap[keep[i]]
			arrays = _compact(arrays, order)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var moved := PackedVector3Array()
			moved.resize(verts.size())
			for i in verts.size():
				moved[i] = xf * verts[i]
			arrays[Mesh.ARRAY_VERTEX] = moved
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var basis := xf.basis.inverse().transposed()
				for i in nrm.size():
					nrm[i] = (basis * nrm[i]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = nrm
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var tan: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for i in tan.size() / 4:
					var v := (xf.basis * Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])).normalized()
					tan[i * 4] = v.x
					tan[i * 4 + 1] = v.y
					tan[i * 4 + 2] = v.z
				arrays[Mesh.ARRAY_TANGENT] = tan
			arrays[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, mi.get_active_material(s))
	return out


## The surface arrays restricted to the vertices in `order` (in that order).
func _compact(arrays: Array, order: PackedInt32Array) -> Array:
	var out := arrays.duplicate()
	for slot in out.size():
		var a = out[slot]
		if a == null or slot == Mesh.ARRAY_INDEX:
			continue
		var per := 1
		if slot == Mesh.ARRAY_TANGENT or ((slot == Mesh.ARRAY_BONES or slot == Mesh.ARRAY_WEIGHTS) and a.size() > 0):
			per = 4
		if a is PackedVector3Array:
			var n := PackedVector3Array()
			for i in order:
				n.append(a[i])
			out[slot] = n
		elif a is PackedVector2Array:
			var n := PackedVector2Array()
			for i in order:
				n.append(a[i])
			out[slot] = n
		elif a is PackedColorArray:
			var n := PackedColorArray()
			for i in order:
				n.append(a[i])
			out[slot] = n
		elif a is PackedFloat32Array:
			var n := PackedFloat32Array()
			for i in order:
				for k in per:
					n.append(a[i * per + k])
			out[slot] = n
		elif a is PackedInt32Array:
			var n := PackedInt32Array()
			for i in order:
				for k in per:
					n.append(a[i * per + k])
			out[slot] = n
	return out


## The split's own faces that are not on the original surface (more than 2 mm from it), and only
## where a moving part sits (its box grown by 1 cm): the cut faces that close the body there.
func _cut_faces(split_meshes: Array[MeshInstance3D], split: Node3D, src_meshes: Array[MeshInstance3D], src: Node3D, want: Dictionary) -> ArrayMesh:
	var zones: Array[AABB] = []
	for k in want:
		var xf := _to_root(split_meshes[k], split)
		zones.append((xf * split_meshes[k].get_aabb()).abs().grow(0.01))
	var orig := {}
	for m in src_meshes.size():
		var xf := _to_root(src_meshes[m], src)
		for tri in _triangles(src_meshes[m].mesh):
			var a: Vector3 = xf * tri[0]
			var b: Vector3 = xf * tri[1]
			var c: Vector3 = xf * tri[2]
			var inside := false
			var tri_box := AABB(a, Vector3.ZERO).expand(b).expand(c)
			for z in zones:
				if z.intersects(tri_box.grow(0.003)):
					inside = true
					break
			if not inside:
				continue
			# Sample the triangle densely (about every 3 mm), not just its corners.
			var n := clampi(int(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.003), 1, 40)
			for i in n + 1:
				for j in n + 1 - i:
					var u := float(i) / n
					var v := float(j) / n
					_hash_add(orig, a + (b - a) * u + (c - a) * v, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for k in split_meshes.size():
		if want.has(k):
			continue   # only the body's cut faces (the parts keep their textured underside)
		var xf := _to_root(split_meshes[k], split)
		for tri in _triangles(split_meshes[k].mesh):
			var a: Vector3 = xf * tri[0]
			var b: Vector3 = xf * tri[1]
			var c: Vector3 = xf * tri[2]
			var centre := (a + b + c) / 3.0
			var near_part := false
			for z in zones:
				if z.has_point(centre):
					near_part = true
					break
			if near_part and _nearest_dist(orig, centre) > 0.002:
				st.add_vertex(a)
				st.add_vertex(b)
				st.add_vertex(c)
				count += 1
	print("articulate:   cut faces kept: %d" % count)
	if count == 0:
		return null
	st.generate_normals()
	return st.commit()


func _in_rrect(p: Vector2, r: PackedFloat64Array) -> bool:
	if p.x < r[0] or p.x > r[2] or p.y < r[1] or p.y > r[3]:
		return false
	var cx := clampf(p.x, r[0] + r[4], r[2] - r[4])
	var cy := clampf(p.y, r[1] + r[4], r[3] - r[4])
	return p.distance_to(Vector2(cx, cy)) <= r[4]


## The outline of a rounded rectangle, counter-clockwise, with its outward normals.
func _rrect_outline(r: Array, steps: int = 8) -> Array:
	var pts: Array = []
	var x0 := float(r[0])
	var y0 := float(r[1])
	var x1 := float(r[2])
	var y1 := float(r[3])
	var rad := float(r[4])
	var corners := [Vector2(x1 - rad, y0 + rad), Vector2(x1 - rad, y1 - rad), Vector2(x0 + rad, y1 - rad), Vector2(x0 + rad, y0 + rad)]
	for c in 4:
		for i in steps + 1:
			var a := (float(c) * 0.5 + 0.5 * float(i) / float(steps) - 0.5) * PI
			var n := Vector2(cos(a), sin(a))
			pts.append([corners[c] + n * rad, n])
	return pts


func _tube_mesh(rr: Array, z: Array, inward: bool, offset: Vector3) -> ArrayMesh:
	var outline := _rrect_outline(rr)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sign := -1.0 if inward else 1.0
	for i in outline.size():
		var a: Array = outline[i]
		var b: Array = outline[(i + 1) % outline.size()]
		var va := Vector3(a[0].x, a[0].y, float(z[0])) + offset
		var vb := Vector3(b[0].x, b[0].y, float(z[0])) + offset
		var wa := Vector3(a[0].x, a[0].y, float(z[1])) + offset
		var wb := Vector3(b[0].x, b[0].y, float(z[1])) + offset
		var na := Vector3(a[1].x, a[1].y, 0.0) * sign
		var nb := Vector3(b[1].x, b[1].y, 0.0) * sign
		for tri in [[va, wb, vb, na, nb, nb], [va, wa, wb, na, na, nb]]:
			for k in 3:
				st.set_normal(tri[3 + k])
				st.add_vertex(tri[k])
	return st.commit()


func _band_mesh(outer: Array, inner: Array, z: float, facing: float, offset: Vector3) -> ArrayMesh:
	var a := _rrect_outline(outer)
	var b := _rrect_outline(inner)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(0, 0, facing))
	for i in a.size():
		var j := (i + 1) % a.size()
		var o0 := Vector3(a[i][0].x, a[i][0].y, z) + offset
		var o1 := Vector3(a[j][0].x, a[j][0].y, z) + offset
		var i0 := Vector3(b[i][0].x, b[i][0].y, z) + offset
		var i1 := Vector3(b[j][0].x, b[j][0].y, z) + offset
		# (the outline runs counter-clockwise seen from +z; Godot's front face is clockwise)
		var quad := [o0, i1, o1, o0, i0, i1] if facing > 0.0 else [o0, o1, i1, o0, i1, i0]
		for v in quad:
			st.add_vertex(v)
	return st.commit()


func _body_tone(src_meshes: Array[MeshInstance3D]) -> Color:
	var mat := src_meshes[0].get_active_material(0) as BaseMaterial3D
	if mat and mat.albedo_texture:
		var img := mat.albedo_texture.get_image()
		if img:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			return img.get_pixel(0, 0) * 0.6
	return Color(0.25, 0.25, 0.24)


# ---------------------------------------------------------------- helpers

func _load_raw(res_path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path("res://" + res_path), state)
	return doc.generate_scene(state) as Node3D


## Transform from a mesh to its scene root's space (the root's own transform excluded).
func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n is Node3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _model_xf(node: Node3D, root: Node3D) -> Transform3D:
	return Transform3D.IDENTITY if node == root else _to_root(node, root)


func _triangles(mesh: Mesh) -> Array:
	var out: Array = []
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx == null:
			for t in v.size() / 3:
				out.append([v[t * 3], v[t * 3 + 1], v[t * 3 + 2]])
		else:
			var ix: PackedInt32Array = idx
			for t in ix.size() / 3:
				out.append([v[ix[t * 3]], v[ix[t * 3 + 1]], v[ix[t * 3 + 2]]])
	return out


func _tri_world(src_meshes: Array[MeshInstance3D], src: Node3D, t: Array) -> Array:
	var mi := src_meshes[t[0]]
	var arrays := mi.mesh.surface_get_arrays(t[1])
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var xf := _to_root(mi, src)
	var i: int = t[2]
	return [xf * v[ix[i * 3]], xf * v[ix[i * 3 + 1]], xf * v[ix[i * 3 + 2]]]


func _hash_add(grid: Dictionary, p: Vector3, label: int) -> void:
	var key := Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))
	if not grid.has(key):
		grid[key] = []
	(grid[key] as Array).append([p, label])


func _nearest(grid: Dictionary, p: Vector3) -> int:
	var best := -1
	var best_d := INF
	var key := Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))
	for r in 4:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if maxi(absi(dx), maxi(absi(dy), absi(dz))) != r:
						continue
					for e in grid.get(key + Vector3i(dx, dy, dz), []):
						var d := (e[0] as Vector3).distance_squared_to(p)
						if d < best_d:
							best_d = d
							best = e[1]
		if best >= 0 and sqrt(best_d) < r * CELL:
			break
	return best


func _nearest_dist(grid: Dictionary, p: Vector3) -> float:
	var best_d := INF
	var key := Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				for e in grid.get(key + Vector3i(dx, dy, dz), []):
					best_d = minf(best_d, (e[0] as Vector3).distance_squared_to(p))
	return sqrt(best_d)
