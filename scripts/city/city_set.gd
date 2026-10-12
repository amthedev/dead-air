class_name CitySet
extends Node3D
## A city location seen through a camera (TECH_DESIGN §7). Lives in its own World3D inside a
## SubViewport. Subclasses build greybox geometry and update it from the Simulation in `sync()`.
## A set can also be posed at a past moment for recordings (`pose_recording`).

const NIGHT_FOG := Color(0.55, 0.6, 0.62)

var camera: Camera3D
var frozen: bool = false          # a stuck relay re-sends one frame: nothing moves
var _rain: GPUParticles3D
var _mara: Node3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.022, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_energy = 0.12
	env.fog_enabled = true
	env.fog_light_color = NIGHT_FOG
	env.fog_light_energy = 0.12
	env.fog_density = 0.025
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.current = true
	add_child(camera)
	_build()


func _build() -> void:
	pass


## Called a few times per second with the running simulation.
func sync(_sim: Simulation) -> void:
	pass


## Pose the set at a recorded moment; `t` is seconds into the recording.
func pose_recording(_recording: String, _t: float) -> void:
	pass


# ---------------------------------------------------------------- helpers

func mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	return StationBuilder.paint(color, roughness, metallic)


func block(size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := StationBuilder.box(self, size, pos, mat(color))
	mi.rotation_degrees = rot_deg
	return mi


func lamp_post(pos: Vector3, height: float = 6.0) -> OmniLight3D:
	block(Vector3(0.15, height, 0.15), pos + Vector3(0, height * 0.5, 0), Color(0.2, 0.2, 0.2))
	block(Vector3(0.9, 0.1, 0.15), pos + Vector3(-0.4, height, 0), Color(0.2, 0.2, 0.2))
	var head := StationBuilder.box(self, Vector3(0.5, 0.16, 0.3), pos + Vector3(-0.8, height - 0.05, 0), StationBuilder.emissive(Color(1.0, 0.75, 0.45), 9.0))
	head.name = "LampHead"
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 3.5
	light.omni_range = 14.0
	light.position = pos + Vector3(-0.8, height - 0.4, 0)
	light.shadow_enabled = true
	add_child(light)
	light.set_meta("head", head)
	return light


func set_lamp(light: OmniLight3D, on: bool) -> void:
	light.visible = on
	var head := light.get_meta("head") as MeshInstance3D
	(head.material_override as StandardMaterial3D).emission_energy_multiplier = 9.0 if on else 0.0


func add_rain(area: Vector3, center: Vector3) -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 1500
	_rain.lifetime = 1.2
	_rain.preprocess = 1.2
	_rain.visibility_aabb = AABB(-area * 0.5 + Vector3(0, -area.y, 0), area * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = area * 0.5
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.008, 0.3)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.8, 0.85, 0.9, 0.18)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = sm
	_rain.draw_pass_1 = streak
	_rain.position = center
	add_child(_rain)


func set_rain(on: bool) -> void:
	if _rain:
		_rain.emitting = on
		_rain.visible = on


## Greybox Mara: dark coat, backpack, pale face. Hidden until a set shows her.
func mara_figure() -> Node3D:
	if _mara:
		return _mara
	_mara = Node3D.new()
	add_child(_mara)
	var coat := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.22
	capsule.height = 1.5
	coat.mesh = capsule
	coat.material_override = mat(Color(0.12, 0.13, 0.13))
	coat.position.y = 0.8
	_mara.add_child(coat)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	head.mesh = sphere
	head.material_override = mat(Color(0.55, 0.48, 0.42))
	head.position.y = 1.68
	_mara.add_child(head)
	var pack := StationBuilder.box(_mara, Vector3(0.34, 0.45, 0.2), Vector3(0, 1.15, 0.2), mat(Color(0.18, 0.16, 0.12)))
	pack.name = "Backpack"
	_mara.visible = false
	return _mara


## Moves Mara along a polyline by progress 0..1 and makes her face the way she walks.
func place_on_path(points: PackedVector3Array, progress: float) -> void:
	var m := mara_figure()
	m.visible = true
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var target := clampf(progress, 0.0, 1.0) * total
	for i in points.size() - 1:
		var seg := points[i].distance_to(points[i + 1])
		if target <= seg or i == points.size() - 2:
			var p := points[i].lerp(points[i + 1], clampf(target / maxf(seg, 0.001), 0.0, 1.0))
			m.position = p + Vector3(0, absf(sin(Time.get_ticks_msec() / 260.0)) * 0.03, 0)
			var dir := points[i + 1] - points[i]
			if dir.length() > 0.01:
				m.look_at(m.position + Vector3(dir.x, 0, dir.z), Vector3.UP)
			return
		target -= seg
