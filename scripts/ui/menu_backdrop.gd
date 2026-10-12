class_name MenuBackdrop
extends Node3D
## Main-menu backdrop: the radio console in the dark, one pendant, volumetric dust, CRTs breathing
## static, and a camera drifting slowly. Lives in the root viewport's 3D world; the menu draws on top.

var _cam: Camera3D
var _t: float = 0.0


func _ready() -> void:
	var world := self
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.ambient_light_energy = 0.02
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_anisotropy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var b := StationBuilder
	b.box(world, Vector3(6, 0.2, 4), Vector3(0, -0.1, -1.0), b.surface("floor"))
	b.box(world, Vector3(6, 3.0, 0.2), Vector3(0, 1.5, -1.08), b.surface("wall"))
	b.box(world, Vector3(6, 1.2, 0.02), Vector3(0, 0.6, -0.97), b.surface("band"))
	var console := preload("res://assets/models/station/radio_console.glb").instantiate() as Node3D
	console.position = Vector3(0, 0, -0.55)
	world.add_child(console)
	var mic := preload("res://assets/models/props/desk_microphone.glb").instantiate() as Node3D
	mic.position = Vector3(0.33, 0.722, -0.33)
	mic.rotation_degrees.y = -24.0
	world.add_child(mic)
	var verts := PackedVector3Array()
	for mi in console.find_children("*", "MeshInstance3D", true, false):
		for v in (mi as MeshInstance3D).mesh.get_faces():
			verts.append(v)
	for x in [-0.432, -0.171]:
		var front := -INF
		for v in verts:
			if absf(v.x - x) < 0.05 and absf(v.y - 1.061) < 0.02:
				front = maxf(front, v.z)
		var glow := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.2, 0.15)
		glow.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/crt_procedural.gdshader")
		mat.set_shader_parameter("content", 0 if x < -0.3 else 1)
		mat.set_shader_parameter("brightness", 1.6)
		glow.material_override = mat
		glow.position = Vector3(x, 1.061, -0.55 + front + 0.004)
		glow.rotation_degrees.x = -14.0
		world.add_child(glow)
	b.bulb(world, Vector3(0.6, 2.35, -0.25), 1.2, 5.0)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.current = true
	world.add_child(_cam)


func _process(delta: float) -> void:
	_t += delta
	_cam.position = Vector3(-1.5 + sin(_t * 0.05) * 0.35, 1.4 + sin(_t * 0.07) * 0.05, 1.5)
	_cam.look_at(Vector3(-0.75, 0.95, -0.55), Vector3.UP)
