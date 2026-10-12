class_name StationBuilder
extends RefCounted
## Greybox kit for the RK-7 station (ART_BIBLE §3/§5): concrete shell with a painted lower band,
## walls with door gaps and collision, caged bulbs and sodium emergency lamps.
## Phase 3 swaps the procedural materials for CC0 PBR textures; the geometry API stays.

const WALL_T := 0.2
const HEIGHT := 3.0
const BAND := 1.2
const WARM_BULB := Color(1.0, 0.68, 0.40)
const SODIUM := Color(1.0, 0.42, 0.12)

static var _mats: Dictionary = {}


static func concrete(wet: bool = false) -> StandardMaterial3D:
	var key := "concrete_wet" if wet else "concrete"
	if _mats.has(key):
		return _mats[key]
	var base := Color(0.33, 0.33, 0.32) if wet else Color(0.46, 0.46, 0.44)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 7
	noise.fractal_gain = 0.6
	var ramp := Gradient.new()
	ramp.set_color(0, base.darkened(0.16))
	ramp.set_color(1, base.lightened(0.06))
	var albedo := NoiseTexture2D.new()
	albedo.width = 512
	albedo.height = 512
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = ramp
	var bump := FastNoiseLite.new()
	bump.noise_type = FastNoiseLite.TYPE_CELLULAR
	bump.frequency = 0.06
	var normal := NoiseTexture2D.new()
	normal.width = 512
	normal.height = 512
	normal.seamless = true
	normal.as_normal_map = true
	normal.bump_strength = 2.5
	normal.noise = bump
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.normal_enabled = true
	mat.normal_texture = normal
	mat.normal_scale = 0.6
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.45
	mat.roughness = 0.92
	if wet:
		var wet_noise := FastNoiseLite.new()
		wet_noise.frequency = 0.008
		var wet_ramp := Gradient.new()
		wet_ramp.set_color(0, Color(0.2, 0.2, 0.2))
		wet_ramp.set_color(1, Color(0.95, 0.95, 0.95))
		var rough := NoiseTexture2D.new()
		rough.seamless = true
		rough.noise = wet_noise
		rough.color_ramp = wet_ramp
		mat.roughness_texture = rough
		mat.roughness = 1.0
	_mats[key] = mat
	return mat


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
	box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, -0.1, center.y), concrete(wet_floor), true)
	box(parent, Vector3(rect.size.x, 0.2, rect.size.y), Vector3(center.x, height + 0.1, center.y), concrete(), true)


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
		box(parent, size, pos, concrete(), true)
		if p[2] <= 0.0:
			for side in ([-1, 1] if band_side == 0 else [band_side]):
				var off: float = (WALL_T * 0.5 + 0.005) * side
				var bsize := Vector3(length, BAND, 0.01) if axis == "x" else Vector3(0.01, BAND, length)
				var bpos := Vector3(mid, BAND * 0.5, fixed + off) if axis == "x" else Vector3(fixed + off, BAND * 0.5, mid)
				box(parent, bsize, bpos, paint(Color(0.19, 0.25, 0.23)))


## Caged incandescent bulb hanging from the ceiling. Returns the light so the station can switch it.
static func bulb(parent: Node, pos: Vector3, energy: float = 1.4, light_range: float = 6.5) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = WARM_BULB
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.4
	light.shadow_enabled = true
	light.light_size = 0.05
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
