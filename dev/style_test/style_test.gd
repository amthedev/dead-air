extends Node3D
## Phase 0 style test: the hero radio console and the meshy-t2 microphone in a greybox corner of
## the station, under the lighting proposed in docs/ART_BIBLE.md.
##
## $GODOT --path . res://dev/capture.tscn -- --scene=res://dev/style_test/style_test.tscn \
##     --shot=operador --out=docs/screens/estilo_operador.png --size=1920x1080 --wait=2
## Shots: operador, detalhe, sala, feed, frente (orthographic, for measuring the model).

const CONSOLE := preload("res://assets/models/station/radio_console.glb")
const MICROPHONE := preload("res://assets/models/props/desk_microphone.glb")
const CRT_SHADER := preload("res://assets/shaders/crt_procedural.gdshader")
const POST_STATION := preload("res://assets/shaders/post_station.gdshader")
const POST_CAMFEED := preload("res://assets/shaders/post_camfeed.gdshader")

const ROOM := Vector3(5.0, 3.0, 4.4)
const WARM_BULB := Color(1.0, 0.68, 0.40)
const SODIUM := Color(1.0, 0.42, 0.12)
const PHOSPHOR := Color(0.45, 1.0, 0.62)

# Console-local positions of the two CRT faces (measured with the "frente" shot).
const CRT_FACES := [
	{"center": Vector3(-0.432, 1.061, 0.0), "size": Vector2(0.205, 0.152), "content": 0},
	{"center": Vector3(-0.171, 1.061, 0.0), "size": Vector2(0.205, 0.152), "content": 1},
]

var _shot := "operador"
var _console: Node3D


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")
	_build_environment()
	_build_room()
	_place_console()
	_build_lights()
	_build_camera()


# ---------------------------------------------------------------- environment

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.5, 0.55)
	env.ambient_light_energy = 0.035
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.0
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.035
	env.volumetric_fog_albedo = Color(0.82, 0.84, 0.86)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 24.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.82
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


# ---------------------------------------------------------------- greybox room

func _concrete(base: Color, wet: bool) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 7
	noise.fractal_gain = 0.6
	var ramp := Gradient.new()
	ramp.set_color(0, base.darkened(0.16))
	ramp.set_color(1, base.lightened(0.06))
	var albedo := NoiseTexture2D.new()
	albedo.width = 1024
	albedo.height = 1024
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = ramp
	var bump_noise := FastNoiseLite.new()
	bump_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	bump_noise.frequency = 0.06
	bump_noise.fractal_octaves = 3
	var normal := NoiseTexture2D.new()
	normal.width = 1024
	normal.height = 1024
	normal.seamless = true
	normal.as_normal_map = true
	normal.bump_strength = 2.5
	normal.noise = bump_noise
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.normal_enabled = true
	mat.normal_texture = normal
	mat.normal_scale = 0.6
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.45
	if wet:
		var wet_noise := FastNoiseLite.new()
		wet_noise.frequency = 0.008
		var wet_ramp := Gradient.new()
		wet_ramp.set_color(0, Color(0.18, 0.18, 0.18))
		wet_ramp.set_color(1, Color(0.95, 0.95, 0.95))
		var rough := NoiseTexture2D.new()
		rough.seamless = true
		rough.noise = wet_noise
		rough.color_ramp = wet_ramp
		mat.roughness_texture = rough
		mat.roughness = 1.0
	else:
		mat.roughness = 0.92
	return mat


func _paint(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cylinder(radius: float, length: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	add_child(mi)
	return mi


func _build_room() -> void:
	var floor_mat := _concrete(Color(0.33, 0.33, 0.32), true)
	var wall_mat := _concrete(Color(0.46, 0.46, 0.44), false)
	var paint := _paint(Color(0.19, 0.25, 0.23), 0.7)
	var steel := _paint(Color(0.22, 0.24, 0.24), 0.55, 0.6)
	var hx := ROOM.x * 0.5
	var hz := ROOM.z * 0.5
	_box(Vector3(ROOM.x + 6.0, 0.2, ROOM.z + 6.0), Vector3(0, -0.1, 0), floor_mat)
	_box(Vector3(ROOM.x, 0.2, ROOM.z), Vector3(0, ROOM.y + 0.1, 0), wall_mat)
	# Back wall (behind the console) and front wall.
	_box(Vector3(ROOM.x, ROOM.y, 0.2), Vector3(0, ROOM.y * 0.5, -hz - 0.1), wall_mat)
	_box(Vector3(ROOM.x, ROOM.y, 0.2), Vector3(0, ROOM.y * 0.5, hz + 0.1), wall_mat)
	# Left wall, solid. Right wall with a doorway into a dark corridor.
	_box(Vector3(0.2, ROOM.y, ROOM.z), Vector3(-hx - 0.1, ROOM.y * 0.5, 0), wall_mat)
	var door_w := 1.1
	var door_z := 0.9
	var seg_a := (door_z - door_w * 0.5) + hz
	var seg_b := hz - (door_z + door_w * 0.5)
	_box(Vector3(0.2, ROOM.y, seg_a), Vector3(hx + 0.1, ROOM.y * 0.5, -hz + seg_a * 0.5), wall_mat)
	_box(Vector3(0.2, ROOM.y, seg_b), Vector3(hx + 0.1, ROOM.y * 0.5, hz - seg_b * 0.5), wall_mat)
	_box(Vector3(0.2, ROOM.y - 2.1, door_w), Vector3(hx + 0.1, 2.1 + (ROOM.y - 2.1) * 0.5, door_z), wall_mat)
	# Corridor beyond the door.
	_box(Vector3(6.0, 0.2, 1.8), Vector3(hx + 3.2, 2.6, door_z), wall_mat)
	_box(Vector3(6.0, 2.6, 0.2), Vector3(hx + 3.2, 1.3, door_z - 1.0), wall_mat)
	_box(Vector3(6.0, 2.6, 0.2), Vector3(hx + 3.2, 1.3, door_z + 1.0), wall_mat)
	_box(Vector3(0.2, 2.6, 1.8), Vector3(hx + 6.2, 1.3, door_z), wall_mat)
	# Painted lower band, typical of Cold War bunkers.
	for spec in [[Vector3(ROOM.x, 1.2, 0.02), Vector3(0, 0.6, -hz + 0.01)],
			[Vector3(0.02, 1.2, ROOM.z), Vector3(-hx + 0.01, 0.6, 0)],
			[Vector3(ROOM.x, 1.2, 0.02), Vector3(0, 0.6, hz - 0.01)]]:
		_box(spec[0], spec[1], paint)
	# Ceiling services: two pipes and a cable tray.
	_cylinder(0.07, ROOM.x, Vector3(0, ROOM.y - 0.18, -hz + 0.25), Vector3(0, 0, 90), steel)
	_cylinder(0.045, ROOM.x, Vector3(0, ROOM.y - 0.32, -hz + 0.42), Vector3(0, 0, 90), steel)
	_box(Vector3(ROOM.x, 0.05, 0.3), Vector3(0, ROOM.y - 0.12, 0.6), steel)
	# Vertical conduit next to the console.
	_cylinder(0.025, ROOM.y, Vector3(-1.05, ROOM.y * 0.5, -hz + 0.06), Vector3.ZERO, steel)
	_box(Vector3(0.22, 0.3, 0.12), Vector3(-1.05, 1.5, -hz + 0.07), _paint(Color(0.26, 0.3, 0.27), 0.6, 0.2))


# ---------------------------------------------------------------- props

func _place_console() -> void:
	_console = CONSOLE.instantiate() as Node3D
	add_child(_console)
	var aabb := _world_aabb(_console)
	_console.position = Vector3(-aabb.get_center().x, -aabb.position.y, -ROOM.z * 0.5 + 0.05 - aabb.position.z)
	aabb = _world_aabb(_console)
	print("style_test: console aabb ", aabb)
	_report_materials(_console)
	for face in CRT_FACES:
		_add_crt(face)
	var mic := MICROPHONE.instantiate() as Node3D
	add_child(mic)
	var surface_y := _desk_height(aabb)
	mic.position = Vector3(aabb.get_center().x + 0.33, surface_y, aabb.end.z - 0.2)
	mic.rotation_degrees = Vector3(0, -24, 0)
	print("style_test: desk surface at y=%.3f" % surface_y)


## Height of the console work surface: the highest point of the mesh in the front strip.
func _desk_height(aabb: AABB) -> float:
	var best := 0.0
	for node in _console.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var faces := mi.mesh.get_faces()
		for v in faces:
			var p: Vector3 = mi.global_transform * v
			if p.z > aabb.end.z - 0.12 and absf(p.x - aabb.get_center().x) < 0.4:
				best = maxf(best, p.y)
	return best


func _add_crt(face: Dictionary) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = face["size"]
	quad.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = CRT_SHADER
	mat.set_shader_parameter("content", face["content"])
	mat.set_shader_parameter("seed", float(face["content"]) * 13.0)
	quad.material_override = mat
	_console.add_child(quad)
	var center: Vector3 = face["center"]
	quad.position = Vector3(center.x, center.y, _panel_z(center))
	quad.rotation_degrees = Vector3(-PANEL_TILT_DEG, 0, 0)
	var glow := OmniLight3D.new()
	glow.light_color = PHOSPHOR
	glow.light_energy = 0.18
	glow.omni_range = 1.3
	glow.light_volumetric_fog_energy = 0.0
	glow.position = quad.position + Vector3(0, -0.05, 0.25)
	_console.add_child(glow)


const PANEL_TILT_DEG := 14.0


## Z of the sloped panel surface at a given console-local point, found from the mesh vertices.
func _panel_z(local: Vector3) -> float:
	var best := -INF
	for node in _console.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var to_console := _console.global_transform.affine_inverse() * mi.global_transform
		for v in mi.mesh.get_faces():
			var p: Vector3 = to_console * v
			if absf(p.x - local.x) < 0.06 and absf(p.y - local.y) < 0.05:
				best = maxf(best, p.z)
	return best + 0.006


# ---------------------------------------------------------------- lights

func _build_lights() -> void:
	var hx := ROOM.x * 0.5
	var hz := ROOM.z * 0.5
	# Caged incandescent bulb on the ceiling, slightly in front of the console: the key light.
	var bulb_pos := Vector3(0.7, ROOM.y - 0.45, -0.5)
	var bulb := OmniLight3D.new()
	bulb.light_color = WARM_BULB
	bulb.light_energy = 1.6
	bulb.omni_range = 6.0
	bulb.omni_attenuation = 1.4
	bulb.shadow_enabled = true
	bulb.light_size = 0.05
	bulb.light_volumetric_fog_energy = 1.4
	bulb.position = bulb_pos
	add_child(bulb)
	var glass := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.055
	sphere.height = 0.11
	glass.mesh = sphere
	var glass_mat := StandardMaterial3D.new()
	glass_mat.emission_enabled = true
	glass_mat.emission = WARM_BULB
	glass_mat.emission_energy_multiplier = 9.0
	glass_mat.albedo_color = WARM_BULB
	glass.material_override = glass_mat
	glass.position = bulb_pos
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)
	var cage := _paint(Color(0.12, 0.12, 0.11), 0.6, 0.7)
	_cylinder(0.008, 0.4, bulb_pos + Vector3(0, 0.25, 0), Vector3.ZERO, cage)
	for i in 4:
		var a := TAU * i / 4.0
		var bar := _cylinder(0.004, 0.16, bulb_pos + Vector3(cos(a), 0, sin(a)) * 0.075, Vector3.ZERO, cage)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Sodium emergency lamp over the doorway: secondary colour accent.
	var lamp_pos := Vector3(hx - 0.08, 2.35, 0.9)
	var lamp := OmniLight3D.new()
	lamp.light_color = SODIUM
	lamp.light_energy = 0.8
	lamp.omni_range = 3.2
	lamp.shadow_enabled = true
	lamp.position = lamp_pos + Vector3(-0.15, 0, 0)
	add_child(lamp)
	var housing := _box(Vector3(0.1, 0.12, 0.3), lamp_pos, _paint(Color(0.15, 0.15, 0.14), 0.6, 0.4))
	housing.name = "EmergencyLamp"
	var lens_mat := StandardMaterial3D.new()
	lens_mat.emission_enabled = true
	lens_mat.emission = SODIUM
	lens_mat.emission_energy_multiplier = 6.0
	_box(Vector3(0.02, 0.07, 0.24), lamp_pos + Vector3(-0.055, 0, 0), lens_mat)
	# Far end of the corridor: a dim fluorescent that barely works.
	var far := OmniLight3D.new()
	far.light_color = Color(0.7, 0.85, 0.9)
	far.light_energy = 0.3
	far.omni_range = 3.0
	far.position = Vector3(hx + 5.2, 2.3, 0.9)
	add_child(far)


# ---------------------------------------------------------------- cameras

func _build_camera() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 62.0
	var target := Vector3(0, 0.95, -ROOM.z * 0.5 + 0.4)
	var post: Shader = POST_STATION
	match _shot:
		"operador":
			cam.position = Vector3(0.25, 1.48, 0.15)
			cam.look_at(target + Vector3(-0.05, -0.05, 0), Vector3.UP)
		"detalhe":
			cam.fov = 45.0
			cam.position = Vector3(0.75, 1.25, -1.05)
			cam.look_at(Vector3(0.05, 0.92, -1.75), Vector3.UP)
		"sala":
			cam.fov = 70.0
			cam.position = Vector3(-2.1, 1.65, 1.95)
			cam.look_at(Vector3(0.6, 1.1, -0.9), Vector3.UP)
		"feed":
			cam.fov = 66.0
			cam.position = Vector3(-2.25, 2.65, 1.95)
			cam.look_at(Vector3(0.55, 0.85, -1.0), Vector3.UP)
			post = POST_CAMFEED
		"frente":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 1.4
			cam.position = Vector3(0, 0.75, 1.5)
			cam.look_at(Vector3(0, 0.75, -2.0), Vector3.UP)
			post = null
	if post:
		var layer := CanvasLayer.new()
		add_child(layer)
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mat := ShaderMaterial.new()
		mat.shader = post
		rect.material = mat
		layer.add_child(rect)
		if _shot == "feed":
			_add_feed_overlay(layer)


func _add_feed_overlay(layer: CanvasLayer) -> void:
	var label := Label.new()
	label.text = "CAM-04  RK-7 SALA DE RÁDIO\nDIA 3   03:14:07"
	label.position = Vector2(110, 80)
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.92))
	layer.add_child(label)
	var rec := Label.new()
	rec.text = "● REC   SINAL 62%"
	rec.position = Vector2(1460, 80)
	rec.add_theme_font_size_override("font_size", 34)
	rec.add_theme_color_override("font_color", Color(0.92, 0.95, 0.92))
	layer.add_child(rec)


# ---------------------------------------------------------------- helpers

func _world_aabb(root: Node) -> AABB:
	var result := AABB()
	var first := true
	for node in root.find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		var box: AABB = vi.global_transform * vi.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _report_materials(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s) as BaseMaterial3D
			if mat:
				print("style_test: material metallic=%.2f roughness=%.2f" % [mat.metallic, mat.roughness])
