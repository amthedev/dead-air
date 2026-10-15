extends GutTest
## The rail yard gate's chain (GateChain): a real chain, link by link. Every link interlocks with
## its neighbours (pitch, quarter turn), no two links cross, the turns lie on the stiles without
## sinking into them, the padlock's shackle passes through the two end links, and the spare length
## hangs clear of the padlock.

var chain: GateChain
var outlines: Array[PackedVector3Array] = []


func before_all() -> void:
	chain = GateChain.new()
	chain.layout()
	var base := GateChain.link_outline(64)
	for xf in chain.links:
		var pts := PackedVector3Array()
		for p in base:
			pts.append(xf * p)
		outlines.append(pts)


func after_all() -> void:
	chain.free()


func _min_dist(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var best := INF
	for p in a:
		for q in b:
			best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


func test_links_interlock_with_their_neighbours() -> void:
	assert_gt(chain.links.size(), 40, "a heavy chain of some length")
	for i in chain.links.size() - 1:
		var a := chain.links[i]
		var b := chain.links[i + 1]
		# Interlocked: the upper inner end of one is the lower inner end of the next.
		var joint_a := a * Vector3(0, GateChain.IN_L * 0.5, 0)
		var joint_b := b * Vector3(0, -GateChain.IN_L * 0.5, 0)
		assert_lt(joint_a.distance_to(joint_b), 0.002, "links %d and %d share a joint" % [i, i + 1])
		assert_lt(rad_to_deg(a.basis.y.angle_to(b.basis.y)), 95.0, "links %d and %d bend no more than a chain can" % [i, i + 1])
		var ang := rad_to_deg(a.basis.z.angle_to(b.basis.z))
		assert_true(ang > 50.0 and ang < 130.0, "link %d and %d turned to each other (%.0f°)" % [i, i + 1, ang])


func test_no_two_links_cross() -> void:
	var worst := INF
	var where := ""
	for i in outlines.size():
		for j in range(i + 2, outlines.size()):
			if chain.links[i].origin.distance_to(chain.links[j].origin) > 0.1:
				continue
			var d := _min_dist(outlines[i], outlines[j])
			if d < worst:
				worst = d
				where = "%d-%d" % [i, j]
	assert_gt(worst, 2.0 * GateChain.WIRE - 0.0015, "closest non-neighbour links %s: %.4f m" % [where, worst])


func test_turns_lie_on_the_stiles_without_sinking_in() -> void:
	var closest := INF
	for pts in outlines:
		for p in pts:
			for sx in [-GateChain.STILE_X, GateChain.STILE_X]:
				closest = minf(closest, Vector2(p.x - sx, p.z).length())
	var gap := closest - GateChain.WIRE - GateChain.STILE_R
	assert_gt(gap, -0.001, "no link sinks into a stile (gap %.4f)" % gap)
	assert_lt(gap, 0.004, "the turns are pulled tight against the stiles (gap %.4f)" % gap)


func test_shackle_through_both_end_links_and_body_clear() -> void:
	var rod := PackedVector3Array()
	var line := GateChain.shackle_line()
	for k in line.size() - 1:
		for f in 8:
			rod.append(line[k].lerp(line[k + 1], f / 8.0))
	var body := GateChain.body_box()
	var through := 0
	for i in outlines.size():
		var d := INF
		for q in rod:
			for p in outlines[i]:
				d = minf(d, p.distance_to(q))
		# The links on the rod: it passes inside their opening, touching at most.
		if d < 0.03 and absf(chain.links[i].basis.z.x) > 0.8:
			var lx := chain.links[i].origin.x - GateChain.LOCK_X
			var local: Vector3 = chain.links[i].affine_inverse() * Vector3(chain.links[i].origin.x, GateChain.SHACKLE_Y + sqrt(GateChain.ARC * GateChain.ARC - lx * lx), GateChain.LOCK_Z)
			if absf(local.x) < GateChain.IN_W * 0.5 - GateChain.ROD + 0.0005 and absf(local.y) < GateChain.IN_L * 0.5 - GateChain.ROD + 0.0005:
				through += 1
		assert_gt(d, GateChain.WIRE + GateChain.ROD - 0.0015, "link %d does not cut the shackle (%.4f)" % [i, d])
		for p in outlines[i]:
			var grown := body.grow(GateChain.WIRE - 0.001)
			assert_false(grown.has_point(p), "link %d clear of the padlock body" % i)
			if grown.has_point(p):
				break
	assert_eq(through, 2, "the shackle passes through the two end links")


func test_everything_in_front_of_the_gate_fabric_hangs_clear_of_it() -> void:
	# Only the turns thread the fabric (z ≈ 0); the lock and the spare length hang in front of it.
	for i in outlines.size():
		var c := chain.links[i].origin
		if c.z > 0.08:
			for p in outlines[i]:
				assert_gt(p.z, 0.03, "hanging link %d clear of the gate" % i)
