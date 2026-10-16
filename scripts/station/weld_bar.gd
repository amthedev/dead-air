class_name WeldBar
extends Node3D
## Door K-49 is welded shut by a steel bar across its latch-side gap, at the height where Hellem's
## torch works as she kneels (finishing audit 15/10: the old "welds" were brown rods floating 9 cm
## in front of the leaf, which faded out by transparency when the door opened, while the beads
## painted in the door's texture stayed whole on the open frame; those are painted out now).
## The bar is a frame half and a leaf half joined over the gap by a column of kerf cells. The
## torch's flame heats the cells it plays on (by distance from its nozzle, in game time, so the
## cut keeps pace with the night's clock); a cell glows dull red, orange, yellow, and at full heat
## is cut through: it is gone and its molten steel drops as slag, which falls, lands on the floor
## and cools there. The halves' kerf faces glow with the cells beside them and keep a dark heat tint.
## The leaf half is the leaf's own child: it swings out with it, the frame half stays as a stub.
## Lives in door space (the KDoor node: x out of the wall into the archive, y up, z along the wall).

const FACE_X := 0.178          # the bar's front face (the leaf's stile is at 0.160-0.164, the frame band 0.155)
const BACK_X := 0.158
const Y0 := 0.52               # the bar's bottom and top edges: the band her nozzle works down, from the top
const Y1 := 0.59
const ROWS := 7
const KERF_Z := -0.510         # the gap between the leaf's edge and the frame: where it is cut
const KERF_W := 0.012
const FRAME_END_Z := -0.600
const LEAF_END_Z := -0.420
## Heat a cell gains per game second with the flame on it (from a full rate within NEAR of the
## flame's working point, AHEAD of the nozzle, to nothing REACH away), the heat that runs along the
## kerf from its neighbours (COND; a cut cell's faces stay hot) and what it loses (COOL, by its heat).
## The flame works the kerf one row at a time, from the top down (the torch crawls down as each gives way,
## see next_row_y): the first whole row takes the heat, the next two a little ahead of it (SEL, preheat), by how
## near the flame is to the row's height (Y_NEAR..Y_REACH) and to its column (NEAR..REACH). ~4 game s a row.
const RATE := 0.18
const NEAR := 0.012
const REACH := 0.045
const AHEAD := 0.03
const FLAME := 0.035           # the flame's length: past this from the steel it plays on nothing
const Y_NEAR := 0.015
const Y_REACH := 0.04
const SEL := [1.0, 0.05, 0.0]   # the share of the heat the first, second and third whole rows from the top take
const COND := 0.03
const COOL := 0.005
const FADE := 0.05             # a cut face's glow fades in ~20 game s
const SLAG_R := 0.0045
## The door block's concrete sill runs out into the archive this far, its top this high (door
## space, measured on the mesh): slag falling in front of the door lands on it, not on the floor
## under it (the block has no collision for a ray to find).
const SILL_X := 0.50
const SILL_Y := 0.054
const GRAVITY := 9.8

var leaf_half: MeshInstance3D
var frame_half: MeshInstance3D
var cells: Array[MeshInstance3D] = []
var heat: PackedFloat32Array = PackedFloat32Array()
var _cut_heat: PackedFloat32Array = PackedFloat32Array()   # a cut cell's faces (feeding its neighbours)
var cut: Array[bool] = []
var last_point: Vector3 = Vector3.ZERO   # the nearest point of the metal to the flame (world)
var _edges: Array[MeshInstance3D] = []   # per row: the frame half's kerf face, then the leaf half's
var _edge_heat: PackedFloat32Array = PackedFloat32Array()
var _tint: PackedFloat32Array = PackedFloat32Array()   # how dark each edge's heat tint has gone (kept)
var _slag: Array[Dictionary] = []        # {mesh, vel, rest_y, t}
var _floor_y: float = 0.0
var _floor_known: bool = false
var _steel: StandardMaterial3D
var _spot: MeshInstance3D        # where the flame plays on a half: a patch of glowing steel on its face
var _spot_heat: float = 0.0
var _hot: Vector3 = Vector3.INF   # the flame's working point last frame (local; INF off the steel)
var _oxide := Color(0.05, 0.045, 0.045)   # a torch-cut face: dark oxide, matt


## Builds the bar on `door`'s gap, its leaf half under `leaf` (the turning node).
func build(leaf: Node3D) -> void:
	name = "WeldBar"
	_steel = StandardMaterial3D.new()   # mill-scaled flat bar (fully metallic it read black in the dark archive)
	_steel.albedo_color = Color(0.36, 0.345, 0.32)
	_steel.roughness = 0.62
	_steel.metallic = 0.35
	# mill scale and pitting: blotchy albedo and roughness, mapped by position (no stretching)
	var scale := FastNoiseLite.new()
	scale.frequency = 0.04
	scale.fractal_octaves = 4
	var blotch := NoiseTexture2D.new()
	blotch.noise = scale
	blotch.width = 256
	blotch.height = 256
	blotch.color_ramp = Gradient.new()
	blotch.color_ramp.set_color(0, Color(0.62, 0.58, 0.54))
	blotch.color_ramp.set_color(1, Color(1.0, 0.97, 0.92))
	_steel.albedo_texture = blotch
	_steel.roughness_texture = blotch
	_steel.uv1_triplanar = true
	_steel.uv1_scale = Vector3(6, 6, 6)
	var h := Y1 - Y0
	var mid := (Y0 + Y1) * 0.5
	var depth := FACE_X - BACK_X
	frame_half = _box(self, Vector3(depth, h, (KERF_Z - KERF_W * 0.5) - FRAME_END_Z), Vector3((FACE_X + BACK_X) * 0.5, mid, (FRAME_END_Z + KERF_Z - KERF_W * 0.5) * 0.5), _steel)
	frame_half.name = "FrameHalf"
	var leaf_len := LEAF_END_Z - (KERF_Z + KERF_W * 0.5)
	leaf_half = _box(self, Vector3(depth, h, leaf_len), Vector3((FACE_X + BACK_X) * 0.5, mid, (LEAF_END_Z + KERF_Z + KERF_W * 0.5) * 0.5), _steel)
	leaf_half.name = "LeafHalf"
	_spot = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.011
	disc.bottom_radius = 0.011
	disc.height = 0.0006
	disc.radial_segments = 16
	disc.rings = 1
	_spot.mesh = disc
	_spot.rotation_degrees.z = 90.0   # flat on the bar's face
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.2, 0.18, 0.17)
	hot.emission_enabled = true
	hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hot.albedo_color.a = 0.0   # only its glow shows: a soft patch, not a sticker
	hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spot.material_override = hot
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spot.visible = false
	_spot.set_meta("qa_embed_ok", true)
	add_child(_spot)
	_beads(frame_half, FRAME_END_Z, -1.0)
	_beads(leaf_half, LEAF_END_Z, 1.0)
	var row_h := h / ROWS
	for i in ROWS:
		var y := Y0 + row_h * (i + 0.5)
		var mat := _steel.duplicate() as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.0
		var cell := _box(self, Vector3(depth, row_h, KERF_W), Vector3((FACE_X + BACK_X) * 0.5, y, KERF_Z), mat)
		cell.name = "Kerf%d" % i
		cells.append(cell)
		heat.append(0.0)
		_cut_heat.append(0.0)
		cut.append(false)
		for side in [-1.0, 1.0]:   # each half's face onto the kerf (a skin over its end, it glows)
			var em := _steel.duplicate() as StandardMaterial3D
			em.normal_enabled = true   # the drag lines a cutting torch leaves down its face
			em.normal_texture = _striations()
			em.normal_scale = 0.8
			em.emission_enabled = true
			em.emission_energy_multiplier = 0.0
			var z: float = KERF_Z + side * (KERF_W * 0.5 + 0.0006)
			var half := frame_half if side < 0.0 else leaf_half
			var edge := _box(half, Vector3(depth + 0.0004, row_h, 0.0012), Vector3((FACE_X + BACK_X) * 0.5, y, z) - half.position, em)
			_edges.append(edge)
			_edge_heat.append(0.0)
			_tint.append(0.0)
	# dross: a few beads of re-solidified steel hang under the cut on each side (shown once cut)
	for side in [-1.0, 1.0]:
		var half := frame_half if side < 0.0 else leaf_half
		for k in 2:
			var blob := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.0028 + 0.0012 * k
			sph.height = sph.radius * 2.4
			sph.radial_segments = 8
			sph.rings = 4
			blob.mesh = sph
			blob.material_override = _steel
			blob.position = Vector3(BACK_X + 0.006 + 0.007 * k, Y0 - 0.0015, KERF_Z + side * (KERF_W * 0.5 + 0.002)) - half.position
			blob.visible = false
			blob.name = "Dross"
			blob.set_meta("qa_embed_ok", true)
			half.add_child(blob)
	# the leaf half goes with the leaf, kept where it is (this node and the leaf are both the door's
	# children; this one is not moved in it)
	var at := Transform3D(Basis(), leaf_half.position)
	remove_child(leaf_half)
	leaf.add_child(leaf_half)
	leaf_half.transform = leaf.transform.affine_inverse() * transform * at


## Where the slag lands: the archive floor under the bar (found once the door is in the world).
func find_floor() -> void:
	if _floor_known or not is_inside_tree():
		return
	_floor_known = true
	var space := get_world_3d().direct_space_state
	var from := to_global(Vector3(FACE_X + 0.05, Y0 - 0.05, KERF_Z))
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0)
	var hit := space.intersect_ray(q)
	_floor_y = to_local(hit["position"]).y if not hit.is_empty() else 0.0


## The flame (world; INF when unlit) plays on the bar for `game_dt` game seconds.
## The row the flame works on next, as a world height: the first one still whole from the top down
## (the torch crawls down the kerf as each row gives way). INF when it is through.
func next_row_y() -> float:
	for i in range(cells.size() - 1, -1, -1):
		if not cut[i]:
			return to_global(Vector3(0, cells[i].position.y, 0)).y
	return INF


func burn(flame: Vector3, game_dt: float) -> void:
	var p := to_local(flame) if flame != Vector3.INF else Vector3.INF
	if p != Vector3.INF and p.x - FACE_X > FLAME:
		p = Vector3.INF   # held off the bar: its flame touches nothing
	var hot := p
	if p != Vector3.INF:   # its working point: a little ahead of the nozzle, never past the steel
		hot.x = maxf(p.x - AHEAD, FACE_X)
	_hot = hot
	var before := heat.duplicate()
	var share := {}   # row -> its share of the heat: the whole rows from the top down
	for i in range(cells.size() - 1, -1, -1):
		if not cut[i] and share.size() < SEL.size():
			share[i] = SEL[share.size()]
	for i in cells.size():
		if cut[i]:
			_cut_heat[i] = maxf(_cut_heat[i] - COOL * game_dt, 0.0)
			continue
		var w := 0.0
		if p != Vector3.INF:
			var column := 1.0 - clampf((Vector2(hot.x - FACE_X, hot.z - KERF_Z).length() - NEAR) / (REACH - NEAR), 0.0, 1.0)
			var level := 1.0 - clampf((absf(hot.y - cells[i].position.y) - Y_NEAR) / (Y_REACH - Y_NEAR), 0.0, 1.0)
			w = column * level * float(share.get(i, 0.0))
		var lap := 0.0
		for n in [i - 1, i + 1]:
			if n >= 0 and n < cells.size():
				lap += (_cut_heat[n] if cut[n] else before[n]) - before[i]
		heat[i] = clampf(before[i] + (RATE * w + COND * lap - COOL * before[i]) * game_dt, 0.0, 1.0)
		if heat[i] >= 1.0:
			_cut_heat[i] = 1.0
			_cut_cell(i)
	# the halves' faces onto the kerf glow with the cells beside them, and with the flame on them
	for i in _edges.size():
		var row := i / 2
		var near_heat := heat[row] if not cut[row] else 0.0
		if p != Vector3.INF and cut[row]:
			var f := to_local(_edges[i].global_position)
			near_heat = 0.8 * (1.0 - clampf((hot.distance_to(f) - NEAR) / (REACH - NEAR), 0.0, 1.0))
		_edge_heat[i] = maxf(near_heat, _edge_heat[i] - FADE * game_dt)
		_tint[i] = maxf(_tint[i], smoothstep(0.3, 0.9, _edge_heat[i]))
	# the face under the flame heats where it plays (it moves with the flame, cooling as it goes)
	var on_face := p != Vector3.INF and gap(flame) < FLAME
	_spot_heat = clampf(_spot_heat + (0.5 if on_face else -0.25) * game_dt, 0.0, 0.8)
	if on_face:
		var at := to_local(last_point)
		_spot.position = Vector3(FACE_X + 0.0004, at.y, at.z)
	_spot.visible = _spot_heat > 0.02
	_show_dross()
	_glow(_spot.material_override as StandardMaterial3D, _spot_heat)
	_show()


## The last of the kerf gives (the freed leaf's weight on it): every cell still whole is cut now,
## its slag dropping. True when there was any left.
func snap_rest() -> bool:
	var any := false
	for i in cells.size():
		if not cut[i]:
			heat[i] = 0.7
			_cut_cell(i)
			_edge_heat[i * 2] = 0.7   # its faces torn hot, to cool like the rest
			_edge_heat[i * 2 + 1] = 0.7
			_tint[i * 2] = maxf(_tint[i * 2], 0.7)
			_tint[i * 2 + 1] = maxf(_tint[i * 2 + 1], 0.7)
			any = true
	_show()
	return any


## As an earlier night left it: cut through, the faces cold and dark, the slag cold on the floor.
func pose_cut() -> void:
	for i in cells.size():
		if not cut[i]:
			cut[i] = true
			cells[i].visible = false
	for i in _edges.size():
		_edge_heat[i] = 0.0
		_tint[i] = 1.0
	_show_dross()
	var rng := RandomNumberGenerator.new()
	rng.seed = 49
	for i in cells.size():   # where each cell's slag fell (the same throw as a live cut's)
		var from := cells[i].position + Vector3(KERF_W * 0.5 + 0.004, 0, 0)
		var vel := Vector3(rng.randf_range(0.25, 0.45), rng.randf_range(-0.05, 0.1), rng.randf_range(-0.12, 0.12))
		var fall := (vel.y + sqrt(vel.y * vel.y + 2.0 * GRAVITY * (from.y - SILL_Y))) / GRAVITY
		var at := from + Vector3(vel.x, 0, vel.z) * fall
		at.y = _ground_at(at) + SLAG_R * 0.4
		var drop := _make_slag(at)
		drop["rest"] = true
		drop["cold"] = true
		_splat(drop["mesh"] as MeshInstance3D, vel)
		_settle(drop, 0.0)
	_show()


func _show_dross() -> void:
	for half in [frame_half, leaf_half]:
		for n in (half as Node).get_children():
			if n.name.begins_with("Dross"):
				(n as Node3D).visible = cut[0]   # the bottom row is the last way through


func severed() -> bool:
	return not cut.has(false)


## How far the flame (world) is from the bar's metal still standing (INF when unlit); the nearest
## point is kept in last_point (world). The leaf half counts only while the leaf is shut.
func gap(flame: Vector3) -> float:
	if flame == Vector3.INF or severed():
		return INF   # (through: nothing left to cut, the flame passes through the kerf)
	var best := INF
	var parts: Array[MeshInstance3D] = [frame_half, leaf_half]
	for i in cells.size():
		if not cut[i]:
			parts.append(cells[i])
	for box in parts:
		var half := (box.mesh as BoxMesh).size * 0.5
		var q := box.global_transform.affine_inverse() * flame
		var on := q.clamp(-half, half)
		var d := (box.global_transform * on).distance_to(flame)
		if d < best:
			best = d
			last_point = box.global_transform * on
	return best


func _process(delta: float) -> void:
	for drop in _slag:
		if bool(drop.get("rest", false)):
			_settle(drop, delta)
			continue
		var mesh := drop["mesh"] as MeshInstance3D
		var vel := drop["vel"] as Vector3
		vel.y -= GRAVITY * delta
		var pos := mesh.position + vel * delta
		var ground := _ground_at(pos)
		if pos.y <= ground + SLAG_R * 0.4:   # it lands and splats where it falls, spread along its throw
			pos.y = ground + SLAG_R * 0.4
			drop["rest"] = true
			_splat(mesh, vel)
		mesh.position = pos
		drop["vel"] = vel
		_settle(drop, delta)


func _splat(mesh: MeshInstance3D, vel: Vector3) -> void:
	var along := Vector2(vel.x, vel.z).length()
	mesh.rotation.y = atan2(vel.x, vel.z) + PI * 0.5
	mesh.scale = Vector3(1.3 + along * 1.2, 0.35, 1.1)


func _ground_at(p: Vector3) -> float:
	return maxf(_floor_y, SILL_Y) if p.x < SILL_X else _floor_y


func _cut_cell(i: int) -> void:
	find_floor()
	cut[i] = true
	cells[i].visible = false
	var at := cells[i].position + Vector3(KERF_W * 0.5 + 0.004, 0, 0)
	var drop := _make_slag(at)
	# it leaves the kerf with the flame's push behind it (out of the gap, into the room), and falls
	drop["vel"] = Vector3(randf_range(0.25, 0.45), randf_range(-0.05, 0.1), randf_range(-0.12, 0.12))


func _make_slag(at: Vector3) -> Dictionary:
	var mesh := MeshInstance3D.new()
	var s := SphereMesh.new()
	var size := 0.6 + 0.8 * fposmod(at.x * 731.0 + at.z * 197.0, 1.0)   # no two the same
	s.radius = SLAG_R * size
	s.height = SLAG_R * 2.0 * size
	s.radial_segments = 8
	s.rings = 4
	mesh.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.15, 0.11)   # cold: rust-brown, matt
	mat.roughness = 0.8
	mat.metallic = 0.3
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.12)
	mat.emission_energy_multiplier = 4.0
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	mesh.set_meta("qa_float_ok", true)   # a 9 mm bead of slag (WorldQa: too small to judge)
	add_child(mesh)
	var drop := {"mesh": mesh, "vel": Vector3.ZERO, "t": 0.0}
	_slag.append(drop)
	return drop


## Slag cools from orange to dark grey in about three seconds, falling or lying.
func _settle(drop: Dictionary, delta: float) -> void:
	drop["t"] = float(drop["t"]) + delta
	var mat := (drop["mesh"] as MeshInstance3D).material_override as StandardMaterial3D
	var hot := 1.0 - clampf(float(drop["t"]) / 3.0, 0.0, 1.0) if not bool(drop.get("cold", false)) else 0.0
	mat.emission_energy_multiplier = 4.0 * hot * hot
	mat.emission = Color(1.0, 0.35 + 0.2 * hot, 0.08)


func _show() -> void:
	for i in cells.size():
		if not cut[i]:
			_glow(cells[i].material_override as StandardMaterial3D, _seen_heat(cells[i].position, heat[i]))
	for i in _edges.size():
		var mat := _edges[i].material_override as StandardMaterial3D
		_glow(mat, _seen_heat(to_local(_edges[i].global_position), _edge_heat[i]))
		mat.albedo_color = _steel.albedo_color.lerp(_oxide, _tint[i])
		mat.roughness = lerpf(0.62, 0.92, _tint[i])


## Steel glows white-yellow only right under the flame; a step away its heat shows no brighter than
## cherry red (the kerf's heat evens out along it, its colour does not).
func _seen_heat(at: Vector3, h: float) -> float:
	if _hot != Vector3.INF and _hot.distance_to(Vector3(FACE_X, at.y, at.z)) < NEAR + 0.01:
		return h
	return minf(h, 0.6)


## Steel by its heat: nothing below dull red (~0.25), cherry red, orange, then yellow-white.
static func _glow(mat: StandardMaterial3D, h: float) -> void:
	var c := Color(0.55, 0.04, 0.0).lerp(Color(1.0, 0.38, 0.05), smoothstep(0.3, 0.7, h))
	c = c.lerp(Color(1.0, 0.8, 0.45), smoothstep(0.75, 1.0, h))
	mat.emission = c
	mat.emission_energy_multiplier = 5.0 * smoothstep(0.22, 1.0, h)


static func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.set_meta("dynamic", true)
	parent.add_child(mi)
	return mi


static var _striae: NoiseTexture2D


static func _striations() -> NoiseTexture2D:
	if _striae == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.08
		_striae = NoiseTexture2D.new()
		_striae.noise = n
		_striae.width = 64
		_striae.height = 256   # stretched: lines down the cut
		_striae.as_normal_map = true
		_striae.bump_strength = 6.0
	return _striae


## Fillet welds where a half meets the steel it is welded to: down its end and 3 cm along its top
## and bottom edges, as rows of overlapping ripples (a bead, not a rod).
func _beads(half: MeshInstance3D, end_z: float, toward: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var ripple := SphereMesh.new()
	ripple.radius = 0.0055
	ripple.height = 0.008
	ripple.radial_segments = 10
	ripple.rings = 5
	mm.mesh = ripple
	var spots: Array[Transform3D] = []
	var x := BACK_X + 0.001   # in the corner between the bar and the surface under it
	var step := 0.0042
	var y := Y0 - 0.002
	while y <= Y1 + 0.002:   # down the end
		spots.append(Transform3D(Basis.from_scale(Vector3(0.75, 1.0, 1.0)), Vector3(x + 0.0025, y, end_z - toward * 0.003)))
		y += step
	for edge_y in [Y0 + 0.001, Y1 - 0.001]:   # along the top and bottom edges from the end, in the corner
		var z: float = end_z
		while absf(z - end_z) <= 0.03:
			spots.append(Transform3D(Basis.from_scale(Vector3(0.75, 0.5, 1.0)), Vector3(x + 0.0015, edge_y + signf(edge_y - (Y0 + Y1) * 0.5) * 0.0028, z)))
			z += step * -toward
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var beads := MultiMeshInstance3D.new()
	beads.name = "Beads"
	beads.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.19, 0.19)
	mat.metallic = 0.6
	mat.roughness = 0.62
	beads.material_override = mat
	beads.set_meta("qa_embed_ok", true)   # fused into the bar and the steel under it
	# in the half's space (the half is centred on its box)
	beads.position = -half.position
	half.add_child(beads)
