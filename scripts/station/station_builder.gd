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


## Real PBR materials from CC0 sets in assets/textures/cc0/ (ambientCG, see docs/CREDITS.md),
## world-space triplanar so walls, floors and ceilings tile without seams or UVs.
##   wall: dark board-formed concrete · floor: worn concrete · ceiling: smooth concrete
##   band: cracked plaster painted grey-green · pipe: dark steel · hazard: striped plate · plate: diamond plate
const SURFACES := {
	"wall": {"set": "concrete031", "metres": 2.4, "tint": Color(0.78, 0.8, 0.8)},
	"floor": {"set": "concrete044d", "metres": 2.0, "tint": Color(0.62, 0.6, 0.57), "roughness": 0.92},
	"floor_wet": {"set": "concrete044d", "metres": 2.0, "tint": Color(0.5, 0.49, 0.47), "roughness": 0.55},
	"ceiling": {"set": "concrete034", "metres": 2.5, "tint": Color(0.55, 0.55, 0.53)},
	"band": {"set": "paintedplaster017", "metres": 1.6, "tint": Color(0.33, 0.43, 0.39)},
	"pipe": {"set": "metal027", "metres": 1.0, "tint": Color(0.75, 0.78, 0.76)},
	"hazard": {"set": "paintedmetal016", "metres": 0.8, "tint": Color(0.9, 0.88, 0.8)},
	"plate": {"set": "diamondplate008c", "metres": 1.2, "tint": Color(0.7, 0.7, 0.68)},
	"furniture": {"set": "metal027", "metres": 0.9, "tint": Color(0.55, 0.63, 0.58), "roughness": 0.9, "metallic": 0.25},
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
	parent.add_child(mi)
	return mi


## Floor and ceiling slabs for a rectangle (x0, z0, x1, z1).
static func room_shell(parent: Node, rect: Rect2, height: float = HEIGHT, wet_floor: bool = false) -> void:
	var center := rect.get_center()
	box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, -0.1, center.y), surface("floor_wet" if wet_floor else "floor"), true)
	box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, height + 0.1, center.y), surface("ceiling"), true)


## A straight wall. axis "x": runs along X at z = `fixed`; axis "z": runs along Z at x = `fixed`.
## doors: [{"at": center, "width": w, "height": h}]. `band_side` (+1/−1/0) paints the lower band
## on that side of the wall (0 = both).
static func wall(parent: Node, axis: String, fixed: float, from: float, to: float, doors: Array = [], band_side: int = 0) -> void:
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
		box(parent, size, pos, surface("wall"), true)
		if p[2] <= 0.0:
			for side in ([-1, 1] if band_side == 0 else [band_side]):
				var off: float = (WALL_T * 0.5 + 0.005) * side
				var bsize := Vector3(length, BAND, 0.01) if axis == "x" else Vector3(0.01, BAND, length)
				var bpos := Vector3(mid, BAND * 0.5, fixed + off) if axis == "x" else Vector3(fixed + off, BAND * 0.5, mid)
				box(parent, bsize, bpos, surface("band"))


## Caged incandescent bulb hanging from the ceiling. Returns the light so the station can switch it.
static func bulb(parent: Node, pos: Vector3, energy: float = 1.4, light_range: float = 6.5) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = WARM_BULB
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.4
	light.shadow_enabled = true
	light.light_size = 0.12          # PCSS: softer contact shadows from a real bulb size
	light.shadow_blur = 1.5
	light.light_volumetric_fog_energy = 1.2
	light.position = pos
	parent.add_child(light)
	var glass := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.055
	sphere.height = 0.11
	glass.mesh = sphere
	glass.material_override = emissive(WARM_BULB, 9.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.name = "Glass"
	light.add_child(glass)
	var cage := paint(Color(0.12, 0.12, 0.11), 0.6, 0.7)
	var cord := cylinder(light, 0.008, HEIGHT - pos.y, Vector3(0, (HEIGHT - pos.y) * 0.5, 0), Vector3.ZERO, cage)
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var a := TAU * i / 4.0
		cylinder(light, 0.004, 0.16, Vector3(cos(a), 0, sin(a)) * 0.075, Vector3.ZERO, cage)
	return light


## Caged bulkhead lamp on a wall (corridors); `normal` points into the room.
static func wall_lamp(parent: Node, pos: Vector3, normal: Vector3, energy: float = 1.6) -> OmniLight3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = pos
	var n := (parent as Node3D).global_transform.basis * normal if parent is Node3D else normal
	holder.look_at(holder.global_position + n, Vector3.UP)
	var metal := paint(Color(0.14, 0.15, 0.14), 0.55, 0.6)
	box(holder, Vector3(0.22, 0.22, 0.06), Vector3(0, 0, -0.03), metal)
	var glass := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.1
	glass.mesh = sphere
	glass.material_override = emissive(WARM_BULB, 7.0)
	glass.position = Vector3(0, 0, -0.1)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glass)
	for i in 3:
		box(holder, Vector3(0.012, 0.18, 0.012), Vector3((i - 1) * 0.06, 0, -0.15), metal)
	var light := OmniLight3D.new()
	light.light_color = WARM_BULB
	light.light_energy = energy
	light.omni_range = 5.5
	light.omni_attenuation = 1.5
	light.shadow_enabled = true
	light.light_size = 0.1
	light.light_volumetric_fog_energy = 1.0
	light.position = Vector3(0, 0, -0.25)
	holder.add_child(light)
	return light


## Fluorescent tube (workshop): cold light, flickers when the station is starved.
static func tube_light(parent: Node, pos: Vector3, length: float = 1.2) -> OmniLight3D:
	var metal := paint(Color(0.2, 0.21, 0.2), 0.5, 0.5)
	box(parent, Vector3(length + 0.1, 0.06, 0.16), pos + Vector3(0, 0.04, 0), metal)
	var tube := box(parent, Vector3(length, 0.04, 0.05), pos, emissive(Color(0.82, 0.92, 1.0), 5.0))
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.9, 1.0)
	light.light_energy = 1.3
	light.omni_range = 6.0
	light.shadow_enabled = true
	light.light_size = 0.3
	light.position = pos + Vector3(0, -0.15, 0)
	light.set_meta("tube", tube)
	parent.add_child(light)
	return light


## Sodium emergency lamp on a wall; `normal` points into the room.
static func emergency(parent: Node, pos: Vector3, normal: Vector3, energy: float = 0.5) -> OmniLight3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = pos
	var n := (parent as Node3D).global_transform.basis * normal if parent is Node3D else normal
	holder.look_at(holder.global_position + n, Vector3.UP)
	box(holder, Vector3(0.3, 0.12, 0.1), Vector3(0, 0, -0.05), paint(Color(0.15, 0.15, 0.14), 0.6, 0.4))
	box(holder, Vector3(0.24, 0.07, 0.02), Vector3(0, 0, -0.105), emissive(SODIUM, 5.0))
	var light := OmniLight3D.new()
	light.light_color = SODIUM
	light.light_energy = energy
	light.omni_range = 3.4
	light.shadow_enabled = false
	light.position = Vector3(0, -0.05, -0.3)
	holder.add_child(light)
	return light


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
	box(parent, Vector3(size, HEIGHT, size), Vector3(pos.x, HEIGHT * 0.5, pos.z), surface("wall"), true)
	box(parent, Vector3(size + 0.02, BAND, size + 0.02), Vector3(pos.x, BAND * 0.5, pos.z), surface("band"))


## Ceiling beam spanning `from`..`to` along an axis, hanging 0.35 m below the slab.
static func beam(parent: Node, axis: String, fixed: float, from: float, to: float) -> void:
	var length := to - from
	var mid := (from + to) * 0.5
	var size := Vector3(length, 0.35, 0.3) if axis == "x" else Vector3(0.3, 0.35, length)
	var pos := Vector3(mid, HEIGHT - 0.175, fixed) if axis == "x" else Vector3(fixed, HEIGHT - 0.175, mid)
	box(parent, size, pos, surface("ceiling"))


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
	parent.add_child(mi)
	mi.position = (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	mi.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	var count := int(a.distance_to(b) / 1.5)
	for i in range(1, count + 1):
		var p := a.lerp(b, float(i) / (count + 1))
		box(parent, Vector3(radius * 2.6, radius * 0.8, radius * 2.6), p, surface("pipe"))


## Steel door frame with hazard-striped jambs around an opening in a wall.
## `axis`/`fixed`/`at`/`width` match the wall() door spec.
static func door_frame(parent: Node, axis: String, fixed: float, at: float, width: float, height: float = 2.15) -> void:
	var t := WALL_T + 0.08
	var jamb := 0.1
	for side in [-1, 1]:
		var c: float = at + side * (width * 0.5 + jamb * 0.5)
		var size := Vector3(jamb, height, t) if axis == "x" else Vector3(t, height, jamb)
		var pos := Vector3(c, height * 0.5, fixed) if axis == "x" else Vector3(fixed, height * 0.5, c)
		box(parent, size, pos, surface("hazard"))
	var lintel := Vector3(width + jamb * 2.0, 0.12, t) if axis == "x" else Vector3(t, 0.12, width + jamb * 2.0)
	var lpos := Vector3(at, height + 0.06, fixed) if axis == "x" else Vector3(fixed, height + 0.06, at)
	box(parent, lintel, lpos, paint(Color(0.2, 0.22, 0.21), 0.5, 0.6))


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
