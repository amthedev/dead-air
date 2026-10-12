class_name MeshFixes
## Repairs common problems in AI-generated meshes. Shared by the import script and dev tools.


## Meshy untextured outputs (e.g. meshy-t2 previews) ship without vertex normals, which renders
## them flat and blown out. Regenerates smooth normals on every surface that lacks them.
## Returns how many surfaces were fixed.
static func ensure_normals(root: Node) -> int:
	var fixed := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null:
			continue
		var rebuilt := ArrayMesh.new()
		var changed := false
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var normals = arrays[Mesh.ARRAY_NORMAL]
			var st := SurfaceTool.new()
			st.create_from(mesh, s)
			if normals == null or normals.is_empty():
				st.generate_normals()
				changed = true
				fixed += 1
			st.set_material(mesh.surface_get_material(s))
			st.commit(rebuilt)
			rebuilt.surface_set_name(s, mesh.surface_get_name(s))
		if changed:
			instance.mesh = rebuilt
	return fixed


## Meshy's PBR maps often make painted surfaces read as bare chrome. Godot multiplies the texture
## channels by the scalar values, so "metallic" and "roughness" below 1.0 scale the maps down.
## Keys: metallic, roughness, specular, normal_scale (floats). "scale" is applied by the import
## script to the scene root. Returns how many materials were changed.
static func apply_material_fixes(root: Node, fixes: Dictionary) -> int:
	var changed := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			if fixes.has("metallic"):
				mat.metallic = float(fixes["metallic"])
			if fixes.has("roughness"):
				mat.roughness = float(fixes["roughness"])
			if fixes.has("normal_scale"):
				mat.normal_scale = float(fixes["normal_scale"])
			if fixes.has("specular"):
				mat.metallic_specular = float(fixes["specular"])
			changed += 1
	return changed


## Meshy's hard-surface models come out "crumpled" (Allan: "itens todo enrugados"): the colour
## texture is clean, but the mesh is decimated into long thin triangles that fan out from bevels
## across flat panels, every vertex has one smooth normal, and each sliver drags a bevel's tilt
## across the flat face as a crease. Normals only (positions and UVs stay, so fitted overlays stay
## put):
##   1. bilateral filter: each triangle's normal becomes the area-weighted mean of the triangles
##      around it that face within `edge_deg` of it, `rounds` times (the slight dents go; a real
##      edge is steeper than that and stays);
##   2. auto-smooth by angle: every triangle corner takes the mean of the filtered normals around
##      that point that face within `edge_deg` of its own triangle, and vertices are split where
##      corners disagree, so a flat panel is shaded flat right up to the bevel.
## Returns how many surfaces were smoothed.
static func smooth_crumples(root: Node, rounds: int = 4, edge_deg: float = 30.0) -> int:
	var done := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null:
			continue
		var rebuilt := ArrayMesh.new()
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var prim := mesh.surface_get_primitive_type(s)
			if prim == Mesh.PRIMITIVE_TRIANGLES:
				arrays = _smooth_surface(arrays, rounds, edge_deg)
				done += 1
			rebuilt.add_surface_from_arrays(prim, arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mesh.surface_get_material(s))
			rebuilt.surface_set_name(rebuilt.get_surface_count() - 1, mesh.surface_get_name(s))
		instance.mesh = rebuilt
	return done


static func _smooth_surface(arrays: Array, rounds: int, edge_deg: float) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_NORMAL] == null or (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() != v.size():
		return arrays
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(v.size())
		for i in v.size():
			idx[i] = i
	var topo := _topology(v, idx)
	var weld: PackedInt32Array = topo[0]
	var around: Array = topo[1]          # welded vertex -> PackedInt32Array of faces
	var fa: PackedFloat32Array = topo[3]  # face areas
	var faces := idx.size() / 3
	var cos_edge := cos(deg_to_rad(edge_deg))
	var cur: PackedVector3Array = topo[2]
	for r in rounds:
		var next := PackedVector3Array()
		next.resize(faces)
		for f in faces:
			var nf := cur[f]
			if fa[f] <= 0.0:
				next[f] = nf
				continue
			var acc := Vector3.ZERO
			for c in 3:
				var ring: PackedInt32Array = around[weld[idx[f * 3 + c]]]
				for g in ring:
					var ng := cur[g]
					if nf.dot(ng) >= cos_edge:
						acc += ng * fa[g]
			next[f] = acc.normalized() if acc.length_squared() > 1e-20 else nf
		cur = next
	# Corner normals; a vertex is copied once per distinct corner normal.
	var old_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var source := PackedInt32Array()     # new vertex -> old vertex
	var normals := PackedVector3Array()  # new vertex normals
	var keyed := {}
	var new_idx := PackedInt32Array()
	new_idx.resize(idx.size())
	for f in faces:
		var nf := cur[f]
		for k in 3:
			var i := idx[f * 3 + k]
			var acc := Vector3.ZERO
			if nf != Vector3.ZERO:
				var ring: PackedInt32Array = around[weld[i]]
				for g in ring:
					if nf.dot(cur[g]) >= cos_edge:
						acc += cur[g] * fa[g]
			var nn := acc.normalized() if acc.length_squared() > 1e-20 else old_n[i]
			var key := "%d|%d|%d|%d" % [i, roundi(nn.x * 60.0), roundi(nn.y * 60.0), roundi(nn.z * 60.0)]
			if not keyed.has(key):
				keyed[key] = source.size()
				source.append(i)
				normals.append(nn)
			new_idx[f * 3 + k] = keyed[key]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = new_idx
	out[Mesh.ARRAY_NORMAL] = normals
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arrays[slot] != null:
			out[slot] = _gather(arrays[slot], source, v.size())
	# Tangents follow the new normals (Gram-Schmidt, handedness kept).
	if out[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = out[Mesh.ARRAY_TANGENT]
		for i in normals.size():
			var tv := Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])
			tv -= normals[i] * normals[i].dot(tv)
			if tv.length_squared() < 1e-12:
				tv = normals[i].cross(Vector3.UP if absf(normals[i].y) < 0.9 else Vector3.RIGHT)
			tv = tv.normalized()
			t[i * 4] = tv.x
			t[i * 4 + 1] = tv.y
			t[i * 4 + 2] = tv.z
		out[Mesh.ARRAY_TANGENT] = t
	return out


## Per-vertex array reordered by `source` (new vertex -> old vertex), whatever its stride.
static func _gather(data: Variant, source: PackedInt32Array, count: int) -> Variant:
	if data is PackedVector3Array:
		var a: PackedVector3Array = data
		var o := PackedVector3Array()
		o.resize(source.size())
		for i in source.size():
			o[i] = a[source[i]]
		return o
	if data is PackedVector2Array:
		var a: PackedVector2Array = data
		var o := PackedVector2Array()
		o.resize(source.size())
		for i in source.size():
			o[i] = a[source[i]]
		return o
	if data is PackedColorArray:
		var a: PackedColorArray = data
		var o := PackedColorArray()
		o.resize(source.size())
		for i in source.size():
			o[i] = a[source[i]]
		return o
	if data is PackedFloat32Array:
		var a: PackedFloat32Array = data
		var stride := a.size() / count
		var o := PackedFloat32Array()
		o.resize(source.size() * stride)
		for i in source.size():
			for k in stride:
				o[i * stride + k] = a[source[i] * stride + k]
		return o
	if data is PackedInt32Array:
		var a: PackedInt32Array = data
		var stride := a.size() / count
		var o := PackedInt32Array()
		o.resize(source.size() * stride)
		for i in source.size():
			for k in stride:
				o[i * stride + k] = a[source[i] * stride + k]
		return o
	return data


## Shared positions (vertices split at UV seams are one point), the triangles around each point,
## and every triangle's normal and area.
static func _topology(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var weld := PackedInt32Array()
	weld.resize(v.size())
	var ids := {}
	for i in v.size():
		var p := v[i]
		var key := Vector3i(roundi(p.x * 100000.0), roundi(p.y * 100000.0), roundi(p.z * 100000.0))
		if not ids.has(key):
			ids[key] = ids.size()
		weld[i] = ids[key]
	var around: Array = []
	around.resize(ids.size())
	for k in ids.size():
		around[k] = PackedInt32Array()
	var faces := idx.size() / 3
	var fn := PackedVector3Array()
	fn.resize(faces)
	var fa := PackedFloat32Array()
	fa.resize(faces)
	for f in faces:
		var a := v[idx[f * 3]]
		var b := v[idx[f * 3 + 1]]
		var c := v[idx[f * 3 + 2]]
		# Godot's front faces wind clockwise: (c - a) × (b - a) points out.
		var cr := (c - a).cross(b - a)
		fa[f] = cr.length() * 0.5
		fn[f] = cr.normalized() if fa[f] > 0.0 else Vector3.ZERO
		for k in 3:
			var w := weld[idx[f * 3 + k]]
			var ring: PackedInt32Array = around[w]
			ring.append(f)
			around[w] = ring
	return [weld, around, fn, fa]


## How crumpled a model looks: the area-weighted mean spread (degrees) between the three vertex
## normals of each triangle, over triangles that should look flat-ish (spread under 40°; above
## that it is a real bevel or curve). A clean flat panel is near 0; Meshy's crumples give 4–10.
static func crumple_index(root: Node) -> float:
	var total := 0.0
	var weight := 0.0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_NORMAL] == null:
				continue
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := idx.size() / 3 if not idx.is_empty() else v.size() / 3
			for f in count:
				var i0 := idx[f * 3] if not idx.is_empty() else f * 3
				var i1 := idx[f * 3 + 1] if not idx.is_empty() else f * 3 + 1
				var i2 := idx[f * 3 + 2] if not idx.is_empty() else f * 3 + 2
				var spread := rad_to_deg(maxf(n[i0].angle_to(n[i1]), maxf(n[i1].angle_to(n[i2]), n[i0].angle_to(n[i2]))))
				if spread >= 40.0:
					continue
				var area := (v[i2] - v[i0]).cross(v[i1] - v[i0]).length() * 0.5
				total += spread * area
				weight += area
	return total / weight if weight > 0.0 else 0.0


## Removes loose bits: connected pieces (triangles sharing a point) whose area is under `fraction`
## of the whole model's (Meshy turns thin hanging things, like a curl of paper, into floating
## flakes). Returns how many triangles were dropped.
static func drop_islands(root: Node, fraction: float) -> int:
	var dropped := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null:
			continue
		var rebuilt := ArrayMesh.new()
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			if mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES and arrays[Mesh.ARRAY_INDEX] != null:
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var topo := _topology(v, idx)
				var weld: PackedInt32Array = topo[0]
				var fa: PackedFloat32Array = topo[3]
				# Union-find over welded points.
				var parent := PackedInt32Array()
				var points := 0
				for w in weld:
					points = maxi(points, w + 1)
				parent.resize(points)
				for i in points:
					parent[i] = i
				var find := func(x: int) -> int:
					while parent[x] != x:
						parent[x] = parent[parent[x]]
						x = parent[x]
					return x
				var faces := idx.size() / 3
				for f in faces:
					var a: int = find.call(weld[idx[f * 3]])
					for k in [1, 2]:
						var b: int = find.call(weld[idx[f * 3 + k]])
						if a != b:
							parent[b] = a
				var area := {}
				var total := 0.0
				for f in faces:
					var r: int = find.call(weld[idx[f * 3]])
					area[r] = float(area.get(r, 0.0)) + fa[f]
					total += fa[f]
				var keep := PackedInt32Array()
				for f in faces:
					if float(area[find.call(weld[idx[f * 3]])]) >= total * fraction:
						keep.append(idx[f * 3])
						keep.append(idx[f * 3 + 1])
						keep.append(idx[f * 3 + 2])
					else:
						dropped += 1
				arrays[Mesh.ARRAY_INDEX] = keep
			rebuilt.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays)
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, mesh.surface_get_material(s))
			rebuilt.surface_set_name(rebuilt.get_surface_count() - 1, mesh.surface_get_name(s))
		instance.mesh = rebuilt
	return dropped
