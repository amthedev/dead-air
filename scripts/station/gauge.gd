class_name Gauge
extends Node3D
## A live analogue meter laid over a console model's printed one (Allan: "things we interact with
## should be animated, not static"). A fresh dial face hides the painted needle; a real needle
## swings to `value` (0..1) on a damped spring, so it overshoots a little and settles like a
## moving-coil meter, with optional `jitter` for a live signal.
##   ROUND: pivot in the middle of a round dial (sensor, robot and power-room gauges)
##   VU:    pivot below a rectangular window (radio VU meters, camera-bank meters)

enum Style { ROUND, VU }

const FACE := Color(0.82, 0.76, 0.58)   # aged ivory, like the printed faces it replaces
const INK := Color(0.1, 0.09, 0.08)
const RED := Color(0.72, 0.12, 0.08)

var value: float = 0.0        # where the needle is going (0..1)
var jitter: float = 0.0       # live wobble amplitude (fraction of full scale)
var sweep_deg: float = 100.0  # full-scale swing
var _shown: float = 0.0
var _speed: float = 0.0
var _needle: Node3D
var _noise_t: float = 0.0
var _face_mat: StandardMaterial3D
## Lamp behind the dial: on while the meter has power.
var lit: bool = true:
	set(on):
		lit = on
		if _face_mat:
			_face_mat.emission_energy_multiplier = 0.08 if on else 0.0

static var _faces: Dictionary = {}   # Style -> ImageTexture


## `relief` (rows × cols of heights along the face normal, from dev/fit_overlays) makes the face
## a grid that follows the real, slightly dented panel, `clearance` above it; without relief it is
## a flat card.
func _init(style: Style, size: Vector2, relief: Array = [], clearance: float = 0.0) -> void:
	sweep_deg = 100.0 if style == Style.ROUND else 90.0
	var face := MeshInstance3D.new()
	face.mesh = _face_mesh(size, relief, clearance)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _face_texture(style)
	mat.roughness = 0.45
	mat.emission_enabled = true           # backlit meter: readable in a dark room
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.0
	_face_mat = mat
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	face.material_override = mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	# The needle rides just over the highest point of the face.
	var top := clearance
	for row in relief:
		for h in row:
			top = maxf(top, float(h) + clearance)
	# Pivot: the dial's centre, or just below a VU window.
	var pivot_y := 0.0 if style == Style.ROUND else -size.y * 0.42
	var length := minf(size.x, size.y) * 0.42 if style == Style.ROUND else size.y * 0.78
	_needle = Node3D.new()
	_needle.position = Vector3(0, pivot_y, top + 0.0008)
	add_child(_needle)
	var needle := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(maxf(0.0016, length * 0.035), length, 0.0008)
	needle.mesh = bar
	needle.position = Vector3(0, length * 0.5, 0)
	needle.material_override = StationBuilder.paint(INK, 0.5)
	needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_needle.add_child(needle)
	if style == Style.ROUND:
		var cap := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = length * 0.09
		disc.bottom_radius = length * 0.09
		disc.height = 0.002
		cap.mesh = disc
		cap.rotation_degrees.x = 90.0
		cap.position = Vector3(0, 0, top + 0.0014)
		cap.material_override = StationBuilder.paint(INK, 0.4, 0.6)
		add_child(cap)
	_needle.rotation.z = deg_to_rad(sweep_deg * 0.5)
	lit = true


## The face: a flat card, or a grid lifted by the measured relief.
static func _face_mesh(size: Vector2, relief: Array, clearance: float) -> Mesh:
	if relief.is_empty():
		var quad := QuadMesh.new()
		quad.size = size
		return quad
	var rows := relief.size()
	var cols := (relief[0] as Array).size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gy in rows:
		for gx in cols:
			var fx := gx / float(cols - 1)
			var fy := gy / float(rows - 1)
			st.set_uv(Vector2(fx, 1.0 - fy))
			st.add_vertex(Vector3(size.x * (fx - 0.5), size.y * (fy - 0.5), float(relief[gy][gx]) + clearance))
	for gy in rows - 1:
		for gx in cols - 1:
			var i := gy * cols + gx   # clockwise seen from the front (Godot's front faces)
			st.add_index(i)
			st.add_index(i + cols)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cols)
			st.add_index(i + cols + 1)
	st.generate_normals()
	return st.commit()


func _process(delta: float) -> void:
	_noise_t += delta
	var target := clampf(value + jitter * (sin(_noise_t * 23.0) * 0.6 + sin(_noise_t * 37.0) * 0.4), 0.0, 1.0)
	# Damped spring: a little overshoot, then it settles.
	_speed += (target - _shown) * 90.0 * delta
	_speed *= exp(-11.0 * delta)
	_shown = clampf(_shown + _speed * delta, -0.03, 1.03)
	_needle.rotation.z = deg_to_rad(sweep_deg * (0.5 - _shown))


## Dial faces are drawn once per style: ivory card, black scale, red zone at the top end.
static func _face_texture(style: Style) -> ImageTexture:
	if _faces.has(style):
		return _faces[style]
	var w := 256
	var h := 256 if style == Style.ROUND else 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var centre := Vector2(w * 0.5, h * 0.5) if style == Style.ROUND else Vector2(w * 0.5, h * 0.92)
	var radius := w * 0.5 - 2.0
	for y in h:
		for x in w:
			var p := Vector2(x, y)
			var inside := style == Style.VU or p.distance_to(Vector2(w * 0.5, h * 0.5)) <= radius
			if not inside:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var shade := 1.0 - 0.18 * (p.distance_to(Vector2(w * 0.5, h * 0.5)) / float(w)) # faint vignette
			img.set_pixel(x, y, Color(FACE.r * shade, FACE.g * shade, FACE.b * shade, 1.0))
	var sweep := deg_to_rad(100.0 if style == Style.ROUND else 90.0)
	var r_out := (radius * 0.86) if style == Style.ROUND else h * 0.78
	for i in 21:
		var f := float(i) / 20.0
		var a := -PI * 0.5 - sweep * 0.5 + sweep * f   # from the left to the right, through the top
		var major := i % 5 == 0
		var r_in := r_out * (0.86 if major else 0.92)
		var col := RED if f > 0.8 else INK
		_line(img, centre + Vector2(cos(a), sin(a)) * r_in, centre + Vector2(cos(a), sin(a)) * r_out, 2.4 if major else 1.4, col)
	# The scale arc, red in its last fifth.
	for i in 120:
		var f := float(i) / 119.0
		var a := -PI * 0.5 - sweep * 0.5 + sweep * f
		_dot(img, centre + Vector2(cos(a), sin(a)) * r_out, 1.6 if f <= 0.8 else 2.6, RED if f > 0.8 else INK)
	if style == Style.ROUND:   # dark rim
		for i in 360:
			var a := deg_to_rad(float(i))
			_dot(img, Vector2(w * 0.5, h * 0.5) + Vector2(cos(a), sin(a)) * (radius - 2.0), 2.0, INK)
	var tex := ImageTexture.create_from_image(img)
	_faces[style] = tex
	return tex


static func _line(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var steps := int(a.distance_to(b) * 2.0) + 1
	for s in steps + 1:
		_dot(img, a.lerp(b, float(s) / steps), width * 0.5, col)


static func _dot(img: Image, p: Vector2, r: float, col: Color) -> void:
	for y in range(int(p.y - r), int(p.y + r) + 1):
		for x in range(int(p.x - r), int(p.x + r) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Vector2(x, y).distance_to(p) <= r:
				img.set_pixel(x, y, col)
