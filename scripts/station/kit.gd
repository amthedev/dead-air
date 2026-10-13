class_name Kit
extends RefCounted
## CC0 models from Poly Haven (tools/polyhaven.py → assets/models/cc0/<id>/<id>.gltf).
##   Kit.place(parent, "metal_tool_chest", pos, yaw)        whole model, standing on its base
##   Kit.piece(parent, "modular_factory_facade", "wall_standard_standard_01", pos, yaw)
##       one named piece of a modular kit, placed by its own pivot (the kit's layout is ignored)
## Pieces keep their PBR materials and cast shadows; they can be QA-tagged like builder meshes.

const ROOT := "res://assets/models/cc0/%s/%s.gltf"

static var _scenes: Dictionary = {}
static var _pieces: Dictionary = {}   # "kit/piece" -> MeshInstance3D template
static var _names: Dictionary = {}    # kit -> {piece name: true}


static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		_scenes[id] = load(ROOT % [id, id])
	return _scenes[id]


## Instances the whole model with its base at `pos` (y = floor) and turned by `yaw_deg`.
## `centered` puts the middle of the model's footprint on `pos` (for models whose origin is off the mesh).
static func place(parent: Node, id: String, pos: Vector3, yaw_deg: float = 0.0, scale: float = 1.0, tag: String = "prop", centered: bool = false) -> Node3D:
	var node := scene(id).instantiate() as Node3D
	node.rotation_degrees.y = yaw_deg
	node.scale = Vector3.ONE * scale
	parent.add_child(node)
	node.position = pos
	var box := _local_aabb(node)
	node.position.y += -box.position.y * scale   # stand on the floor
	if centered:
		var mid := node.basis * (box.get_center() * Vector3(1, 0, 1))
		node.position -= mid
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa", tag)
	return node


## One piece of a modular kit, placed so its pivot sits at `pos`.
static func piece(parent: Node, kit: String, name: String, pos: Vector3, yaw_deg: float = 0.0, tag: String = "prop") -> MeshInstance3D:
	var key := kit + "/" + name
	if not _pieces.has(key):
		var root := scene(kit).instantiate()
		var found := root.find_child(name, true, false) as MeshInstance3D
		assert(found != null, "piece %s not in %s" % [name, kit])
		var copy := MeshInstance3D.new()
		copy.mesh = found.mesh
		for s in found.get_surface_override_material_count():
			copy.set_surface_override_material(s, found.get_surface_override_material(s))
		_pieces[key] = copy
		root.free()
	var mi := (_pieces[key] as MeshInstance3D).duplicate() as MeshInstance3D
	mi.rotation_degrees.y = yaw_deg
	mi.position = pos
	mi.set_meta("qa", tag)
	parent.add_child(mi)
	return mi


## True when a modular kit has a piece with this name (window and door inserts are optional).
static func has_piece(kit: String, name: String) -> bool:
	if not _names.has(kit):
		var root := scene(kit).instantiate()
		var names := {}
		for n in root.find_children("*", "MeshInstance3D", true, false):
			names[n.name] = true
		_names[kit] = names
		root.free()
	return (_names[kit] as Dictionary).has(name)


## Size of a model or piece, for layout.
static func size(id: String) -> Vector3:
	var node := scene(id).instantiate() as Node3D
	var s := _local_aabb(node).size
	node.free()
	return s


## A scene's own bounds (unscaled, in its root's space).
static func size_of_scene(scene: PackedScene) -> AABB:
	var node := scene.instantiate() as Node3D
	var box := _local_aabb(node)
	node.free()
	return box


## A cross-section of a model along its X (its long axis), `frac` of the way from its −X end: the
## middle of the vertices within 1.5 % of its length of there, and their half-width (the radius
## of a handle there), in the model's own unscaled space.
static func section(root: Node3D, frac: float) -> Dictionary:
	var box := _local_aabb(root)
	var x := box.position.x + box.size.x * frac
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if absf(v.x - x) < box.size.x * 0.015:
					lo = lo.min(v)
					hi = hi.max(v)
	if lo.x == INF:
		return {"center": Vector3(x, box.get_center().y, box.get_center().z), "radius": 0.0}
	return {"center": Vector3(x, (lo.y + hi.y) * 0.5, (lo.z + hi.z) * 0.5), "radius": ((hi.y - lo.y) + (hi.z - lo.z)) * 0.25}


static func _local_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
