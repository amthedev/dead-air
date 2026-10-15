class_name GateChain
extends Node3D
## A heavy galvanized chain locking the rail yard's west gate (CAM-02, signal S07/S15): wrapped two
## and a half times round the two meeting stiles, its ends joined in front by a laminated padlock,
## the spare length hanging from the padlock. Built link by link so it reads as a chain on the feed
## and holds up close: every link interlocks with its neighbours, the turns lie on the stiles
## (threaded through the chain-link fabric beside them, as a real chain is) and nothing crosses.
##
## Local frame: origin on the ground between the stiles, +X along the gate, +Z out of the gate
## towards the yard (the camera's side), +Y up. The stiles stand at x = ±STILE_X.

const WIRE := 0.008             # 16 mm wire: heavy proof-coil chain
const IN_L := 0.062             # inner length of a link = the pitch of interlocked links
const IN_W := 0.025             # inner width
const RC := IN_W * 0.5 + WIRE   # radius of a link end's centreline
const HALF := IN_L * 0.5 + WIRE - RC   # half of a link's straight sides
const STILE_X := 0.0725         # the meeting stiles (RailYard._west_gate builds them here)
const STILE_R := 0.03             # 60 mm gate tube (RailYard builds the gate to match)
const LOCK_Z := 0.09            # the padlock hangs plumb under the turns' front runs
const RUN_Z := 0.122            # the chain's ends pass in front of the turns at this depth
const LOCK_X := 0.16            # in front of the right leaf, so the spare length hangs against the
                                # pale fabric (in front of the dark gap between the leaves it vanished)
const ARC := 0.05              # the shackle's bend (centreline radius); its legs at x = ±ARC
const ROD := 0.007             # shackle rod radius
const LINK_A_X := 0.01         # the two links on the shackle: A (the spare length hangs from it)
const LINK_B_X := -0.034        # and B, the chain's end
const SHACKLE_Y := 0.62         # centre of the shackle's bend
const TURN_DROP := 0.062        # the wrap's descent per turn
# The turns' front and back runs lie against the stiles (links on edge touching them).
const WRAP_R := 0.0595
# The turns pass through the chain-link fabric this far from the gate's centre (beyond the stiles),
# so the wrap spans both leaves and reads on the feed as a band of chain, not a knot.
const WRAP_X := 0.32
const BODY := Vector3(0.112, 0.09, 0.036)
const TAIL_BOTTOM := 0.14       # the spare length hangs down to here

var links: Array[Transform3D] = []   # per link: basis.y along the link, basis.z its plane normal
var wrap_radius: float = 0.0


func _ready() -> void:
	layout()
	_build_meshes()


## Works out every link (chain-local transforms). Pure maths: the tests call it without a tree.
func layout() -> void:
	var a_c := Vector3(LOCK_X + LINK_A_X, SHACKLE_Y + sqrt(ARC * ARC - LINK_A_X * LINK_A_X), LOCK_Z)
	# The end link B rests on the rod by its lower inner end; A takes the rod through its middle.
	var b_c := Vector3(LOCK_X + LINK_B_X, _rest_on_rod(LINK_B_X), LOCK_Z)
	var a_top := a_c + Vector3(0, IN_L * 0.5, 0)
	var a_bot := a_c - Vector3(0, IN_L * 0.5, 0)
	var b_top := b_c + Vector3(0, IN_L * 0.5, 0)
	var b_bot := b_c - Vector3(0, IN_L * 0.5, 0)
	# The turns are pulled tight on the stiles (radius WRAP_R); the line from A up to the top turn is
	# tuned (where it bends) so the chain lands exactly on B and B comes out turned to take the
	# shackle.
	var best: Array = []
	var best_err := INF
	var r := WRAP_R
	for i in 750:
		var joints := _step(_path(a_top, b_top, r, i * 0.0004), IN_L)
		var err := joints[joints.size() - 1].distance_to(b_top)
		var gap := minf(err, absf(IN_L - err))
		if gap < 0.004:
			if err > IN_L * 0.5:
				joints.append(b_top)
			else:
				joints[joints.size() - 1] = b_top
			var line := _tail(a_bot)
			line.append(a_top)
			line.append_array(joints.slice(1))
			line.append(b_bot)
			var normals := _normals(line, line.find(a_bot))
			# B takes the shackle too: it faces along X, and the link before it turns to suit.
			var last := normals.size() - 1
			normals[last] = Vector3.RIGHT
			for k in range(last - 1, last - 5, -1):   # the riser's links twist to meet it
				var c := (line[k + 1] - line[k]).normalized().cross(normals[k + 1])
				normals[k] = c.normalized() if c.length() > 0.2 else normals[k]
			var score := gap
			for k in last:
				if absf((normals[k] as Vector3).dot(normals[k + 1])) > 0.6:
					score += 1.0
			if score < best_err:
				best_err = score
				best = [line, normals, r]
	var chain: PackedVector3Array = best[0]
	var normals: Array = best[1]
	wrap_radius = best[2]
	links.clear()
	for k in chain.size() - 1:
		var y := (chain[k + 1] - chain[k]).normalized()
		var z: Vector3 = (normals[k] - y * y.dot(normals[k])).normalized()
		links.append(Transform3D(Basis(y.cross(z), y, z), (chain[k] + chain[k + 1]) * 0.5))


## Height of a hanging link's centre at `x` so that its lower inner end rests on the shackle's
## bend (the rod crosses it on the slope, so this is found by measuring, not by formula).
static func _rest_on_rod(x: float) -> float:
	var rod := PackedVector3Array()
	var line := shackle_line()
	for k in line.size() - 1:
		for f in 8:
			rod.append(line[k].lerp(line[k + 1], f / 8.0))
	var outline := link_outline(64)
	var arc_y := SHACKLE_Y + sqrt(ARC * ARC - x * x)
	var lo := arc_y + IN_L * 0.5 - 0.02   # too low: far from the rod
	var hi := arc_y + IN_L * 0.5          # too high: the rod cuts the wire
	for _i in 24:
		var mid := (lo + hi) * 0.5
		var d := INF
		for p in outline:
			var q := Vector3(LOCK_X + x, mid, LOCK_Z) + Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT) * p
			for r in rod:
				d = minf(d, q.distance_to(r))
		if d > WIRE + ROD + 0.0003:
			lo = mid
		else:
			hi = mid
	return lo


## The spare length: from A's lower end forward over the top of the padlock (one link), then
## straight down past its face.
func _tail(a_bot: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	# Out just far enough that the hanging links lie against the padlock's face.
	var out_z := BODY.z * 0.5 + RC + WIRE + 0.0005
	var second := a_bot + Vector3(0, -sqrt(IN_L * IN_L - out_z * out_z), out_z)
	var first := second + Vector3(0, -IN_L, 0)
	var p := first
	while p.y - IN_L > TAIL_BOTTOM:
		p += Vector3(0, -IN_L, 0)
	while p.y < first.y + 0.001:
		out.append(p)
		p += Vector3(0, IN_L, 0)
	out.append(second)
	out.append(a_bot)
	return out


## The chain's line from A up to the top turn, two and a half turns down round the stiles, then
## down and out to B. Dense polyline (2 mm).
func _path(a_top: Vector3, b_top: Vector3, r: float, lift: float) -> PackedVector3Array:
	var turn := 2.0 * PI * r + 4.0 * WRAP_X
	var total := 2.0 * turn + (2.0 * PI * r + 2.0 * WRAP_X)   # ends at the front left
	var y_low := b_top.y + 0.05
	var y_top := y_low + TURN_DROP * total / turn
	var pts := PackedVector3Array()
	# Up and out to the right, in front of the turns, then onto the right stile at the top.
	var knee_a := Vector3(LOCK_X + 0.07, a_top.y + lift, RUN_Z)
	var rise_to := Vector3(LOCK_X + 0.07, y_top - 0.035, RUN_Z)
	_line(pts, a_top, knee_a)
	_line(pts, knee_a, rise_to)
	_line(pts, rise_to, Vector3(WRAP_X, y_top, r))
	var s := 0.0
	var ds := 0.002
	while s <= total:
		var u := fmod(s, turn)
		var q: Vector3
		var arc := PI * r
		if u < arc:   # right side, front -> outer -> back
			var ang := PI * 0.5 - u / r
			q = Vector3(WRAP_X + r * cos(ang), 0, r * sin(ang))
		elif u < arc + 2.0 * WRAP_X:   # back, right -> left
			q = Vector3(WRAP_X - (u - arc), 0, -r)
		elif u < 2.0 * arc + 2.0 * WRAP_X:   # left side, back -> outer -> front
			var ang := -PI * 0.5 - (u - arc - 2.0 * WRAP_X) / r
			q = Vector3(-WRAP_X + r * cos(ang), 0, r * sin(ang))
		else:   # front, left -> right
			q = Vector3(-WRAP_X + (u - 2.0 * arc - 2.0 * WRAP_X), 0, r)
		q.y = y_top - TURN_DROP * s / turn
		pts.append(q)
		s += ds
	var knee := Vector3(LOCK_X + LINK_B_X - 0.03, b_top.y + 0.04, RUN_Z)
	_line(pts, pts[pts.size() - 1], knee)
	_line(pts, knee, b_top)
	return pts


static func _line(pts: PackedVector3Array, from: Vector3, to: Vector3) -> void:
	var n := maxi(int(from.distance_to(to) / 0.002), 1)
	for i in range(1 if not pts.is_empty() else 0, n + 1):
		pts.append(from.lerp(to, float(i) / n))


## Joints one pitch apart (straight-line distance) along a dense polyline.
static func _step(pts: PackedVector3Array, pitch: float) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var cur := pts[0]
	var i := 1
	while i < pts.size():
		if cur.distance_to(pts[i]) >= pitch:
			var a := pts[i - 1]
			var b := pts[i]
			var lo := 0.0
			var hi := 1.0
			for _k in 20:
				var mid := (lo + hi) * 0.5
				if cur.distance_to(a.lerp(b, mid)) < pitch:
					lo = mid
				else:
					hi = mid
			cur = a.lerp(b, hi)
			out.append(cur)
		else:
			i += 1
	return out


## Plane normals: link A (index `a`) faces along X so the shackle passes through it; each
## neighbour turns a quarter about its own axis, as interlocked links do.
static func _normals(chain: PackedVector3Array, a: int) -> Array:
	var n := []
	n.resize(chain.size() - 1)
	n[a] = Vector3.RIGHT
	for k in range(a + 1, chain.size() - 1):
		n[k] = _turn(chain[k + 1] - chain[k], n[k - 1])
	for k in range(a - 1, -1, -1):
		n[k] = _turn(chain[k + 1] - chain[k], n[k + 1])
	return n


## Of a link's two natural poses (lying flat on its side, or standing on edge), the one turned
## most from its neighbour.
static func _turn(axis: Vector3, prev: Vector3) -> Vector3:
	var t := axis.normalized()
	var c1 := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.BACK).normalized()
	var c2 := t.cross(c1).normalized()
	return c1 if absf(c1.dot(prev)) < absf(c2.dot(prev)) else c2


## Centreline of one link (local: along Y, width along X), `n` points.
static func link_outline(n: int = 28) -> PackedVector3Array:
	var out := PackedVector3Array()
	var straight := 2.0 * HALF
	var per := 2.0 * straight + 2.0 * PI * RC
	for i in n:
		var u := per * i / n
		if u < straight:
			out.append(Vector3(RC, -HALF + u, 0))
		elif u < straight + PI * RC:
			var ang := (u - straight) / RC
			out.append(Vector3(RC * cos(ang), HALF + RC * sin(ang), 0))
		elif u < 2.0 * straight + PI * RC:
			out.append(Vector3(-RC, HALF - (u - straight - PI * RC), 0))
		else:
			var ang := PI + (u - 2.0 * straight - PI * RC) / RC
			out.append(Vector3(RC * cos(ang), -HALF + RC * sin(ang), 0))
	return out


## The shackle's centreline (chain-local): two legs down into the body and the bend over the top.
static func shackle_line() -> PackedVector3Array:
	var out := PackedVector3Array()
	var leg_bottom := SHACKLE_Y - 0.026
	out.append(Vector3(LOCK_X - ARC, leg_bottom, LOCK_Z))
	for i in 17:
		var ang := PI - PI * i / 16.0
		out.append(Vector3(LOCK_X + ARC * cos(ang), SHACKLE_Y + ARC * sin(ang), LOCK_Z))
	out.append(Vector3(LOCK_X + ARC, leg_bottom, LOCK_Z))
	return out


static func body_box() -> AABB:
	var top := SHACKLE_Y - 0.02
	return AABB(Vector3(LOCK_X - BODY.x * 0.5, top - BODY.y, LOCK_Z - BODY.z * 0.5), BODY)


# ---------------------------------------------------------------- meshes

func _build_meshes() -> void:
	var steel := StandardMaterial3D.new()
	steel.vertex_color_use_as_albedo = true
	steel.vertex_color_is_srgb = true   # the colours below are picked as seen
	steel.metallic = 0.6
	steel.roughness = 0.45
	var chain := MeshInstance3D.new()
	chain.name = "Links"
	chain.mesh = _links_mesh()
	chain.material_override = steel
	add_child(chain)
	var shackle := MeshInstance3D.new()
	shackle.name = "Shackle"
	shackle.mesh = _tube(shackle_line(), ROD, false)
	shackle.material_override = StationBuilder.paint(Color(0.62, 0.63, 0.62), 0.32, 0.9)
	add_child(shackle)
	var box := body_box()
	var body := MeshInstance3D.new()
	body.name = "PadlockBody"
	var bm := BoxMesh.new()
	bm.size = box.size
	body.mesh = bm
	body.position = box.get_center()
	body.material_override = StationBuilder.paint(Color(0.28, 0.29, 0.3), 0.42, 0.85)
	add_child(body)
	# The laminated plates' seams and the keyway at the bottom.
	var seam_mat := StationBuilder.paint(Color(0.12, 0.12, 0.12), 0.6, 0.6)
	for k in range(1, 6):
		var seam := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(box.size.x + 0.001, 0.0012, box.size.z + 0.001)
		seam.mesh = sm
		seam.position = Vector3(LOCK_X, box.position.y + box.size.y * k / 6.0, LOCK_Z)
		seam.material_override = seam_mat
		add_child(seam)
	var keyway := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.007
	km.bottom_radius = 0.007
	km.height = 0.002
	keyway.mesh = km
	keyway.position = Vector3(LOCK_X, box.position.y - 0.0009, LOCK_Z)
	keyway.material_override = StationBuilder.paint(Color(0.55, 0.45, 0.22), 0.4, 0.9)
	add_child(keyway)


## All the links in one mesh (one draw call, and the world QA sees it like any other mesh), each
## link its own shade: hot-dip galvanized, dulled by rain, a few links brown where the coating wore
## through (bright zinc against the dark yard behind the see-through fabric: it has to read on a
## 480-line feed).
func _links_mesh() -> ArrayMesh:
	var one := _tube(link_outline(32), WIRE, true, 12)
	var arrays := one.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for xf in links:
		var grey := rng.randf_range(0.5, 0.6)
		var c := Color(grey, grey * 1.01, grey * 0.99)
		if rng.randf() < 0.18:
			c = c.lerp(Color(0.42, 0.3, 0.2), rng.randf_range(0.25, 0.5))
		st.set_color(c)
		for k in verts.size():
			st.set_normal(xf.basis * norms[k])
			st.add_vertex(xf * verts[k])
	st.index()
	return st.commit()


## A round tube of `radius` along a polyline (closed: a ring, as a link).
static func _tube(line: PackedVector3Array, radius: float, closed: bool, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := line.size()
	var rings: Array[PackedVector3Array] = []
	var norms: Array[PackedVector3Array] = []
	var ref := Vector3.FORWARD
	for i in n:
		var prev := line[(i - 1 + n) % n] if closed or i > 0 else line[i]
		var next := line[(i + 1) % n] if closed or i < n - 1 else line[i]
		var t := (next - prev).normalized()
		var side := t.cross(ref)
		if side.length() < 0.1:
			side = t.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(t).normalized()
		var ring := PackedVector3Array()
		var nr := PackedVector3Array()
		for k in sides:
			var ang := TAU * k / sides
			var d := side * cos(ang) + up * sin(ang)
			ring.append(line[i] + d * radius)
			nr.append(d)
		rings.append(ring)
		norms.append(nr)
	var segs := n if closed else n - 1
	for i in segs:
		var j := (i + 1) % n
		for k in sides:
			var k2 := (k + 1) % sides
			for v in [[i, k], [j, k2], [j, k], [i, k], [i, k2], [j, k2]]:
				st.set_normal(norms[v[0]][v[1]])
				st.add_vertex(rings[v[0]][v[1]])
	return st.commit()
