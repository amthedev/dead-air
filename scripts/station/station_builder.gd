class_name StationBuilder
extends RefCounted
## Greybox kit for the RK-7 station (ART_BIBLE §3/§5): concrete shell with a painted lower band,
## walls with door gaps and collision, caged bulbs and sodium emergency lamps.
## Phase 3 swaps the procedural materials for CC0 PBR textures; the geometry API stays.

const WALL_T := 0.2
const HEIGHT := 3.0
const BAND := 1.2
const WARM_BULB := Color(1.0, 0.77, 0.55)
const SODIUM := Color(1.0, 0.42, 0.12)

static var _mats: Dictionary = {}
## QA tag stamped on every mesh built while it is set ("wall", "beam", "lamp"...), so the station's
## --qa pass can find fixtures that clip through structure.
static var tag: String = ""


## Real PBR materials from CC0 sets in assets/textures/cc0/ (ambientCG, see docs/CREDITS.md),
## world-space triplanar so walls, floors and ceilings tile without seams or UVs.
##   wall: dark board-formed concrete · floor: worn concrete · ceiling: smooth concrete
##   band: cracked plaster painted grey-green · pipe: dark steel · hazard: striped plate · plate: diamond plate
const SURFACES := {
	# Station shell (ambientCG + Poly Haven, all CC0). metres = real-world size of one tile.
	"wall": {"set": "concrete031", "metres": 2.4, "tint": Color(0.78, 0.8, 0.8)},
	"wall_stained": {"set": "concrete_wall_003", "metres": 3.0, "tint": Color(0.62, 0.64, 0.63)},
	"wall_plaster": {"set": "preconcrete_wall_001", "metres": 4.0, "tint": Color(0.68, 0.72, 0.72)},
	"wall_block": {"set": "concrete_block_wall", "metres": 2.0, "tint": Color(1.1, 1.1, 1.08)},
	"floor": {"set": "concrete_floor_worn_001", "metres": 3.0, "tint": Color(0.8, 0.79, 0.76), "roughness": 0.92},
	"floor_wet": {"set": "concrete_floor_worn_001", "metres": 3.0, "tint": Color(0.66, 0.65, 0.63), "roughness": 0.5},
	"floor_painted": {"set": "concrete_floor_painted", "metres": 3.5, "tint": Color(0.6, 0.62, 0.6)},
	"floor_oily": {"set": "concrete_floor_damaged_01", "metres": 5.0, "tint": Color(0.75, 0.74, 0.72), "roughness": 0.7},
	# The anti-slip set's studs tiled into an obvious grid of circles across the whole room: worn,
	# oil-stained concrete instead (darker than the power room's).
	"floor_workshop": {"set": "concrete_floor_damaged_01", "metres": 4.0, "tint": Color(0.6, 0.62, 0.6), "roughness": 0.68},
	"ceiling": {"set": "brushed_concrete", "metres": 2.5, "tint": Color(0.55, 0.55, 0.54)},
	"band": {"set": "paintedplaster017", "metres": 1.6, "tint": Color(0.33, 0.43, 0.39)},
	"band_red": {"set": "peeling_painted_wall", "metres": 1.8, "tint": Color(0.75, 0.62, 0.6)},
	"pipe": {"set": "metal027", "metres": 1.0, "tint": Color(0.75, 0.78, 0.76)},
	"hazard": {"set": "paintedmetal016", "metres": 0.8, "tint": Color(0.9, 0.88, 0.8)},
	"plate": {"set": "diamondplate008c", "metres": 1.2, "tint": Color(0.7, 0.7, 0.68)},
	"furniture": {"set": "green_metal_rust", "metres": 1.0, "tint": Color(0.72, 0.8, 0.75), "roughness": 0.85},
	"rust": {"set": "rusty_painted_metal", "metres": 2.2, "tint": Color(0.8, 0.78, 0.75)},
	# City
	"asphalt": {"set": "asphalt_02", "metres": 3.0, "tint": Color(0.7, 0.7, 0.7), "roughness": 0.6},
	"ground": {"set": "road_damaged", "metres": 2.2, "tint": Color(0.75, 0.73, 0.7), "roughness": 0.6},
	"sidewalk": {"set": "concrete_tiles", "metres": 1.85, "tint": Color(0.8, 0.8, 0.78)},
	"concrete_old": {"set": "concrete_wall_003", "metres": 3.0, "tint": Color(0.55, 0.56, 0.55)},
}


static func surface(kind: String) -> StandardMaterial3D:
	var key := "surface_" + kind
	if _mats.has(key):
		return _mats[key]
	var spec: Dictionary = SURFACES[kind]
	var dir := "res://assets/textures/cc0/%s/" % spec["set"]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(dir + "color.jpg")
	mat.albedo_color = spec.get("tint", Color.WHITE)
	mat.normal_enabled = true
	mat.normal_texture = load(dir + "normal.jpg")
	mat.roughness_texture = load(dir + "roughness.jpg")
	mat.roughness = float(spec.get("roughness", 1.0))
	if ResourceLoader.exists(dir + "ao.jpg"):
		mat.ao_enabled = true
		mat.ao_texture = load(dir + "ao.jpg")
		mat.ao_light_affect = 0.4
	if ResourceLoader.exists(dir + "metal.jpg"):
		mat.metallic_texture = load(dir + "metal.jpg")
		mat.metallic = float(spec.get("metallic", 1.0))
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3.ONE / float(spec["metres"])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = mat
	return mat


## Kept for callers that want plain concrete (robot tunnel): the CC0 wall/floor surfaces.
static func concrete(wet: bool = false) -> StandardMaterial3D:
	return surface("floor_wet" if wet else "wall")


static func paint(color: Color, roughness: float = 0.7, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "paint_%s_%s_%s" % [color.to_html(), roughness, metallic]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = roughness
		mat.metallic = metallic
		_mats[key] = mat
	return _mats[key]


static func emissive(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if tag != "":
		mi.set_meta("qa", tag)
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		shape.shape = b
		body.add_child(shape)
		mi.add_child(body)
	return mi


static func cylinder(parent: Node, radius: float, length: float, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if tag != "":
		mi.set_meta("qa", tag)
	parent.add_child(mi)
	return mi


## Floor and ceiling slabs for a rectangle (x0, z0, x1, z1).
## `hole` (x/z rect) leaves an opening in the floor (the workshop's lift shaft).
static func room_shell(parent: Node, rect: Rect2, height: float = HEIGHT, wet_floor: bool = false, floor_kind: String = "", hole: Rect2 = Rect2()) -> void:
	var center := rect.get_center()
	var kind := floor_kind if floor_kind != "" else ("floor_wet" if wet_floor else "floor")
	if hole.size == Vector2.ZERO:
		box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, -0.1, center.y), surface(kind), true)
	else:
		var x0 := rect.position.x
		var x1 := rect.end.x
		var z0 := rect.position.y
		var z1 := rect.end.y
		for r in [Rect2(x0, z0, x1 - x0, hole.position.y - z0), Rect2(x0, hole.end.y, x1 - x0, z1 - hole.end.y),
				Rect2(x0, hole.position.y, hole.position.x - x0, hole.size.y), Rect2(hole.end.x, hole.position.y, x1 - hole.end.x, hole.size.y)]:
			var piece: Rect2 = r
			if piece.size.x > 0.001 and piece.size.y > 0.001:
				var c := piece.get_center()
				box(parent, Vector3(piece.size.x, 0.2, piece.size.y), Vector3(c.x, -0.1, c.y), surface(kind), true)
	box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, height + 0.1, center.y), surface("ceiling"), true)


## A straight wall. axis "x": runs along X at z = `fixed`; axis "z": runs along Z at x = `fixed`.
## doors: [{"at": center, "width": w, "height": h}]. `band_side` (+1/−1/0) paints the lower band
## on that side of the wall (0 = both).
static func wall(parent: Node, axis: String, fixed: float, from: float, to: float, doors: Array = [], band_side: int = 0, kind: String = "wall", band_kind: String = "band") -> void:
	tag = "wall"
	var cuts: Array = []
	for d in doors:
		cuts.append([float(d["at"]) - float(d["width"]) * 0.5, float(d["at"]) + float(d["width"]) * 0.5, float(d.get("height", 2.15))])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cursor := from
	var pieces: Array = []   # [start, end, bottom, top]
	for c in cuts:
		if c[0] > cursor:
			pieces.append([cursor, c[0], 0.0, HEIGHT])
		pieces.append([c[0], c[1], c[2], HEIGHT])   # lintel over the door
		cursor = c[1]
	if cursor < to:
		pieces.append([cursor, to, 0.0, HEIGHT])
	for p in pieces:
		var length: float = p[1] - p[0]
		var mid: float = (p[0] + p[1]) * 0.5
		var h: float = p[3] - p[2]
		var y: float = p[2] + h * 0.5
		var size := Vector3(length, h, WALL_T) if axis == "x" else Vector3(WALL_T, h, length)
		var pos := Vector3(mid, y, fixed) if axis == "x" else Vector3(fixed, y, mid)
		box(parent, size, pos, surface(kind), true)
		if p[2] <= 0.0:
			for side in ([-1, 1] if band_side == 0 else [band_side]):
				var off: float = (WALL_T * 0.5 + 0.005) * side
				var bsize := Vector3(length, BAND, 0.01) if axis == "x" else Vector3(0.01, BAND, length)
				var bpos := Vector3(mid, BAND * 0.5, fixed + off) if axis == "x" else Vector3(fixed + off, BAND * 0.5, mid)
				box(parent, bsize, bpos, surface(band_kind))
	tag = ""


## One side of a wall that two rooms share, finished as the room on that side: a skin of `kind`
## over the wall's face (none for "") and the room's lower band on it, cut round the same doors (build the wall
## itself with its band on the other side only). `side` is +1/−1 as in wall().
static func lining(parent: Node, axis: String, fixed: float, from: float, to: float, doors: Array, side: int, kind: String, band_kind: String) -> void:
	tag = "wall"
	var cuts: Array = []
	for d in doors:
		cuts.append([float(d["at"]) - float(d["width"]) * 0.5, float(d["at"]) + float(d["width"]) * 0.5, float(d.get("height", 2.15))])
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pieces: Array = []   # [start, end, bottom]
	var cursor := from
	for c in cuts:
		if c[1] <= from or c[0] >= to:
			continue
		if c[0] > cursor:
			pieces.append([cursor, c[0], 0.0])
		pieces.append([maxf(c[0], from), minf(c[1], to), c[2]])   # over the door
		cursor = c[1]
	if cursor < to:
		pieces.append([cursor, to, 0.0])
	for p in pieces:
		var length: float = p[1] - p[0]
		var mid: float = (p[0] + p[1]) * 0.5
		var h: float = HEIGHT - float(p[2])
		var off: float = (WALL_T * 0.5 + 0.004) * side
		var size := Vector3(length, h, 0.008) if axis == "x" else Vector3(0.008, h, length)
		var pos := Vector3(mid, float(p[2]) + h * 0.5, fixed + off) if axis == "x" else Vector3(fixed + off, float(p[2]) + h * 0.5, mid)
		if kind != "":
			box(parent, size, pos, surface(kind))
		if float(p[2]) <= 0.0:
			var boff: float = (WALL_T * 0.5 + 0.013) * side
			var bsize := Vector3(length, BAND, 0.01) if axis == "x" else Vector3(0.01, BAND, length)
			var bpos := Vector3(mid, BAND * 0.5, fixed + boff) if axis == "x" else Vector3(fixed + boff, BAND * 0.5, mid)
			box(parent, bsize, bpos, surface(band_kind))
	tag = ""


## Light fixtures are Meshy models (playtest 1: "generic lamps"): an enamel pendant, a cast bunker
## bulkhead, an emergency box and a fluorescent batten. Each gets an emissive part where the bulb or
## glass is (the AI textures are unlit) and a real light. Positions are in the parent's space.
const PENDANT := preload("res://assets/models/props/lamp_pendant.glb")
const BULKHEAD := preload("res://assets/models/props/lamp_bulkhead.glb")
const EMERGENCY_BOX := preload("res://assets/models/props/lamp_emergency.glb")
const FLUORESCENT := preload("res://assets/models/props/lamp_fluorescent.glb")
const PENDANT_TOP := 0.315        # bulb to the top of the ceiling cup, metres (model scaled ×0.45)


static func _glow(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, energy: float, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = emissive(color, energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = scale
	mi.set_meta("glow", true)
	parent.add_child(mi)
	return mi


static func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return m


## Enamel pendant hanging from the ceiling; `pos` is the bulb. The shade throws a wide cone down
## (SpotLight, shadowed); a weak unshadowed omni lifts the ceiling. Returns the omni, which the
## station switches and flickers; the cone follows it.
static func bulb(parent: Node, pos: Vector3, energy: float = 1.4, light_range: float = 6.5) -> OmniLight3D:
	tag = "lamp"
	# The lamp hangs from a pivot at the ceiling, so a jolt swings it on its chain (Station.jolt).
	var pivot := Node3D.new()
	pivot.position = Vector3(pos.x, HEIGHT, pos.z)
	parent.add_child(pivot)
	var holder := Node3D.new()
	holder.position = Vector3(0, pos.y - HEIGHT, 0)
	pivot.add_child(holder)
	pivot.set_meta("pendant", true)
	var model := PENDANT.instantiate() as Node3D
	model.position = Vector3(0, 0.09, 0)   # model origin sits 9 cm above its bulb
	holder.add_child(model)
	_tag_meshes(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # cage wires around the bulb
	var chain := cylinder(holder, 0.006, HEIGHT - (pos.y + PENDANT_TOP), Vector3(0, PENDANT_TOP + (HEIGHT - pos.y - PENDANT_TOP) * 0.5, 0), Vector3.ZERO, paint(Color(0.12, 0.12, 0.11), 0.6, 0.7))
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := _glow(holder, _sphere(0.035), Vector3.ZERO, WARM_BULB, 9.0, Vector3(1, 1.3, 1))
	var cone := SpotLight3D.new()
	cone.light_color = WARM_BULB
	cone.light_energy = energy * 2.8
	cone.spot_range = light_range
	cone.spot_angle = 72.0
	cone.spot_angle_attenuation = 0.8
	cone.spot_attenuation = 1.3
	cone.shadow_enabled = true
	cone.light_size = 0.12          # PCSS: softer contact shadows from a real bulb size
	cone.shadow_blur = 1.5
	cone.light_volumetric_fog_energy = 1.4
	cone.position = Vector3(0, -0.06, 0)
	cone.rotation_degrees.x = -90.0
	holder.add_child(cone)
	var light := OmniLight3D.new()
	light.light_color = WARM_BULB
	light.light_energy = energy * 0.3
	light.omni_range = light_range * 0.8
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.3
	light.position = Vector3(0, -0.02, 0)
	light.set_meta("follower", cone)
	light.set_meta("glass", glass)   # the bulb glows only while its light is on (Station switches both)
	holder.add_child(light)
	tag = ""
	return light


## Cast bunker bulkhead lamp on a wall (corridors); `normal` points into the room.
static func wall_lamp(parent: Node, pos: Vector3, normal: Vector3, energy: float = 1.6) -> OmniLight3D:
	tag = "lamp"
	var holder := _wall_holder(parent, pos, normal)
	var model := BULKHEAD.instantiate() as Node3D
	model.rotation_degrees.y = 180.0          # model front is +Z; the holder looks along −Z
	model.position = Vector3(0, -0.15, -0.065)
	holder.add_child(model)
	_tag_meshes(model)
	var glass := _glow(holder, _sphere(0.07), Vector3(0, 0.0, -0.075), WARM_BULB, 5.0, Vector3(0.95, 1.35, 0.55))
	var light := OmniLight3D.new()
	light.set_meta("glass", glass)
	light.light_color = WARM_BULB
	light.light_energy = energy
	light.omni_range = 5.5
	light.omni_attenuation = 1.5
	light.shadow_enabled = true
	light.light_size = 0.1
	light.light_volumetric_fog_energy = 1.0
	light.position = Vector3(0, 0, -0.25)
	holder.add_child(light)
	tag = ""
	return light


## Fluorescent batten under the ceiling on two rods; `pos` is the tube. Flickers when old.
static func tube_light(parent: Node, pos: Vector3, length: float = 1.2) -> OmniLight3D:
	tag = "lamp"
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var model := FLUORESCENT.instantiate() as Node3D
	model.position = Vector3(0, -0.06, 0)
	holder.add_child(model)
	_tag_meshes(model)
	var rod_len := HEIGHT - pos.y - 0.1
	for x in [-0.45, 0.45]:
		cylinder(holder, 0.006, rod_len, Vector3(x, 0.1 + rod_len * 0.5, 0), Vector3.ZERO, paint(Color(0.2, 0.2, 0.2), 0.5, 0.6))
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = 0.016
	tube_mesh.bottom_radius = 0.016
	tube_mesh.height = length * 0.92
	var tube := _glow(holder, tube_mesh, Vector3(0, 0.0, 0.0), Color(0.82, 0.92, 1.0), 5.0)
	tube.rotation_degrees.z = 90.0
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.9, 1.0)
	light.light_energy = 1.3
	light.omni_range = 6.0
	light.shadow_enabled = true
	light.light_size = 0.3
	light.position = Vector3(0, -0.15, 0)
	light.set_meta("tube", tube)
	holder.add_child(light)
	tag = ""
	return light


## Emergency box on a wall with an amber lens; `normal` points into the room.
static func emergency(parent: Node, pos: Vector3, normal: Vector3, energy: float = 0.5) -> OmniLight3D:
	tag = "lamp"
	var holder := _wall_holder(parent, pos, normal)
	var model := EMERGENCY_BOX.instantiate() as Node3D
	model.rotation_degrees.y = 180.0
	model.position = Vector3(0, -0.11, -0.07)
	holder.add_child(model)
	_tag_meshes(model)
	var lens := QuadMesh.new()
	lens.size = Vector2(0.27, 0.15)
	var glow := _glow(holder, lens, Vector3(0, 0.0, -0.142), SODIUM, 3.0)
	glow.rotation_degrees.y = 180.0
	var mat := glow.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(SODIUM, 0.45)
	var light := OmniLight3D.new()
	light.light_color = SODIUM
	light.light_energy = energy
	light.omni_range = 3.4
	light.shadow_enabled = false
	light.position = Vector3(0, -0.05, -0.3)
	holder.add_child(light)
	tag = ""
	return light


static func _wall_holder(parent: Node, pos: Vector3, normal: Vector3) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = pos
	var n := (parent as Node3D).global_transform.basis * normal if parent is Node3D else normal
	holder.look_at(holder.global_position + n, Vector3.UP)
	return holder


static func _tag_meshes(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa", tag)


## Stenciled sign (Label3D) — text is a translation key resolved now and on language change.
## `pos` and `normal` are in the parent's local space; the readable face points along `normal`.
static func stencil(parent: Node, key: String, pos: Vector3, normal: Vector3, size: int = 64) -> Label3D:
	var label := Label3D.new()
	label.text = key
	label.font = UiTheme.stencil()
	label.font_size = size
	label.pixel_size = 0.004
	label.modulate = Color(0.85, 0.82, 0.7, 0.9)
	label.outline_size = 0
	label.shaded = true
	parent.add_child(label)
	label.position = pos
	var n := (parent as Node3D).global_transform.basis * normal if parent is Node3D else normal
	label.look_at(label.global_position - n, Vector3.UP)
	return label


# ---------------------------------------------------------------- set dressing

## Square concrete pilaster against a wall (breaks up long flat walls).
static func column(parent: Node, pos: Vector3, size: float = 0.32) -> void:
	tag = "column"
	box(parent, Vector3(size, HEIGHT, size), Vector3(pos.x, HEIGHT * 0.5, pos.z), surface("wall"), true)
	box(parent, Vector3(size + 0.02, BAND, size + 0.02), Vector3(pos.x, BAND * 0.5, pos.z), surface("band"))
	tag = ""


## Ceiling beam spanning `from`..`to` along an axis, hanging 0.35 m below the slab.
static func beam(parent: Node, axis: String, fixed: float, from: float, to: float) -> void:
	tag = "beam"
	var length := to - from
	var mid := (from + to) * 0.5
	var size := Vector3(length, 0.35, 0.3) if axis == "x" else Vector3(0.3, 0.35, length)
	var pos := Vector3(mid, HEIGHT - 0.175, fixed) if axis == "x" else Vector3(fixed, HEIGHT - 0.175, mid)
	box(parent, size, pos, surface("ceiling"))
	tag = ""


## A straight pipe between two points with wall brackets every ~1.5 m.
static func pipe(parent: Node, a: Vector3, b: Vector3, radius: float = 0.06) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 12
	mi.mesh = mesh
	mi.material_override = surface("pipe")
	mi.set_meta("qa", "pipe")
	parent.add_child(mi)
	mi.position = (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	mi.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	# Collars every 1.5 m, thin along the run (they used to be flat plates whatever the direction).
	var count := int(a.distance_to(b) / 1.5)
	for i in range(1, count + 1):
		var p := a.lerp(b, float(i) / (count + 1))
		var collar := box(parent, Vector3(radius * 2.6, radius * 2.6, radius * 0.8), p, surface("pipe"))
		collar.basis = Basis.looking_at(dir, up)
		collar.set_meta("qa", "pipe")
		collar.set_meta("qa_attach", mi)


## Steel door frame with hazard-striped jambs around an opening in a wall.
## `axis`/`fixed`/`at`/`width` match the wall() door spec.
static func door_frame(parent: Node, axis: String, fixed: float, at: float, width: float, height: float = 2.15) -> void:
	tag = "frame"
	var t := WALL_T + 0.08
	var jamb := 0.1
	# The jambs stand 12 mm proud into the opening and the head 12 mm below the wall's lintel: any
	# face shared with the wall's cut would flicker between the two textures (z-fighting).
	const PROUD := 0.012
	for side in [-1, 1]:
		var c: float = at + side * (width * 0.5 + jamb * 0.5 - PROUD)
		var size := Vector3(jamb, height, t) if axis == "x" else Vector3(t, height, jamb)
		var pos := Vector3(c, height * 0.5, fixed) if axis == "x" else Vector3(fixed, height * 0.5, c)
		box(parent, size, pos, surface("hazard"))
	var lt := t + 0.008   # the head stands 4 mm proud of the jambs' faces too
	var lintel := Vector3(width + jamb * 2.0, 0.12, lt) if axis == "x" else Vector3(lt, 0.12, width + jamb * 2.0)
	var lpos := Vector3(at, height + 0.06 - PROUD, fixed) if axis == "x" else Vector3(fixed, height + 0.06 - PROUD, at)
	box(parent, lintel, lpos, paint(Color(0.2, 0.22, 0.21), 0.5, 0.6))
	tag = ""


static var _grime_tex: Texture2D
static var _puddle_tex: Texture2D
static var _puddle_orm: Texture2D


## Dark damp stain projected onto a wall (or floor), `normal` pointing out of the surface.
static func grime(parent: Node, pos: Vector3, normal: Vector3, size: Vector2 = Vector2(2.0, 1.2)) -> void:
	if _grime_tex == null:
		_grime_tex = _mask_texture(7, 0.012, Color(0.08, 0.07, 0.05), 0.85, true)
	var d := Decal.new()
	d.texture_albedo = _grime_tex
	d.size = Vector3(size.x, 0.4, size.y)
	d.albedo_mix = 1.0
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	parent.add_child(d)
	d.global_position = pos
	# Decals project along their local −Y: point it into the surface.
	if absf(normal.dot(Vector3.UP)) > 0.9:
		return
	d.look_at(pos + Vector3.UP, normal)   # local +Y = normal, −Z = up: stains rise from the floor


## Wet patch on the floor: darker and glossy.
static func puddle(parent: Node, pos: Vector3, size: Vector2 = Vector2(1.4, 1.0)) -> void:
	if _puddle_tex == null:
		_puddle_tex = _mask_texture(21, 0.02, Color(0.05, 0.05, 0.05), 0.55, false)
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		img.fill(Color(1.0, 0.08, 0.0))
		_puddle_orm = ImageTexture.create_from_image(img)
	var d := Decal.new()
	d.texture_albedo = _puddle_tex
	d.texture_orm = _puddle_orm
	d.size = Vector3(size.x, 0.3, size.y)
	parent.add_child(d)
	d.global_position = pos


## Soft blotchy alpha mask from noise. `vertical` fades it out towards the top (stains rising
## from the floor).
static func _mask_texture(seed_value: int, freq: float, color: Color, strength: float, vertical: bool) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = freq
	noise.fractal_octaves = 5
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
			var dx := absf(x - size * 0.5) / (size * 0.5)
			var edge := clampf(1.0 - pow(dx, 3.0), 0.0, 1.0)
			var fade := float(y) / size if vertical else clampf(1.0 - Vector2(x - size * 0.5, y - size * 0.5).length() / (size * 0.5), 0.0, 1.0)
			var a := clampf((n - 0.35) * 2.2, 0.0, 1.0) * edge * fade * strength
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Archive shelving (built here: the Meshy attempts collapsed the open shelves when remeshed).
## Steel uprights and shelves, cardboard boxes, tape reels in sleeves and loose folders, seeded so
## each unit is different but stable between runs. `pos` is the base centre; faces +Z (local).
static func shelf_unit(parent: Node, pos: Vector3, yaw_deg: float, seed_value: int) -> void:
	tag = "shelf"
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var steel := surface("furniture")
	var w := 1.0
	var d := 0.42
	var h := 2.0
	for x in [-w * 0.5 + 0.02, w * 0.5 - 0.02]:
		for z in [-d * 0.5 + 0.02, d * 0.5 - 0.02]:
			box(root, Vector3(0.035, h, 0.035), Vector3(x, h * 0.5, z), steel)
	box(root, Vector3(w, h - 0.1, 0.01), Vector3(0, h * 0.5, -d * 0.5 + 0.005), steel)
	var cardboard := paint(Color(0.48, 0.38, 0.25), 0.95)
	var cardboard_dark := paint(Color(0.36, 0.28, 0.18), 0.95)
	var reel := paint(Color(0.12, 0.12, 0.12), 0.5, 0.3)
	var folder := paint(Color(0.62, 0.58, 0.45), 0.9)
	var levels := [0.08, 0.55, 1.02, 1.49, 1.94]
	for i in levels.size():
		box(root, Vector3(w - 0.02, 0.025, d - 0.02), Vector3(0, levels[i], 0), steel)
		if i == levels.size() - 1:
			continue
		var x := -w * 0.5 + 0.06
		while x < w * 0.5 - 0.12:
			var kind := rng.randi() % 4
			if kind <= 1:
				var bw := rng.randf_range(0.22, 0.34)
				var bh := rng.randf_range(0.22, 0.36)
				var b := box(root, Vector3(bw, bh, rng.randf_range(0.28, 0.36)), Vector3(x + bw * 0.5, levels[i] + 0.013 + bh * 0.5, rng.randf_range(-0.03, 0.03)), cardboard if kind == 0 else cardboard_dark)
				b.rotation_degrees.y = rng.randf_range(-4.0, 4.0)
				x += bw + 0.02
			elif kind == 2:
				for k in rng.randi_range(3, 6):
					var r := cylinder(root, 0.13, 0.02, Vector3(x + 0.015, levels[i] + 0.15, 0), Vector3(0, 0, 90), reel)
					r.rotation_degrees = Vector3(0, 0, 90 + rng.randf_range(-6.0, 6.0))
					x += 0.03
				x += 0.04
			else:
				var lean := rng.randf_range(8.0, 22.0)
				for k in rng.randi_range(4, 8):
					var f := box(root, Vector3(0.015, 0.3, 0.24), Vector3(x, levels[i] + 0.16, 0), folder)
					f.rotation_degrees.z = lean
					x += 0.02
				x += 0.08
	tag = ""


## Merges the static boxes and cylinders built directly under `root` into one mesh per material and
## 6 m cell (cells keep frustum and occlusion culling useful)
## (playtest perf: ~1000 draw calls in the corridor). Collision bodies are kept; QA tags survive as
## per-piece AABBs in `root`'s "qa_boxes" meta so the clipping test still sees every piece.
## Emissive meshes (bulbs, tubes, lenses) and anything flagged "dynamic" are left alone.
static func merge_static(root: Node3D) -> int:
	const CELL := 6.0
	var groups := {}   # [material, cell x, cell z] -> Array[MeshInstance3D]
	for child in root.get_children():
		var mi := child as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null or mi.has_meta("dynamic"):
			continue
		var mat := mi.material_override as BaseMaterial3D
		if mat == null or mat.emission_enabled or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var c := (mi.transform * mi.get_aabb()).get_center()
		var key := [mat, floori(c.x / CELL), floori(c.z / CELL)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	var qa: Array = root.get_meta("qa_boxes", [])
	var merged := 0
	for key in groups:
		var mat: Material = key[0]
		var parts: Array = groups[key]
		if parts.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in parts:
			var mi := p as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				st.append_from(mi.mesh, s, mi.transform)
			if mi.has_meta("qa"):
				qa.append([str(mi.get_meta("qa")), (mi.global_transform * mi.get_aabb()).abs(), mi.name])
			for body in mi.get_children():
				if body is StaticBody3D:
					var xf := (body as Node3D).global_transform
					mi.remove_child(body)
					root.add_child(body)
					(body as Node3D).global_transform = xf
			mi.queue_free()
			merged += 1
		var out := MeshInstance3D.new()
		out.mesh = st.commit()
		out.material_override = mat
		out.name = "Merged"
		root.add_child(out)
	root.set_meta("qa_boxes", qa)
	return merged
