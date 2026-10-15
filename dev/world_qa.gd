class_name WorldQa
extends RefCounted
## Checks every 3D object of a world (Allan: "check every 3D object: is it floating, or clashing
## with another?"). Every mesh gets a trimesh collider, then for each object:
##   FLOAT    nothing under its footprint within 4 cm, and nothing beside or above holds it
##            (wall-mounted and hanging things are fine)
##   OVERHANG a small object whose centre has nothing under it, resting on one side only
##   CLASH    it interpenetrates another object (its shrunken convex hull meets the other's
##            triangles). Structure meeting structure (wall corners, pilasters, beams, pipe joints)
##            and bases set a little into what carries them are not clashes.
## An object is a direct child of the world root; `qa_attach` (meta) joins a part to its owner,
## `qa_float_ok` / `qa_embed_ok` mark deliberate exceptions.
## Use: prepare(root), wait two physics frames, then problems().

const LAYER := 1 << 19
const TOLERANCE := 0.04
const SHRINK := 0.86
const ARCH := ["wall", "column", "beam", "frame", "pipe"]

var _objects: Array[Dictionary] = []   # {name, node, meshes, aabb, bodies}
var _body_owner: Dictionary = {}       # body RID -> object index
var _world: World3D
var lines: Array[String] = []


# ---------------------------------------------------------------- objects

## An object is a direct child of the set (a placed model, a builder slab, a building, a console)
## with meshes in this world. Big terrain pieces are kept (they support others) but not judged.
func _collect(root: Node3D) -> void:
	var attached: Array[Node3D] = []
	for child in root.get_children():
		var n := child as Node3D
		if n == null or not n.visible or n is Camera3D or n is Light3D or n is GPUParticles3D or n is Label3D:
			continue
		if n.has_meta("qa_attach"):   # part of another object (a collar on its pipe, a rod on its duct)
			attached.append(n)
			continue
		var meshes: Array[MeshInstance3D] = []
		if n is MeshInstance3D:
			meshes.append(n as MeshInstance3D)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			meshes.append(mi as MeshInstance3D)
		meshes = meshes.filter(func(mi: MeshInstance3D) -> bool:
			return mi.mesh != null and mi.is_visible_in_tree() and mi.get_world_3d() == _world)
		if meshes.is_empty():
			continue
		var box := AABB()
		for k in meshes.size():
			var b := (meshes[k].global_transform * meshes[k].get_aabb()).abs()
			box = b if k == 0 else box.merge(b)
		_objects.append({"name": _label(n), "node": n, "meshes": meshes, "aabb": box, "bodies": [],
			"tag": str(n.get_meta("qa", meshes[0].get_meta("qa", "")))})
	for n in attached:   # a mesh, or a group of them (the chain on the rail yard's gate)
		var owner: Node = n.get_meta("qa_attach")
		var parts: Array[Node] = [n]
		if not n is MeshInstance3D:
			parts = n.find_children("*", "MeshInstance3D", true, false)
		for o in _objects:
			if o["node"] != owner:
				continue
			for part in parts:
				var mi := part as MeshInstance3D
				if mi.mesh != null and mi.get_world_3d() == _world:
					(o["meshes"] as Array).append(mi)
					o["aabb"] = (o["aabb"] as AABB).merge((mi.global_transform * mi.get_aabb()).abs())


func _label(n: Node) -> String:
	var src := n.scene_file_path.get_file().get_basename() if n.scene_file_path != "" else ""
	if src == "" and n is MeshInstance3D and (n as MeshInstance3D).mesh is BoxMesh:
		src = "box %s" % ((n as MeshInstance3D).mesh as BoxMesh).size.snapped(Vector3.ONE * 0.01)
	var where := "%s[%s]@%s" % [n.name, src, (n as Node3D).global_position.snapped(Vector3.ONE * 0.01)]
	if str(n.name).begins_with("@") and n.get_parent():   # unnamed: say whose it is
		where += " in %s" % n.get_parent().name
		if n.get_child_count() > 0:
			where += " holding %s" % n.get_child(0).name
	return where


func _is_terrain(o: Dictionary) -> bool:
	var s := (o["aabb"] as AABB).size
	return (s.x > 12.0 and s.z > 12.0) or (s.x > 25.0 or s.z > 25.0)


func _build_colliders() -> void:
	for i in _objects.size():
		var o: Dictionary = _objects[i]
		for mi in o["meshes"]:
			var shape := (mi as MeshInstance3D).mesh.create_trimesh_shape()
			if shape == null:
				continue
			var body := StaticBody3D.new()
			body.collision_layer = LAYER
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			(mi as MeshInstance3D).add_child(body)
			(o["bodies"] as Array).append(body.get_rid())
			_body_owner[body.get_rid()] = i


# ---------------------------------------------------------------- support

func _ray(from: Vector3, to: Vector3, exclude: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, LAYER, exclude)
	q.hit_back_faces = true
	return _world.direct_space_state.intersect_ray(q)


func _support(i: int) -> String:
	var o: Dictionary = _objects[i]
	if _is_terrain(o) or (o["node"] as Node).has_meta("qa_float_ok"):
		return "ok"   # terrain, or meant to hang in the air (the bag in the frozen frame)
	var box: AABB = o["aabb"]
	var bottom := box.position.y
	var ex: Array = o["bodies"]
	var c := box.get_center()
	# A 5×5 grid of rays under the footprint, from just above the object's top (a ray that starts
	# inside another mesh never sees it): anything met at or above its bottom (minus 4 cm) holds it,
	# whether it rests on it or is set into it.
	var start := box.end.y + 0.02
	var held := 0
	var held_x := [false, false, false, false, false]
	var held_z := [false, false, false, false, false]
	var centre_held := false
	var best_gap := INF
	for gx in 5:
		for gz in 5:
			var x := box.position.x + box.size.x * (0.1 + 0.2 * gx)
			var z := box.position.z + box.size.z * (0.1 + 0.2 * gz)
			var hit := _ray(Vector3(x, start, z), Vector3(x, bottom - 6.0, z), ex)
			var gap := bottom - (hit["position"] as Vector3).y if not hit.is_empty() else INF
			best_gap = minf(best_gap, gap)
			if gap <= TOLERANCE:
				held += 1
				held_x[gx] = true
				held_z[gz] = true
				if gx == 2 and gz == 2:
					centre_held = true
	if not centre_held and _attached(box, c, ex):
		return "ok"   # fixed to a wall, hung from the ceiling
	if held > 0:
		var small := maxf(box.size.x, box.size.z) < 3.0
		# Resting on its rim or legs counts: support on both sides of the centre, both ways.
		var spread: bool = (held_x[0] or held_x[1]) and (held_x[3] or held_x[4]) and (held_z[0] or held_z[1]) and (held_z[3] or held_z[4])
		if small and not centre_held and not spread and held < 13 and box.size.y > 0.3:
			lines.append("OVERHANG %s  (%d/25 points rest on something)" % [o["name"], held])
			return "overhang"
		return "ok"
	lines.append("FLOAT %s  gap=%s" % [o["name"], "void" if best_gap == INF else "%.2f m" % best_gap])
	return "float"


# ---------------------------------------------------------------- clashes

func _clashes() -> int:
	var count := 0
	var space := _world.direct_space_state
	for i in _objects.size():
		var a: Dictionary = _objects[i]
		for j in range(i + 1, _objects.size()):
			var b: Dictionary = _objects[j]
			var inter := (a["aabb"] as AABB).intersection(b["aabb"])
			if inter.size.x < 0.03 or inter.size.y < 0.03 or inter.size.z < 0.03:
				continue
			# Test the smaller object's hull against the other one's triangles.
			var small := a if (a["aabb"] as AABB).get_volume() <= (b["aabb"] as AABB).get_volume() else b
			var big := b if small == a else a
			var big_index := j if small == a else i
			# A base set a little into what carries it (a kerb in the ground, a gate on the quay) is
			# how things are built, not a clash.
			var sb: AABB = small["aabb"]
			var bb: AABB = big["aabb"]
			if sb.position.y < bb.end.y and bb.end.y - sb.position.y <= 0.3 and sb.end.y > bb.end.y:
				continue
			if ARCH.has(a["tag"]) and ARCH.has(b["tag"]):
				continue   # structure meeting structure: wall corners, pilasters, beams in walls, pipe joints
			if (small["node"] as Node).has_meta("qa_embed_ok") or (big["node"] as Node).has_meta("qa_embed_ok"):
				continue   # set into it on purpose (a door in its wall, a crack on a pier)
			if _hull_hits(space, small, big_index):
				lines.append("CLASH %s  ×  %s" % [small["name"], big["name"]])
				count += 1
	return count


func _hull_hits(space: PhysicsDirectSpaceState3D, small: Dictionary, big_index: int) -> bool:
	for mi in small["meshes"]:
		var m := mi as MeshInstance3D
		var size := m.get_aabb().size
		if minf(size.x, minf(size.y, size.z)) < 0.005:
			continue   # flat cards (lit rooms, paper): no volume to clash with
		var q := PhysicsShapeQueryParameters3D.new()
		if m.mesh is BoxMesh:   # exact, shrunk in size (physics queries take no scale)
			var b := BoxShape3D.new()
			b.size = (m.mesh as BoxMesh).size * SHRINK
			q.shape = b
			q.transform = m.global_transform
		else:
			var hull := m.mesh.create_convex_shape(true, false)
			if hull == null:
				continue
			var local := m.get_aabb().get_center()
			q.shape = hull
			q.transform = m.global_transform * Transform3D(Basis().scaled(Vector3.ONE * SHRINK), local - local * SHRINK)
		q.collision_mask = LAYER
		q.exclude = small["bodies"]
		for hit in space.intersect_shape(q, 64):
			if _body_owner.get(hit["rid"], -1) == big_index:
				return true
	return false


## Wall-mounted or hanging: something touches a side or the top.
func _attached(box: AABB, c: Vector3, ex: Array) -> bool:
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
		var reach := absf((box.size * 0.5).dot(d)) + 0.06
		if not _ray(c, c + d * reach, ex).is_empty():
			return true
	return false


## The worlds the game shows: the three CCTV sets, the robot tunnel and the station.
static func build(target: String) -> Node3D:
	match target:
		"yard":
			return RailYard.new()
		"metro":
			return LinhaNorte.new()
		"aurora":
			return AuroraStreet.new()
		"tunnel":
			return TunnelSet.new()
		"station":
			return (load("res://scenes/station/station.tscn") as PackedScene).instantiate()
	return BridgeEast.new()


func prepare(root: Node3D) -> void:
	_world = root.get_world_3d()
	_collect(root)
	_build_colliders()


## Runs every check (after two physics frames) and returns one line per problem.
func problems() -> Array[String]:
	lines.clear()
	for i in _objects.size():
		_support(i)
	_clashes()
	_zfighting()
	return lines


## ZFIGHT: two visible, axis-aligned boxes with different materials whose faces lie in the same
## plane, facing the same way and overlapping: the two textures flicker as the camera moves
## (Allan: "the yellow stripes glitch, like one block inside another").
func _zfighting() -> int:
	var boxes: Array = []   # [AABB, material, label]
	for o in _objects:
		for mi in o["meshes"]:
			var m := mi as MeshInstance3D
			if not m.mesh is BoxMesh or not m.is_visible_in_tree():
				continue
			var b := m.global_transform.basis.orthonormalized()
			var aligned := true
			for axis in [b.x, b.y, b.z]:
				var v: Vector3 = axis.abs()
				aligned = aligned and maxf(v.x, maxf(v.y, v.z)) > 0.999
			if aligned:
				boxes.append([(m.global_transform * m.get_aabb()).abs(), m.material_override, m])
	var count := 0
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			if boxes[i][1] == boxes[j][1]:
				continue   # same material and world-space texture: no visible flicker
			var face := _shared_face(boxes[i][0], boxes[j][0])
			if face != "" and not _face_hidden(boxes[i][0], boxes[j][0], face, boxes):
				lines.append("ZFIGHT %s  ×  %s  (%s)" % [_label(boxes[i][2]), _label(boxes[j][2]), face])
				count += 1
	return count


## A shared face nobody can see: the space just in front of it is filled by another box (a wall's
## foot on the floor, its head against the ceiling).
func _face_hidden(a: AABB, b: AABB, face: String, boxes: Array) -> bool:
	var k := "xyz".find(face[0])
	var sign := 1.0 if face[1] == "+" else -1.0
	if face == "y-" and a.position.y < 0.002:
		return true   # facing down at or below ground level: nobody is ever under it
	var shared := a.intersection(b)
	var probe := shared.get_center()
	probe[k] = (a.end[k] if sign > 0.0 else a.position[k]) + sign * 0.003
	if not _world_bounds(boxes).has_point(probe):
		return true   # it faces out of the world, where no camera ever goes
	for other in boxes:
		var box: AABB = other[0]
		if box.has_point(probe):
			return true
	return false


var _bounds_cache: AABB
var _bounds_ready: bool = false


func _world_bounds(boxes: Array) -> AABB:
	if not _bounds_ready:
		for k in boxes.size():
			_bounds_cache = boxes[k][0] if k == 0 else _bounds_cache.merge(boxes[k][0])
		_bounds_cache = _bounds_cache.grow(-0.002)
		_bounds_ready = true
	return _bounds_cache


## "x+" etc. when the two boxes have a face in the same plane, pointing the same way, overlapping
## by more than 1 cm² ("" otherwise).
func _shared_face(a: AABB, b: AABB) -> String:
	for k in 3:
		var u := (k + 1) % 3
		var v := (k + 2) % 3
		var overlap_u := minf(a.end[u], b.end[u]) - maxf(a.position[u], b.position[u])
		var overlap_v := minf(a.end[v], b.end[v]) - maxf(a.position[v], b.position[v])
		if overlap_u * overlap_v < 0.0004 or overlap_u <= 0.0 or overlap_v <= 0.0:
			continue   # slivers under 4 cm² (two thin bands crossing at a corner) cannot be seen
		if absf(a.end[k] - b.end[k]) < 0.0015:
			return "xyz"[k] + "+"
		if absf(a.position[k] - b.position[k]) < 0.0015:
			return "xyz"[k] + "-"
	return ""


func object_count() -> int:
	return _objects.size()

