extends Node3D
## Precision fitting for the live parts laid over console models (Allan: "the things you laid over
## the machines are badly placed: they must sit snug, fitted as well as possible").
##
##   $GODOT --path . res://dev/fit_overlays.tscn [-- --only=<model file stem>]
## (a small always-on-top window shows for about a minute; that is expected)
##
## For every model in data/console_overlays.json:
##   1. renders it straight from the front, orthographic and unlit (albedo only), at high resolution;
##   2. from each seed, finds the printed part by colour (ivory meter face, amber lamp, white dial
##      ring), bridging thin printed lines, and takes its exact outline;
##   3. casts rays at every matched pixel onto the real mesh, fits the face plane (least squares)
##      and measures the outline in that plane (true size, even on a tilted panel);
##   4. writes data/console_fits.json: centre, plane axes, size, and the height above the plane that
##      clears the highest bump of the face by 0.6 mm;
##   5. verifies each fit by casting rays from the overlay back onto the mesh: the largest gap
##      (mm) and whether the mesh pokes through it anywhere. Prints one line per part.
## Writes dev/out/fit_<model>.png with every found outline drawn on the front view.

const PX := 2048
const CLEARANCE := 0.0008
const RELIEF_COLS := 33
const RELIEF_ROWS := 25

var _specs: Dictionary = {}
var _fits: Dictionary = {}
var _only: String = ""


func _ready() -> void:
	# A small window kept on top: the measuring renders happen off-screen, but macOS stops drawing
	# a window that is covered (a full run then takes 15 min instead of about one).
	get_window().size = Vector2i(320, 180)
	get_window().always_on_top = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	_specs = JSON.parse_string(FileAccess.get_file_as_string("res://data/console_overlays.json"))
	if FileAccess.file_exists("res://data/console_fits.json"):
		_fits = JSON.parse_string(FileAccess.get_file_as_string("res://data/console_fits.json"))
	var worst := 0.0
	var pokes := 0
	for path in _specs:
		if path.begins_with("_") or (_only != "" and not str(path).contains(_only)):
			continue
		var result := await _fit_model(str(path), _specs[path])
		worst = maxf(worst, result[0])
		pokes += int(result[1])
	var f := FileAccess.open("res://data/console_fits.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_fits, "\t", true))
	f.close()
	print("fit_overlays: done. worst p95 gap %.1f mm, parts to check: %d" % [worst * 1000.0, pokes])
	get_tree().quit()


func _fit_model(path: String, parts: Dictionary) -> Array:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	var box := _bounds(model)
	# 1. Unlit front render.
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var copy := (load(path) as PackedScene).instantiate() as Node3D
	vp.add_child(copy)
	_unlit(copy)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.0, 0.0, 1.0)   # pure blue never matches a part
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	vp.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var span := maxf(box.size.x, box.size.y) * 1.04
	cam.size = span
	var centre := box.get_center()
	cam.position = Vector3(centre.x, centre.y, box.end.z + 2.0)
	cam.near = 0.05
	cam.far = box.size.z + 4.0
	vp.add_child(cam)
	cam.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var m_per_px := span / PX
	# Physics copy for rays (the model as instantiated, in this node's world).
	var bodies := _colliders(model)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var sheet := img.duplicate() as Image
	var worst := 0.0
	var pokes := 0
	var out: Dictionary = _fits.get(path, {})
	for name in parts:
		var spec: Dictionary = parts[name]
		var to_px := func(x: float, y: float) -> Vector2i:
			return Vector2i(int(PX * 0.5 + (x - centre.x) / m_per_px), int(PX * 0.5 - (y - centre.y) / m_per_px))
		var to_m := func(p: Vector2i) -> Vector2:
			return Vector2(centre.x + (p.x - PX * 0.5) * m_per_px, centre.y - (p.y - PX * 0.5) * m_per_px)
		var seed: Vector2i = to_px.call(float(spec["seed"][0]), float(spec["seed"][1]))
		var hint := Vector2(spec["hint"][0], spec["hint"][1])
		var half := Vector2i(int(hint.x / m_per_px), int(hint.y / m_per_px))   # search window: twice the hint
		var pixels: Array[Vector2i] = []
		var corner_px := 0.0
		if str(spec["kind"]) == "surface":
			for dy in range(-int(half.y * 0.5), int(half.y * 0.5) + 1, 2):
				for dx in range(-int(half.x * 0.5), int(half.x * 0.5) + 1, 2):
					pixels.append(seed + Vector2i(dx, dy))
		elif str(spec["kind"]) == "glass":
			# Meshy T2 models come in loose pieces: the screen glass is a piece of its own, so it
			# is found as the piece nearest the seed, about the size of the hint (a flat glass gives
			# the depth search below nothing to follow).
			var res := _region_island(model, Vector2(spec["seed"][0], spec["seed"][1]), hint, to_px, m_per_px)
			pixels = res[0]
			corner_px = res[1]
		elif str(spec["kind"]) == "screen":
			# CRT glass has no fixed colour (grey, green, black, printed text): it is found by
			# depth instead. The glass is smooth; the bezel around it rises like a wall.
			var res := _region_depth(space, bodies, seed, Vector2i(int(hint.x * 0.65 / m_per_px), int(hint.y * 0.65 / m_per_px)), m_per_px, to_m, box)
			pixels = res[0]
			corner_px = res[1]
		else:
			pixels = _region(img, seed, half, str(spec["kind"]))
		if pixels.size() < 12:
			print("fit: %s %s  NOT FOUND near seed %s" % [path.get_file(), name, spec["seed"]])
			continue
		# 3. Rays onto the mesh at the matched pixels -> surface points.
		var pts: Array[Vector3] = []
		var step := maxi(1, pixels.size() / 900)
		for k in range(0, pixels.size(), step):
			var m: Vector2 = to_m.call(pixels[k])
			var hit := _ray(space, Vector3(m.x, m.y, box.end.z + 1.0), Vector3(m.x, m.y, box.position.z - 1.0), bodies)
			if not hit.is_empty():
				pts.append(hit["position"])
		if pts.size() < 8:
			print("fit: %s %s  rays missed the mesh" % [path.get_file(), name])
			continue
		var all_pts := pts.duplicate()
		var plane := _fit_plane(pts)
		if str(spec["kind"]) == "lamp":
			# A lamp is a dome: the plane is the panel around it, not the dome itself.
			var ring: Array[Vector3] = []
			var lo_px := Vector2i(1 << 20, 1 << 20)
			var hi_px := Vector2i(-1, -1)
			for p in pixels:
				lo_px = Vector2i(mini(lo_px.x, p.x), mini(lo_px.y, p.y))
				hi_px = Vector2i(maxi(hi_px.x, p.x), maxi(hi_px.y, p.y))
			var mid_px := (lo_px + hi_px) / 2
			var rad := maxf(hi_px.x - lo_px.x, hi_px.y - lo_px.y) * 0.5
			for k in 48:
				var a := TAU * k / 48.0
				for f in [1.35, 1.6]:
					var px := mid_px + Vector2i(int(cos(a) * rad * f), int(sin(a) * rad * f))
					var m: Vector2 = to_m.call(px)
					var hit := _ray(space, Vector3(m.x, m.y, box.end.z + 1.0), Vector3(m.x, m.y, box.position.z - 1.0), bodies)
					if not hit.is_empty():
						ring.append(hit["position"])
			if ring.size() >= 12:
				plane = _fit_plane(ring)
				var dome := pts
				pts = []
				for p in dome:
					pts.append(p)
		for round_ in 3 if str(spec["kind"]) != "lamp" else 0:   # drop rays that hit something else in front (a lever, a knob) and refit
			var res: Array[float] = []
			for p in pts:
				res.append(absf((p - (plane[1] as Vector3)).dot(plane[0])))
			var sorted := res.duplicate()
			sorted.sort()
			var cut := maxf(0.002, float(sorted[sorted.size() / 2]) * 3.0)
			var kept: Array[Vector3] = []
			for k in pts.size():
				if res[k] <= cut:
					kept.append(pts[k])
			if kept.size() < 8 or kept.size() == pts.size():
				break
			pts = kept
			plane = _fit_plane(pts)
		var n: Vector3 = plane[0]
		var c: Vector3 = plane[1]
		var u := (Vector3.RIGHT - n * Vector3.RIGHT.dot(n)).normalized()
		var v := n.cross(u).normalized()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var top := -INF
		for p in pts:
			var d := p - c
			lo = Vector2(minf(lo.x, d.dot(u)), minf(lo.y, d.dot(v)))
			hi = Vector2(maxf(hi.x, d.dot(u)), maxf(hi.y, d.dot(v)))
			top = maxf(top, d.dot(n))
		var size := hi - lo
		if str(spec["kind"]) == "surface":
			size = hint
			lo = -hint * 0.5
			hi = hint * 0.5
		if str(spec["kind"]) == "face" and is_equal_approx(hint.x, hint.y) and size.y < size.x:
			# A round dial whose printed hub darkens its lower part: the width and the top edge are
			# reliable, so the circle is the one through them.
			var r := size.x * 0.5
			lo.y = hi.y - 2.0 * r
			size = Vector2(2.0 * r, 2.0 * r)
		var mid := c + u * (lo.x + hi.x) * 0.5 + v * (lo.y + hi.y) * 0.5
		# 4. Relief: how far the real face sits above/below the plane, on a grid over the part, so
		# the overlay can follow a dented Meshy face instead of floating over its highest bump.
		# Which pixels of the front view are the printed part (grown by 2 px for its anti-aliased
		# edge): relief samples there are the face; elsewhere (bezel lip, knob, screws) they are
		# filled in from the face around them, so nothing else lifts the overlay.
		var part_px := {}
		for p in pixels:
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					part_px[p + Vector2i(dx, dy)] = true
		var on_face := func(q: Vector3) -> bool:
			return part_px.has(to_px.call(q.x, q.y))
		var relief: Array = []
		var known: Array = []
		var face_hits := 0
		for gy in RELIEF_ROWS:
			var row: Array = []
			var krow: Array = []
			for gx in RELIEF_COLS:
				var q := mid + u * size.x * (gx / float(RELIEF_COLS - 1) - 0.5) + v * size.y * (gy / float(RELIEF_ROWS - 1) - 0.5)
				var r := 0.0
				var ok := false
				if on_face.call(q):
					# Along the view direction (−Z), like the front view that found the face: a ray
					# along the tilted normal would catch the overhanging bezel lip instead.
					var hit := _ray(space, q + Vector3(0, 0, 0.05), q - Vector3(0, 0, 0.05), bodies)
					if not hit.is_empty():
						r = ((hit["position"] as Vector3) - q).dot(n)
						ok = absf(r) < (0.06 if str(spec["kind"]) in ["screen", "glass"] else 0.006)   # CRT glass bulges by centimetres
						face_hits += 1
				row.append(r if ok else 0.0)
				krow.append(ok)
			relief.append(row)
			known.append(krow)
		if OS.get_cmdline_user_args().has("--debug"):
			var rs: Array[float] = []
			for gy in RELIEF_ROWS:
				for gx in RELIEF_COLS:
					if known[gy][gx]:
						rs.append(float(relief[gy][gx]))
			rs.sort()
			print("debug %s: n=%s c=%s known=%d r[min,med,max]=%s" % [name, n, c, rs.size(), [rs.front() if rs.size() else 0, rs[rs.size() / 2] if rs.size() else 0, rs.back() if rs.size() else 0]])
			var ps: Array[float] = []
			for p in all_pts:
				ps.append(((p as Vector3) - c).dot(n))
			ps.sort()
			print("debug %s: all_pts=%d kept=%d res[min,p10,med,p90,max]=%s" % [name, all_pts.size(), pts.size(), [ps.front(), ps[ps.size() / 10], ps[ps.size() / 2], ps[ps.size() * 9 / 10], ps.back()]])
		_fill_unknown(relief, known)
		for gy in RELIEF_ROWS:
			for gx in RELIEF_COLS:
				relief[gy][gx] = snappedf(float(relief[gy][gx]), 0.0001)
		var highest := 0.0
		for p in pts:
			highest = maxf(highest, (p - c).dot(n))
		# A real needle or hub modelled in front of the face (not just printed) would show through
		# the new face: then the face goes flat just over the tallest thing inside the dial.
		var raised := ""
		if str(spec["kind"]) == "face":
			var face_top := -INF
			for row in relief:
				for h in row:
					face_top = maxf(face_top, float(h))
			var inner_top := -INF
			for gy in 15:
				for gx in 15:
					var fx := gx / 14.0 - 0.5
					var fy := gy / 14.0 - 0.5
					if Vector2(fx, fy).length() > 0.4:
						continue
					var q := mid + u * size.x * fx + v * size.y * fy
					var hit := _ray(space, q + Vector3(0, 0, 0.05), q - Vector3(0, 0, 0.05), bodies)
					if not hit.is_empty():
						var r: float = ((hit["position"] as Vector3) - q).dot(n)
						if r < 0.012:
							inner_top = maxf(inner_top, r)
			if inner_top > face_top + 0.0008:
				raised = " (raised needle: face flat at +%.1f mm)" % (inner_top * 1000.0)
				for gy in RELIEF_ROWS:
					for gx in RELIEF_COLS:
						relief[gy][gx] = snappedf(inner_top, 0.0001)
		var origin := mid
		# 5. Verify between the relief samples (the worst places): the overlay surface there is the
		# bilinear relief + clearance; measure its distance to the real face. Where the face bulges
		# through, raise the clearance by exactly that much and check again. Things standing well
		# above the face (a bezel lip, a knob, a lever) cover the overlay cleanly and are skipped.
		var clearance := CLEARANCE
		var gaps: Array[float] = []
		var poke_frac := 0.0
		for attempt in 2:
			gaps.clear()
			var pokes_h: Array[float] = []
			var samples := 0
			for gy in RELIEF_ROWS * 2 - 1:
				for gx in RELIEF_COLS * 2 - 1:
					var fx := gx / float(RELIEF_COLS * 2 - 2)
					var fy := gy / float(RELIEF_ROWS * 2 - 2)
					var radius := Vector2(fx - 0.5, fy - 0.5).length()
					if str(spec["kind"]) == "lamp":
						continue   # a lamp is a cap over its dome, checked by its own size and top
					if str(spec["kind"]) == "dial" and (radius > 0.47 or radius < 0.33):
						continue   # only the scale ring carries the pointer; the knob stands up in the middle
					if fx < 0.06 or fx > 0.94 or fy < 0.06 or fy > 0.94:
						continue   # the rim tucks under the bezel
					var over := _bilinear(relief, fx, fy) + clearance
					var q := origin + u * size.x * (fx - 0.5) + v * size.y * (fy - 0.5)
					if not on_face.call(q):
						continue   # under the bezel or a knob: hidden, not part of the face
					var hit := _ray(space, q + Vector3(0, 0, 0.05), q - Vector3(0, 0, 0.05), bodies)
					if hit.is_empty():
						continue
					var h: float = ((hit["position"] as Vector3) - q).dot(n) - over
					if h > 0.003:
						continue   # a different part in front (bezel lip, knob, lever) hides the overlay there
					samples += 1
					if h > 0.0002:
						pokes_h.append(h)
					else:
						gaps.append(-h)
			poke_frac = float(pokes_h.size()) / maxf(1.0, samples)
			if pokes_h.is_empty():
				break
			# Lift by what most of the poking points need (a stray screw head may still show), at most 1.5 mm.
			pokes_h.sort()
			clearance = minf(clearance + float(pokes_h[int(pokes_h.size() * 0.9)]) + 0.0002, CLEARANCE + 0.0015)
		gaps.sort()
		var gap: float = gaps.back() if not gaps.is_empty() else 0.0
		var gap95: float = gaps[int(gaps.size() * 0.95)] if not gaps.is_empty() else 0.0
		var poke := poke_frac > 0.03
		worst = maxf(worst, gap95)
		pokes += 1 if poke else 0
		out[name] = {"kind": spec["kind"], "origin": [origin.x, origin.y, origin.z], "x": [u.x, u.y, u.z],
			"y": [v.x, v.y, v.z], "z": [n.x, n.y, n.z], "size": [size.x, size.y], "relief": relief,
			"clearance": snappedf(clearance, 0.0001), "top": snappedf(highest, 0.0001), "points": pts.size(),
			"corner": snappedf(corner_px * m_per_px / maxf(0.001, minf(size.x, size.y)), 0.001)}
		print("fit: %-18s %-10s size %5.1f x %5.1f mm  tilt %4.1f°  clearance %3.1f mm  gap p95 %3.1f / max %3.1f mm  through %2.0f%%  face samples %d  %s%s" % [path.get_file(), name,
			size.x * 1000.0, size.y * 1000.0, rad_to_deg(acos(clampf(n.z, -1.0, 1.0))), clearance * 1000.0, gap95 * 1000.0, gap * 1000.0, poke_frac * 100.0, face_hits, "CHECK" if poke else "ok", raised])
		_outline(sheet, pixels, Color(1, 0, 1))
	_fits[path] = out
	sheet.save_png("res://dev/out/fit_%s.png" % path.get_file().get_basename())
	vp.queue_free()
	model.queue_free()
	await get_tree().process_frame
	return [worst, pokes]


# ---------------------------------------------------------------- finding a printed part

## Pixels of the part around `seed`: the seed colour is taken from the best-matching pixel nearby
## (brightest ivory for a face or ring, most amber for a lamp); every pixel close to it in colour,
## within the window, is a candidate; candidates are dilated by 3 px so thin printed lines (scale
## ticks, needles, lettering) do not cut the part apart, then flood-filled from the seed.
## Pixels covered by the loose piece (connected triangles) whose centre is nearest `seed` (model
## metres, front view) among pieces 0.6–1.5 × the hint in size, and the corner radius in pixels
## (from the area a rounded rectangle loses at its corners: (4 − π) r²).
func _region_island(model: Node3D, seed: Vector2, hint: Vector2, to_px: Callable, m_per_px: float) -> Array:
	var best: Array = []
	var best_d := INF
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var xf := mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var raw: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var v := PackedVector3Array()
			v.resize(raw.size())
			for i in raw.size():
				v[i] = xf * raw[i]
			var topo := MeshFixes._topology(v, idx)
			var weld: PackedInt32Array = topo[0]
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
					groups[r] = []
				(groups[r] as Array).append([v[idx[f * 3]], v[idx[f * 3 + 1]], v[idx[f * 3 + 2]]])
			for r in groups:
				var tris: Array = groups[r]
				var box := AABB(tris[0][0], Vector3.ZERO)
				for t in tris:
					for p in t:
						box = box.expand(p)
				var sz := Vector2(box.size.x, box.size.y)
				if sz.x < hint.x * 0.6 or sz.x > hint.x * 1.5 or sz.y < hint.y * 0.6 or sz.y > hint.y * 1.5:
					continue
				var d := Vector2(box.get_center().x, box.get_center().y).distance_to(seed)
				if d < best_d:
					best_d = d
					best = tris
	var pixels: Array[Vector2i] = []
	if best.is_empty():
		return [pixels, 0.0]
	var seen := {}
	for t in best:
		var a: Vector2i = to_px.call(t[0].x, t[0].y)
		var b: Vector2i = to_px.call(t[1].x, t[1].y)
		var c: Vector2i = to_px.call(t[2].x, t[2].y)
		var lo := Vector2i(mini(a.x, mini(b.x, c.x)), mini(a.y, mini(b.y, c.y)))
		var hi := Vector2i(maxi(a.x, maxi(b.x, c.x)), maxi(a.y, maxi(b.y, c.y)))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var p := Vector2(x, y)
				if Geometry2D.point_is_inside_triangle(p, Vector2(a), Vector2(b), Vector2(c)) and not seen.has(Vector2i(x, y)):
					seen[Vector2i(x, y)] = true
					pixels.append(Vector2i(x, y))
	var lo := pixels[0]
	var hi := pixels[0]
	for p in pixels:
		lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
		hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	var missing := float((hi.x - lo.x + 1) * (hi.y - lo.y + 1) - pixels.size())
	return [pixels, sqrt(maxf(0.0, missing) / (4.0 - PI))]


func _region(img: Image, seed: Vector2i, half: Vector2i, kind: String) -> Array[Vector2i]:
	var x0 := seed.x - half.x
	var y0 := seed.y - half.y
	var w := half.x * 2 + 1
	var h := half.y * 2 + 1
	# A screen's glass has no fixed colour (grey, green, dark): take it from around the seed.
	var glass := Color.BLACK
	if kind == "screen":
		var rs: Array[float] = []
		var gs: Array[float] = []
		var bs: Array[float] = []
		for dy in range(-6, 7):
			for dx in range(-6, 7):
				var c := img.get_pixelv(seed + Vector2i(dx, dy))
				rs.append(c.r)
				gs.append(c.g)
				bs.append(c.b)
		rs.sort()
		gs.sort()
		bs.sort()
		glass = Color(rs[rs.size() / 2], gs[gs.size() / 2], bs[bs.size() / 2])
	var hits := PackedByteArray()
	hits.resize(w * h)
	for y in h:
		for x in w:
			var p := Vector2i(x0 + x, y0 + y)
			if not _inside(img, p):
				continue
			var col := img.get_pixelv(p)
			var ok := false
			if kind == "screen":
				ok = Vector3(col.r - glass.r, col.g - glass.g, col.b - glass.b).length() < 0.16
			else:
				ok = _is_part(col, kind)
			if ok:
				hits[y * w + x] = 1
	# Start from the matching pixel nearest the seed.
	var start := Vector2i(-1, -1)
	var best := INF
	for y in h:
		for x in w:
			if hits[y * w + x] == 1:
				var d := Vector2(x - half.x, y - half.y).length()
				if d < best:
					best = d
					start = Vector2i(x, y)
	if start.x < 0:
		return []
	var grown := hits.duplicate()
	for y in h:
		for x in w:
			if hits[y * w + x] == 1:
				for dy in range(-3, 4):
					for dx in range(-3, 4):
						var xx := x + dx
						var yy := y + dy
						if xx >= 0 and yy >= 0 and xx < w and yy < h:
							grown[yy * w + xx] = 1
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector2i] = [start]
	var out: Array[Vector2i] = []
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var i := p.y * w + p.x
		if seen[i] == 1 or grown[i] == 0:
			continue
		seen[i] = 1
		if hits[i] == 1:
			out.append(p + Vector2i(x0, y0))
		stack.append(p + Vector2i(1, 0))
		stack.append(p + Vector2i(-1, 0))
		stack.append(p + Vector2i(0, 1))
		stack.append(p + Vector2i(0, -1))
	return out


## Colour classes of the printed parts: an ivory/cream meter face (with its red zone), an amber
## lamp. Grey panel metal is neutral (r ≈ b) and the bezels are dark, so neither ever matches.
func _is_part(c: Color, kind: String) -> bool:
	if kind == "lamp":
		return c.r > 0.55 and c.r - c.b > 0.28 and c.g > 0.25
	var ivory := c.get_luminance() > 0.42 and c.r - c.b > 0.05
	var red_mark := c.r > 0.4 and c.r - c.g > 0.22 and c.r - c.b > 0.22
	return ivory or red_mark


## The glass around `seed`: a depth grid (rays straight into the model, one per `cell` pixels)
## grown from the seed across neighbours whose depth step is gentle (< 45°); the bezel's inner wall
## stops it. Returns [pixels, corner radius in pixels (measured along the bounding-box diagonals)].
func _region_depth(space: PhysicsDirectSpaceState3D, bodies: Array[RID], seed: Vector2i, half: Vector2i, m_per_px: float, to_m: Callable, box: AABB) -> Array:
	var cell := maxi(2, int(ceil(0.0018 / m_per_px)))
	var cw := half.x * 2 / cell + 1
	var ch := half.y * 2 / cell + 1
	var depth := PackedFloat32Array()
	depth.resize(cw * ch)
	for j in ch:
		for i in cw:
			var p := seed + Vector2i(i * cell - half.x, j * cell - half.y)
			var m: Vector2 = to_m.call(p)
			var hit := _ray(space, Vector3(m.x, m.y, box.end.z + 1.0), Vector3(m.x, m.y, box.position.z - 1.0), bodies)
			depth[j * cw + i] = (hit["position"] as Vector3).z if not hit.is_empty() else -INF
	# Height over the tangent plane at the centre of the glass: a CRT bulges, so moving outward
	# the height only falls until the glass ends; the bezel lip rises again (on tilted panels too).
	var patch: Array[Vector3] = []
	for j in range(ch / 2 - ch / 8, ch / 2 + ch / 8 + 1):
		for i in range(cw / 2 - cw / 8, cw / 2 + cw / 8 + 1):
			if depth[j * cw + i] != -INF:
				var m: Vector2 = to_m.call(seed + Vector2i(i * cell - half.x, j * cell - half.y))
				patch.append(Vector3(m.x, m.y, depth[j * cw + i]))
	var tangent := _fit_plane(patch) if patch.size() >= 6 else [Vector3.BACK, Vector3.ZERO]
	var height := PackedFloat32Array()
	height.resize(cw * ch)
	for j in ch:
		for i in cw:
			if depth[j * cw + i] == -INF:
				height[j * cw + i] = -INF
				continue
			var m: Vector2 = to_m.call(seed + Vector2i(i * cell - half.x, j * cell - half.y))
			height[j * cw + i] = (Vector3(m.x, m.y, depth[j * cw + i]) - (tangent[1] as Vector3)).dot(tangent[0])
	var rise := 0.0008
	if OS.get_cmdline_user_args().has("--debug"):
		var row := ""
		var col := ""
		for i in range(0, cw, maxi(1, cw / 40)):
			row += "%.1f " % (height[(ch / 2) * cw + i] * 1000.0)
		for j in range(0, ch, maxi(1, ch / 30)):
			col += "%.1f " % (height[j * cw + cw / 2] * 1000.0)
		print("debug height row (mm, step %.1f mm): %s" % [cell * m_per_px * maxi(1, cw / 40) * 1000.0, row])
		print("debug height col (mm, step %.1f mm): %s" % [cell * m_per_px * maxi(1, ch / 30) * 1000.0, col])
	# Walking outward from the centre, the glass never climbs back above the lowest point the walk
	# has reached (a little Meshy noise allowed): the bezel, however gently it rises, is a climb.
	var seen := PackedByteArray()
	seen.resize(cw * ch)
	var path_min := PackedFloat32Array()
	path_min.resize(cw * ch)
	var start := Vector2i(cw / 2, ch / 2)
	var queue: Array[Vector2i] = [start]
	seen[start.y * cw + start.x] = 1
	path_min[start.y * cw + start.x] = height[start.y * cw + start.x]
	var cells: Array[Vector2i] = []
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		cells.append(c)
		var floor_h := path_min[c.y * cw + c.x]
		var hc := height[c.y * cw + c.x]
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x < 0 or nb.y < 0 or nb.x >= cw or nb.y >= ch:
				continue
			var k := nb.y * cw + nb.x
			if seen[k] == 1 or height[k] == -INF:
				continue
			if height[k] <= floor_h + rise and height[k] > hc - cell * m_per_px * 2.5:
				seen[k] = 1
				path_min[k] = minf(floor_h, height[k])
				queue.append(nb)
	var out: Array[Vector2i] = []
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		var base := seed + Vector2i(c.x * cell - half.x, c.y * cell - half.y)
		for dy in cell:
			for dx in cell:
				out.append(base + Vector2i(dx, dy))
	# Corner radius: along each diagonal from a bounding-box corner to the first glass cell,
	# d = r (√2 − 1).
	var radii: Array[float] = []
	for corner in [Vector2i(lo.x, lo.y), Vector2i(hi.x, lo.y), Vector2i(lo.x, hi.y), Vector2i(hi.x, hi.y)]:
		var dir := Vector2i(1 if corner.x == lo.x else -1, 1 if corner.y == lo.y else -1)
		for t in mini(hi.x - lo.x, hi.y - lo.y):
			var q: Vector2i = corner + dir * t
			if seen[q.y * cw + q.x] == 1:
				radii.append(t * sqrt(2.0) / (sqrt(2.0) - 1.0) * cell)
				break
	radii.sort()
	return [out, radii[radii.size() / 2] if not radii.is_empty() else 0.0]


func _inside(img: Image, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height()


func _outline(img: Image, pixels: Array[Vector2i], col: Color) -> void:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for p in pixels:
		lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
		hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	for x in range(lo.x, hi.x + 1):
		for y in [lo.y, hi.y]:
			if _inside(img, Vector2i(x, y)):
				img.set_pixel(x, y, col)
	for y in range(lo.y, hi.y + 1):
		for x in [lo.x, hi.x]:
			if _inside(img, Vector2i(x, y)):
				img.set_pixel(x, y, col)


# ---------------------------------------------------------------- geometry

## Relief samples that missed the face take the mean of their known neighbours, growing inwards
## from the face until the grid is full (or the face's mean if nothing is known).
static func _fill_unknown(relief: Array, known: Array) -> void:
	var rows := relief.size()
	var cols := (relief[0] as Array).size()
	var total := 0.0
	var count := 0
	for gy in rows:
		for gx in cols:
			if known[gy][gx]:
				total += float(relief[gy][gx])
				count += 1
	var mean := total / count if count > 0 else 0.0
	for pass_ in rows + cols:
		var changed := false
		for gy in rows:
			for gx in cols:
				if known[gy][gx]:
					continue
				var sum := 0.0
				var k := 0
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var y: int = gy + d.y
					var x: int = gx + d.x
					if y >= 0 and x >= 0 and y < rows and x < cols and known[y][x]:
						sum += float(relief[y][x])
						k += 1
				if k > 0:
					relief[gy][gx] = sum / k
					known[gy][gx] = true
					changed = true
		if not changed:
			break
	for gy in rows:
		for gx in cols:
			if not known[gy][gx]:
				relief[gy][gx] = mean

## Relief height at (fx, fy) in 0..1 across the part, bilinear between grid samples.
static func _bilinear(relief: Array, fx: float, fy: float) -> float:
	var rows := relief.size()
	var cols := (relief[0] as Array).size()
	var x := clampf(fx, 0.0, 1.0) * (cols - 1)
	var y := clampf(fy, 0.0, 1.0) * (rows - 1)
	var x0 := mini(int(x), cols - 2)
	var y0 := mini(int(y), rows - 2)
	var tx := x - x0
	var ty := y - y0
	var a := lerpf(float(relief[y0][x0]), float(relief[y0][x0 + 1]), tx)
	var b := lerpf(float(relief[y0 + 1][x0]), float(relief[y0 + 1][x0 + 1]), tx)
	return lerpf(a, b, ty)


## Least-squares plane z = a·x + b·y + c through the points; returns [normal (towards +Z), centroid].
## Solved about the centroid in 64-bit floats: a 3×3 solve in raw coordinates (y ≈ 1.1 m, spread
## of a few cm) in Godot's 32-bit Basis put the plane millimetres off the face.
func _fit_plane(pts: Array[Vector3]) -> Array:
	var cx := 0.0
	var cy := 0.0
	var cz := 0.0
	for p in pts:
		cx += p.x
		cy += p.y
		cz += p.z
	var nn := float(pts.size())
	cx /= nn
	cy /= nn
	cz /= nn
	var sxx := 0.0
	var sxy := 0.0
	var syy := 0.0
	var sxz := 0.0
	var syz := 0.0
	for p in pts:
		var x := p.x - cx
		var y := p.y - cy
		var z := p.z - cz
		sxx += x * x
		sxy += x * y
		syy += y * y
		sxz += x * z
		syz += y * z
	var det := sxx * syy - sxy * sxy
	var a := 0.0
	var b := 0.0
	if absf(det) > 1e-18:
		a = (sxz * syy - syz * sxy) / det
		b = (syz * sxx - sxz * sxy) / det
	return [Vector3(-a, -b, 1.0).normalized(), Vector3(cx, cy, cz)]


func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var b := ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()).abs()
		out = b if first else out.merge(b)
		first = false
	return out


func _unlit(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as BaseMaterial3D
			if src == null:
				continue
			var mat := src.duplicate() as BaseMaterial3D
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.set_surface_override_material(s, mat)


func _colliders(root: Node3D) -> Array[RID]:
	var rids: Array[RID] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		rids.append(body.get_rid())
	return rids


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, _bodies: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.hit_back_faces = false
	return space.intersect_ray(q)
