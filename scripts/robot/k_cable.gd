class_name KCable
extends RefCounted
## Line K's feed cable in the service tunnel (playtest 03, night 2: the duct could not be found in
## the dark). It comes down through the ceiling slab in the hatch's south-west corner, drops down the
## west wall and runs north along it at 1.05 m on saddle clips every 0.8 m, brass "K" tags hanging off
## it every 3 m, turns round the duct's jamb into the duct, runs its length into Sala K and climbs
## the room's east wall to the junction box where the room's own cable leaves for the rack. Following
## it with the lamp leads to the duct: there is no marker anywhere, only the cable.
## Everything is in the tunnel's space. Built every night Sala K stands (TunnelSet._has_sala_k).

const R := 0.012              # the cable's radius (a 24 mm lead-sheathed feeder)
const HEIGHT := 1.05          # its run along the tunnel's west wall
const WEST := -1.5            # the tunnel's west wall face (x)
const JAMB_Z := -11.45        # the duct's south jamb: the tunnel wall's end and the duct's south wall face
const ROOM_X := -7.6          # Sala K's east wall face, inside the room
const DROP_Z := -0.45         # where it comes down from the slab (the south wall is at z 0)
const CEILING := 2.5
const ROOM_CEILING := 2.4     # Sala K's ceiling slab's underside
const BEND := 0.12            # its bends on a wall's face (a lead sheath bends no tighter than ~5 diameters)
const CLIP_STEP := 0.8
const TAG_STEP := 3.0
## Round the two jambs (outside corners) it cannot bend on its own radius: a galvanised corner cover,
## an L of sheet over the edge, hides the turn; a clip either side of it, 3.5 cm from its ends.
const COVER_L := 0.10         # each leg, out from the edge along its face
const COVER_D := 0.028        # its depth off the wall (the cable is 24 mm)
const COVER_H := 0.07
const COVER_T := 0.0015
const BY_COVER := COVER_L + 0.035
const CLIMB_Z := JAMB_Z + BY_COVER + 0.04 + BEND   # Sala K: where it climbs, clear of the corner cover
const BOX := Vector3(-7.68, 2.269, -12.35)     # Sala K's junction box (on the room's east wall, under its ceiling)
const BOX_SIZE := Vector3(0.16, 0.26, 0.30)
const BOX_CLIMB := 2.2                         # height it runs at, over the duct's opening, into the box

const CLIP_W := 0.016         # a saddle clip's strap, along the cable
const CLIP_T := 0.002         # its sheet's thickness
const CLIP_FOOT := 0.013      # each foot, out from the cable's side
const TAG_SIZE := Vector2(0.14, 0.1)   # a tag's width (along the cable) and height
const TAG_T := 0.0025
const WIRE := 0.0011          # the tag's hook wire's radius


## The runs of the cable, each a straight stretch on one face: [from, to, the face's outward normal,
## the first clip's distance from `from`, the last one's from `to`]. Joined by the bends in route().
static func runs() -> Array:
	var x := WEST + R
	var zd := JAMB_Z - R            # inside the duct, on its south wall
	var xr := ROOM_X - R            # inside Sala K, on its east wall
	return [
		[Vector3(x, CEILING, DROP_Z), Vector3(x, HEIGHT + BEND, DROP_Z), Vector3.RIGHT, 0.12, 0.06],                # down the wall
		[Vector3(x, HEIGHT, DROP_Z - BEND), Vector3(x, HEIGHT, JAMB_Z), Vector3.RIGHT, 0.06, BY_COVER],             # north to the duct
		[Vector3(WEST, HEIGHT, zd), Vector3(ROOM_X, HEIGHT, zd), Vector3.FORWARD, BY_COVER, BY_COVER],              # through the duct
		[Vector3(xr, HEIGHT, JAMB_Z), Vector3(xr, HEIGHT, CLIMB_Z - BEND), Vector3.LEFT, BY_COVER, 0.04],          # Sala K: south off the corner
		[Vector3(xr, HEIGHT + BEND, CLIMB_Z), Vector3(xr, BOX_CLIMB - BEND, CLIMB_Z), Vector3.LEFT, 0.06, 0.06],   # up the room's wall
		[Vector3(xr, BOX_CLIMB, CLIMB_Z - BEND), Vector3(xr, BOX_CLIMB, BOX.z + BOX_SIZE.z * 0.5 - 0.01), Vector3.LEFT, 0.06, 0.07],   # over the duct into the box
	]


## The cable's centre line, start to end, as [point, normal of the face it lies on] pairs: the runs,
## and the bends between them sampled every 11.25 degrees.
static func route() -> Array:
	var r := runs()
	var x := WEST + R
	var xr := ROOM_X - R
	var out: Array = []
	# Down the wall from the slab, a bend onto the run north.
	out.append_array(_line(r[0][0], r[0][1], Vector3.RIGHT))
	out.append_array(_arc(Vector3(x, HEIGHT + BEND, DROP_Z - BEND), BEND, Vector3.BACK, Vector3.DOWN, Vector3.RIGHT))
	# North along the wall to the duct's jamb, round its edge (under the corner cover) into the duct.
	out.append_array(_line(r[1][0], r[1][1], Vector3.RIGHT))
	for i in range(1, 8):
		var a := PI * 0.5 * float(i) / 8.0
		var n := Vector3(cos(a), 0, -sin(a))    # from the tunnel wall's normal (+x) to the duct wall's (-z)
		out.append([Vector3(WEST, HEIGHT, JAMB_Z) + n * R, n])
	# Through the duct to Sala K, round the room's jamb (its cover) onto its east wall, heading south.
	out.append_array(_line(r[2][0], r[2][1], Vector3.FORWARD))
	for i in range(1, 8):
		var a := PI * 0.5 * float(i) / 8.0
		var n := Vector3(-sin(a), 0, -cos(a))   # from the duct wall's normal (-z) to the room wall's (-x)
		out.append([Vector3(ROOM_X, HEIGHT, JAMB_Z) + n * R, n])
	out.append_array(_line(r[3][0], r[3][1], Vector3.LEFT))
	# A bend up, the climb, a bend over north and on over the duct's opening into the junction box.
	out.append_array(_arc(Vector3(xr, HEIGHT + BEND, CLIMB_Z - BEND), BEND, Vector3.DOWN, Vector3.BACK, Vector3.LEFT))
	out.append_array(_line(r[4][0], r[4][1], Vector3.LEFT))
	out.append_array(_arc(Vector3(xr, BOX_CLIMB - BEND, CLIMB_Z - BEND), BEND, Vector3.BACK, Vector3.UP, Vector3.LEFT))
	out.append_array(_line(r[5][0], r[5][1], Vector3.LEFT))
	return out


## Points along a straight stretch, about every 0.25 m (the tube's rings), both ends included.
static func _line(a: Vector3, b: Vector3, n: Vector3) -> Array:
	var count := maxi(1, ceili(a.distance_to(b) / 0.25))
	var out: Array = []
	for i in count + 1:
		out.append([a.lerp(b, float(i) / count), n])
	return out


## The inside of a quarter bend round `centre` in the face's plane: from centre + `from`·radius to
## centre + `to`·radius, both ends left out (they are the straights' ends).
static func _arc(centre: Vector3, radius: float, from: Vector3, to: Vector3, n: Vector3) -> Array:
	var out: Array = []
	for i in range(1, 8):
		var a := PI * 0.5 * float(i) / 8.0
		out.append([centre + (from * cos(a) + to * sin(a)) * radius, n])
	return out


## Where the clips hold it: along each straight run at most CLIP_STEP apart, from the run's own first
## and last distances (clear of the bends, 3.5 cm off each corner cover, under the gland). [point on
## the centre line, the face's normal, the run's direction].
static func clips() -> Array:
	var out: Array = []
	for run in runs():
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var dir := (b - a).normalized()
		var start: float = run[3]
		var stop: float = a.distance_to(b) - float(run[4])
		if stop - start < 0.01:
			out.append([a + dir * start, run[2], dir])
			continue
		var count := maxi(1, ceili((stop - start) / CLIP_STEP))
		for i in count + 1:
			out.append([a + dir * lerpf(start, stop, float(i) / count), run[2], dir])
	return out


## The brass tags: hanging off the run along the tunnel about every TAG_STEP from the dock, and two in
## the duct, each halfway between two clips. [point on the centre line, the face's normal, the run's
## direction].
static func tags() -> Array:
	var out: Array = []
	var r := runs()
	var c := clips()
	for want in [[1, -1.4], [1, -4.4], [1, -7.4], [1, -10.4], [2, -2.9], [2, -5.9]]:
		var run: Array = r[want[0]]
		var best: Array = []
		var best_d := INF
		for i in c.size() - 1:
			if (c[i][1] as Vector3) != run[2] or (c[i + 1][1] as Vector3) != run[2] or (c[i][2] as Vector3) != (c[i + 1][2] as Vector3):
				continue
			var mid: Vector3 = ((c[i][0] as Vector3) + (c[i + 1][0] as Vector3)) * 0.5
			var d := absf((mid.z if want[0] == 1 else mid.x) - float(want[1]))
			if d < best_d:
				best_d = d
				best = [mid, run[2], c[i][2]]
		out.append(best)
	return out


static var _mats := {}


## Tarnished brass, worn (the pipes' metal's roughness and bumps, finer, in brass): `bright`
## for the raised letter, rubbed by hands and the robot's jaws.
static func brass(bright: bool) -> StandardMaterial3D:
	var key := "brass_bright" if bright else "brass"
	if not _mats.has(key):
		var mat := StationBuilder.surface("pipe").duplicate() as StandardMaterial3D
		mat.metallic_texture = null
		# The steel's colour map (its smudges and scratches) tinted brass, never over 1 (over 1 the
		# letter seemed lit in the dark: inspector 15/10). Rubbed bright = lighter and smoother.
		mat.albedo_color = Color(1.0, 0.86, 0.56) if bright else Color(0.55, 0.42, 0.2)
		mat.metallic = 0.45 if bright else 0.2
		mat.roughness = 0.3 if bright else 0.7
		mat.uv1_scale = Vector3.ONE / 0.3
		_mats[key] = mat
	return _mats[key]


## Builds the cable under `parent` (the tunnel): one object per run (with its clips and tags), the
## corner covers on the jambs, the ceiling's gland and Sala K's junction box.
static func build(parent: Node3D) -> Array[Node3D]:
	var b := StationBuilder
	var sheath := b.paint(Color(0.075, 0.072, 0.068), 0.5, 0.0)   # old lead sheath under a black tar wrap
	var zinc := b.paint(Color(0.46, 0.47, 0.45), 0.45, 0.35)   # galvanised: lit, it reads grey (fully metallic it went black)
	var built: Array[Node3D] = []
	var path := route()
	# One tube per run, cut where the runs meet (the pieces share their end rings).
	var pieces := _split(path)
	var r := runs()
	for k in pieces.size():
		var run := Node3D.new()
		run.name = "KCable%d" % k
		run.set_meta("qa", "pipe")
		parent.add_child(run)
		var tube := MeshInstance3D.new()
		tube.name = "Sheath"
		tube.mesh = tube_mesh(pieces[k], R)
		tube.material_override = sheath
		tube.set_meta("qa", "pipe")
		run.add_child(tube)
		built.append(run)
	var strap := strap_mesh()
	var zinc_strap := zinc.duplicate() as StandardMaterial3D
	zinc_strap.cull_mode = BaseMaterial3D.CULL_DISABLED   # its feet's faces wound inward were culled (inspector 15/10)
	for c in clips():
		_clip(_run_for(built, r, c[0]), c[0], c[1], c[2], strap, zinc_strap)
	var tag_list := tags()
	for i in tag_list.size():
		var t: Array = tag_list[i]
		_tag(_run_for(built, r, t[0]), t[0], t[1], t[2]).name = "KTag%d" % i
	# The corner covers on the two jambs.
	# The corner covers on the two jambs (objects of their own: round its corner, a cover is held by
	# both walls).
	_cover(parent, Vector3(WEST, HEIGHT, JAMB_Z), Vector3.RIGHT, Vector3.FORWARD, zinc).name = "CoverTunnel"
	_cover(parent, Vector3(ROOM_X, HEIGHT, JAMB_Z), Vector3.FORWARD, Vector3.LEFT, zinc).name = "CoverRoom"
	_gland(built[0], zinc)
	_junction_box(built[built.size() - 1], zinc)
	return built


## An outside-corner cover over the jamb's edge `corner` (at the cable's height) between face 1
## (outward normal `n1`) and face 2 (`n2`): a front plate off each face, a flange top and bottom back
## to the walls, open at its two ends where the cable comes out; two screws in each plate.
static func _cover(parent: Node3D, corner: Vector3, n1: Vector3, n2: Vector3, mat: Material) -> Node3D:
	var holder := Node3D.new()
	holder.set_meta("qa", "pipe")
	parent.add_child(holder)
	var d := COVER_D
	var t := COVER_T
	var l := COVER_L
	var h := COVER_H
	# u along n1, v along n2: the wall is the quadrant u < 0, v < 0; face 1 runs along −v, face 2 along −u.
	var piece := func(u0: float, u1: float, v0: float, v1: float, y0: float, y1: float) -> MeshInstance3D:
		var a := corner + n1 * u0 + n2 * v0 + Vector3.UP * y0
		var c := corner + n1 * u1 + n2 * v1 + Vector3.UP * y1
		var lo := Vector3(minf(a.x, c.x), minf(a.y, c.y), minf(a.z, c.z))
		var hi := Vector3(maxf(a.x, c.x), maxf(a.y, c.y), maxf(a.z, c.z))
		return StationBuilder.box(holder, hi - lo, (lo + hi) * 0.5, mat)
	piece.call(d - t, d, -l, d, -h * 0.5, h * 0.5)          # face 1's plate (round the corner)
	piece.call(-l, d - t, d - t, d, -h * 0.5, h * 0.5)      # face 2's plate
	for s in [-1.0, 1.0]:
		var y0 := h * 0.5 - t if s > 0.0 else -h * 0.5
		piece.call(0.0, d - t, -l, d - t, y0, y0 + t)        # the flange behind face 1's plate
		piece.call(-l, 0.0, 0.0, d - t, y0, y0 + t)          # and face 2's
		# The screws, through the plates near their outer ends.
		var s1 := StationBuilder.cylinder(holder, 0.0035, 0.0016, corner + n1 * (d + 0.0008) - n2 * (l * 0.65) + Vector3.UP * s * 0.022, Vector3.ZERO, mat)
		s1.basis = _axis_basis(n1)
		var s2 := StationBuilder.cylinder(holder, 0.0035, 0.0016, corner + n2 * (d + 0.0008) - n1 * (l * 0.65) + Vector3.UP * s * 0.022, Vector3.ZERO, mat)
		s2.basis = _axis_basis(n2)
	return holder


## A basis whose y (a cylinder's axis) points along `axis`.
static func _axis_basis(axis: Vector3) -> Basis:
	var side := axis.cross(Vector3.UP)
	if side.length() < 0.5:
		return Basis.IDENTITY
	side = side.normalized()
	return Basis(side, axis, side.cross(axis))


## The gland it comes down through from the slab: a square flange plate screwed to the ceiling in the
## wall's corner, the gland's body under it and its hex nut where the cable comes out. (Its axis stands
## a few millimetres off the cable's so it clears the wall; the cable leans to the wall inside it.)
static func _gland(parent: Node3D, mat: Material) -> void:
	var b := StationBuilder
	var flange := Vector3(0.046, 0.004, 0.05)
	b.box(parent, flange, Vector3(WEST + flange.x * 0.5, CEILING - flange.y * 0.5, DROP_Z), mat).name = "Gland"
	for dz in [-0.017, 0.017]:
		b.cylinder(parent, 0.0035, 0.0016, Vector3(WEST + 0.034, CEILING - flange.y - 0.0008, DROP_Z + dz), Vector3.ZERO, mat)
	var axis_x := WEST + 0.0195
	var body := b.cylinder(parent, 0.0165, 0.035, Vector3(axis_x, CEILING - flange.y - 0.0175, DROP_Z), Vector3.ZERO, mat)
	(body.mesh as CylinderMesh).radial_segments = 20
	var nut := MeshInstance3D.new()
	var hex := CylinderMesh.new()
	hex.top_radius = 0.0195
	hex.bottom_radius = 0.0195
	hex.height = 0.012
	hex.radial_segments = 6   # (its corners on ±z: a flat faces the wall)
	nut.mesh = hex
	nut.material_override = mat
	nut.position = Vector3(axis_x, CEILING - flange.y - 0.035 - 0.006, DROP_Z)
	parent.add_child(nut)


## Sala K's junction box, under the ceiling on the room's east wall: the K cable comes into its south
## face through a bushing, the room's pipe to the rack leaves its north face through another; its lid
## on the front, four screws.
static func _junction_box(parent: Node3D, screws: Material) -> void:
	var b := StationBuilder
	var paint := StationBuilder.surface("pipe").duplicate() as StandardMaterial3D
	paint.albedo_color = Color(0.22, 0.24, 0.22)
	paint.metallic = 0.3
	paint.roughness = 0.75
	var lid_t := 0.005
	var body := Vector3(BOX_SIZE.x - lid_t, BOX_SIZE.y, BOX_SIZE.z)
	b.box(parent, body, Vector3(ROOM_X - body.x * 0.5, BOX.y, BOX.z), paint).name = "KJunction"
	var lid := Vector3(lid_t, BOX_SIZE.y - 0.008, BOX_SIZE.z - 0.008)
	b.box(parent, lid, Vector3(ROOM_X - body.x - lid_t * 0.5, BOX.y, BOX.z), paint).name = "Lid"
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.cylinder(parent, 0.006, 0.003, Vector3(ROOM_X - BOX_SIZE.x - 0.0015, BOX.y + sy * (lid.y * 0.5 - 0.016), BOX.z + sz * (lid.z * 0.5 - 0.016)),
				Vector3(0, 0, 90), screws)
	# The cable's bushing (its axis a few millimetres off the wall, as the gland's).
	b.cylinder(parent, 0.0165, 0.014, Vector3(ROOM_X - 0.0175, BOX_CLIMB, BOX.z + BOX_SIZE.z * 0.5 + 0.007), Vector3(90, 0, 0), screws).name = "CableBushing"
	# The pipe's, on the north face (TunnelSet._build_sala_k runs the pipe into it).
	b.cylinder(parent, 0.037, 0.012, Vector3(PIPE_X, PIPE_Y, BOX.z - BOX_SIZE.z * 0.5 - 0.006), Vector3(90, 0, 0), screws).name = "PipeBushing"


const PIPE_X := -7.68         # the room's pipe to the rack: its last leg south into the box's north face
const PIPE_Y := 2.37   # against Sala K's ceiling: below it, the 4 m run hung with nothing holding it


## The run (built object) a point lies on: the nearest of the straight runs.
static func _run_for(built: Array[Node3D], r: Array, p: Vector3) -> Node3D:
	var best := 0
	var best_d := INF
	for k in r.size():
		var d := Geometry3D.get_closest_point_to_segment(p, r[k][0], r[k][1]).distance_to(p)
		if d < best_d:
			best_d = d
			best = k
	return built[mini(best, built.size() - 1)]


## The route cut into one piece per run: a piece ends where the next run's straight starts.
static func _split(path: Array) -> Array:
	var r := runs()
	var pieces: Array = []
	var current: Array = []
	var k := 0
	for i in path.size():
		var p: Vector3 = path[i][0]
		current.append(path[i])
		if k + 1 < r.size():
			var next_start: Vector3 = r[k + 1][0]
			var next_end: Vector3 = r[k + 1][1]
			var on_next := Geometry3D.get_closest_point_to_segment(p, next_start, next_end).distance_to(p) < 0.001
			if on_next and i + 1 < path.size():
				pieces.append(current)
				current = [path[i]]
				k += 1
	pieces.append(current)
	return pieces


## A round tube along the points (parallel-transported rings, 12 sides), its ends open (each end is
## in a clip, a gland, a box or the next piece).
static func tube_mesh(points: Array, radius: float, sides: int = 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := points.size()
	var normal := Vector3.ZERO
	var rings: Array = []
	var dist := 0.0
	for i in count:
		var p: Vector3 = points[i][0]
		var prev: Vector3 = points[maxi(i - 1, 0)][0]
		var next: Vector3 = points[mini(i + 1, count - 1)][0]
		var t := (next - prev).normalized()
		if i == 0:
			normal = (points[0][1] as Vector3).cross(t).normalized()
			if normal.length() < 0.5:
				normal = t.cross(Vector3.UP).normalized()
		else:
			normal = (normal - t * normal.dot(t)).normalized()   # carried along: no twist
			dist += p.distance_to(prev)
		var binormal := t.cross(normal)
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * float(s) / sides
			var dir := normal * cos(a) + binormal * sin(a)
			ring.append([p + dir * radius, dir, Vector2(float(s) / sides, dist / (TAU * radius))])
		rings.append(ring)
	for i in count - 1:
		for s in sides:
			var quad := [rings[i][s], rings[i + 1][s], rings[i + 1][s + 1], rings[i][s], rings[i + 1][s + 1], rings[i][s + 1]]
			for v in quad:
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	st.generate_tangents()
	return st.commit()


## A saddle clip's strap, in clip space (x across the cable, y out of the face, z along it; the face
## at y = −R): a half tube over the cable (its sheet's middle on radius R + t/2), straight legs down
## to the face and a flat foot out either side, a sheet CLIP_T thick and CLIP_W wide.
static func strap_mesh() -> ArrayMesh:
	var t := CLIP_T
	var a := R + t * 0.5
	var foot_y := -R + t * 0.5
	# The sheet's middle line, left foot to right foot, with each point's outward normal (sharp
	# corners: the point twice, one normal for each side).
	var mid: Array = []   # [point, normal]
	mid.append([Vector2(-a - CLIP_FOOT, foot_y), Vector2.UP])
	mid.append([Vector2(-a + t * 0.5, foot_y), Vector2.UP])
	mid.append([Vector2(-a, foot_y + t * 0.5), Vector2.LEFT])
	for i in 25:
		var ang := PI - PI * float(i) / 24.0
		var n := Vector2(cos(ang), sin(ang))
		if i == 0:
			mid.append([Vector2(-a, 0.0), n])
		mid.append([n * a, n])
	mid.append([Vector2(a, foot_y + t * 0.5), Vector2.RIGHT])
	mid.append([Vector2(a - t * 0.5, foot_y), Vector2.UP])
	mid.append([Vector2(a + CLIP_FOOT, foot_y), Vector2.UP])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := CLIP_W * 0.5
	var quad := func(p: Array, n: Array) -> void:   # four corners (counter-clockwise seen from outside), their normals
		for k in [0, 2, 1, 0, 3, 2]:   # (Godot's front faces wind clockwise)
			st.set_normal(n[k])
			st.add_vertex(p[k])
	for i in mid.size() - 1:
		var p0: Vector2 = mid[i][0]
		var p1: Vector2 = mid[i + 1][0]
		if p0.distance_to(p1) < 0.00001:
			continue
		var n0: Vector2 = mid[i][1]
		var n1: Vector2 = mid[i + 1][1]
		var o0 := p0 + n0 * t * 0.5
		var o1 := p1 + n1 * t * 0.5
		var i0 := p0 - n0 * t * 0.5
		var i1 := p1 - n1 * t * 0.5
		var N0 := Vector3(n0.x, n0.y, 0)
		var N1 := Vector3(n1.x, n1.y, 0)
		# Outer face, inner face, and the strap's two cut edges (front and back).
		quad.call([Vector3(o0.x, o0.y, w), Vector3(o1.x, o1.y, w), Vector3(o1.x, o1.y, -w), Vector3(o0.x, o0.y, -w)], [N0, N1, N1, N0])
		quad.call([Vector3(i0.x, i0.y, -w), Vector3(i1.x, i1.y, -w), Vector3(i1.x, i1.y, w), Vector3(i0.x, i0.y, w)], [-N0, -N1, -N1, -N0])
		quad.call([Vector3(i0.x, i0.y, w), Vector3(i1.x, i1.y, w), Vector3(o1.x, o1.y, w), Vector3(o0.x, o0.y, w)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		quad.call([Vector3(o0.x, o0.y, -w), Vector3(o1.x, o1.y, -w), Vector3(i1.x, i1.y, -w), Vector3(i0.x, i0.y, -w)], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	# The feet's end edges.
	for s in [-1.0, 1.0]:
		var x: float = s * (a + CLIP_FOOT)
		var n := Vector3(float(s), 0, 0)
		var y0 := -R
		var y1 := -R + t
		var pts := [Vector3(x, y0, w), Vector3(x, y0, -w), Vector3(x, y1, -w), Vector3(x, y1, w)] if s > 0.0 else [Vector3(x, y0, -w), Vector3(x, y0, w), Vector3(x, y1, w), Vector3(x, y1, -w)]
		quad.call(pts, [n, n, n, n])
	st.index()
	return st.commit()


## A saddle clip over the cable at `p`: the strap over it, a screw head in each foot.
static func _clip(parent: Node3D, p: Vector3, n: Vector3, along: Vector3, strap: Mesh, mat: Material) -> void:
	var b := StationBuilder
	var u := n.cross(along).normalized()   # across the cable, in the face's plane
	var holder := Node3D.new()
	holder.name = "Clip"
	holder.basis = Basis(u, n, along)       # local x across, y out of the face, z along the cable
	holder.position = p
	parent.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.name = "Strap"
	mi.mesh = strap
	mi.material_override = mat
	holder.add_child(mi)
	for s in [-1.0, 1.0]:
		b.cylinder(holder, 0.0035, 0.002, Vector3(s * (R + CLIP_T + CLIP_FOOT * 0.5), -R + CLIP_T + 0.001, 0), Vector3.ZERO, mat)   # its screw


## A brass tag hanging off the cable at `p`, flat against the face under it: its wire an open hook
## over and in front of the cable (it stops short of the wall behind), down through the hole at the
## plate's top; a raised "K" on it, rubbed bright.
static func _tag(parent: Node3D, p: Vector3, n: Vector3, along: Vector3) -> Node3D:
	var b := StationBuilder
	var u := n.cross(along).normalized()
	if u.dot(Vector3.UP) < 0.0:
		u = -u
		along = -along
	var holder := Node3D.new()
	holder.name = "Tag"
	holder.basis = Basis(along, u, n)       # local x along the cable, y up, z out of the face
	holder.position = p
	parent.add_child(holder)
	var top := -R - 0.008                    # the plate's top edge, under the cable
	var front := -R + 0.0005 + TAG_T         # the plate's face
	var plate := b.box(holder, Vector3(TAG_SIZE.x, TAG_SIZE.y, TAG_T), Vector3(0, top - TAG_SIZE.y * 0.5, front - TAG_T * 0.5), brass(false))
	plate.name = "Plate"
	var hole := Vector3(0, top - 0.0075, front)
	var dark := b.paint(Color(0.02, 0.018, 0.015), 0.9, 0.0)
	b.cylinder(holder, 0.0023, 0.0004, hole + Vector3(0, 0, 0.0002), Vector3(90, 0, 0), dark).name = "Hole"
	# The wire: from behind the cable's top (2 mm clear of the wall), over it, down its front and under
	# it, then down into the hole.
	var wire := b.paint(Color(0.3, 0.3, 0.28), 0.5, 0.6)
	var radius := R + WIRE + 0.0004
	var points: Array = []
	var from_deg := 135.0
	for i in 33:
		var ang := deg_to_rad(lerpf(from_deg, -90.0, float(i) / 32.0))
		points.append([Vector3(0, radius * sin(ang), radius * cos(ang)), Vector3.RIGHT])
	var low := Vector3(0, -radius, 0)
	var into := hole - Vector3(0, 0, 0.0006)
	for i in range(1, 7):
		var f := float(i) / 6.0
		var q := low.lerp(into, f)
		q.z = lerpf(0.0, into.z, f * f)       # it leaves the loop downwards and leans back into the hole
		points.append([q, Vector3.RIGHT])
	var hook := MeshInstance3D.new()
	hook.name = "Wire"
	hook.mesh = tube_mesh(points, WIRE, 8)
	hook.material_override = wire
	holder.add_child(hook)
	var cap := MeshInstance3D.new()   # the wire's cut end
	var ball := SphereMesh.new()
	ball.radius = WIRE
	ball.height = WIRE * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	cap.mesh = ball
	cap.material_override = wire
	cap.position = points[0][0]
	holder.add_child(cap)
	var k := MeshInstance3D.new()
	k.name = "Stamp"
	var text := TextMesh.new()
	text.text = "K"
	text.font = UiTheme.stencil()
	text.font_size = 96
	text.pixel_size = 0.00088
	text.depth = 0.0008
	k.mesh = text
	k.material_override = brass(true)
	k.position = Vector3(0, top - TAG_SIZE.y * 0.5 - 0.004, front + 0.0004)
	holder.add_child(k)
	return holder
