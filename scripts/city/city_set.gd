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
	# A night sky, not a void: near-black overhead, the city's faint glow at the horizon.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.006, 0.007, 0.009)
	sky_mat.sky_horizon_color = Color(0.045, 0.045, 0.048)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.012)
	sky_mat.ground_horizon_color = Color(0.045, 0.045, 0.048)
	sky_mat.sun_angle_max = 0.0
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_energy = 0.12
	# Night haze: dark, so distant fronts stay dark shapes with lit windows and lamp pools instead of
	# flat grey blocks (playtest: "the map of this camera isn't loaded").
	env.fog_enabled = true
	env.fog_light_color = NIGHT_FOG
	env.fog_light_energy = 0.035
	env.fog_density = 0.016
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.current = true
	add_child(camera)
	# Infrared illuminator next to the lens, as on real night CCTV: invisible to people, bright on
	# the feed, falling off with distance, so nearby figures read against the dark.
	var ir := SpotLight3D.new()
	ir.light_color = Color(0.9, 0.95, 1.0)
	ir.light_energy = 2.4
	ir.spot_range = 24.0
	ir.spot_angle = 38.0
	ir.spot_attenuation = 1.6
	ir.shadow_enabled = false
	ir.light_volumetric_fog_energy = 0.0
	camera.add_child(ir)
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


const LAMP_POST := preload("res://assets/models/city/lamp_post.glb")
static var _lamp_head_local: Vector3 = Vector3.INF


## Street lamp (Meshy model, ~6 m); the light and a glowing bulb sit in its caged head, found
## once from the mesh (the highest vertices). `yaw_deg` turns the arm.
func lamp_post(pos: Vector3, height: float = 6.0, yaw_deg: float = 0.0) -> OmniLight3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	holder.scale = Vector3.ONE * (height / 6.0)
	add_child(holder)
	var model := LAMP_POST.instantiate() as Node3D
	holder.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		# The head would otherwise shadow its own bulb and the post would light nothing.
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _lamp_head_local == Vector3.INF:
		_lamp_head_local = _find_head(model)
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	bulb.mesh = sphere
	bulb.material_override = StationBuilder.emissive(Color(1.0, 0.75, 0.45), 9.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.position = _lamp_head_local
	holder.add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 3.5
	light.omni_range = 14.0
	light.position = _lamp_head_local + Vector3(0, -0.3, 0)
	light.shadow_enabled = true
	holder.add_child(light)
	light.set_meta("head", bulb)
	return light


static func _find_head(model: Node3D) -> Vector3:
	var top := -INF
	var verts := PackedVector3Array()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var xf := (mi as MeshInstance3D).transform
		var parent := mi.get_parent()
		while parent != model and parent is Node3D:
			xf = (parent as Node3D).transform * xf
			parent = parent.get_parent()
		xf = model.transform * xf
		for v in (mi as MeshInstance3D).mesh.get_faces():
			var p: Vector3 = xf * v
			verts.append(p)
			top = maxf(top, p.y)
	var sum := Vector3.ZERO
	var n := 0
	for p in verts:
		if p.y > top - 0.35:
			sum += p
			n += 1
	return sum / maxf(n, 1)


## A textured slab/box (CC0 surfaces from StationBuilder.SURFACES: asphalt, ground, sidewalk,
## concrete_old, rust...).
func slab(size: Vector3, pos: Vector3, kind: String, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := StationBuilder.box(self, size, pos, StationBuilder.surface(kind))
	mi.rotation_degrees = rot_deg
	return mi


## A building front from the CC0 modular facade kits: `cols` × `floors` pieces of 3 m, front facing
## +Z (rotated by `yaw_deg`). Each wall piece gets its own window or door insert (frames, glass),
## a cornice runs along the top, and the openings look into a dark interior 0.7 m deep, with a few
## rooms still lit (`lit` = share of lit windows), so the front reads as a building from far away.
func building(origin: Vector3, cols: int, floors: int, kit: String, ground: Array, upper: Array, yaw_deg: float = 0.0, depth: float = 8.0, lit: float = 0.15) -> void:
	var root := Node3D.new()
	root.position = origin
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(origin.x * 13.0 + origin.z * 7.0)
	var width := 3.0 * cols
	var height := 3.0 * floors
	for f in floors:
		for c in cols:
			var options: Array = ground if f == 0 else upper
			var piece: String = options[rng.randi() % options.size()]
			var at := Vector3(3.0 * (c + 1), 3.0 * f, 0.0)
			Kit.piece(root, kit, piece, at, 0.0, "city")
			var insert := piece.trim_prefix("wall_")
			if Kit.has_piece(kit, insert):
				Kit.piece(root, kit, insert, at, 0.0, "city")
			if piece.contains("window") and rng.randf() < lit:
				_lit_room(root, Vector3(3.0 * c + 1.5, 3.0 * f + 1.6, -0.62), rng)
	for c in cols:
		for top in ["cornice01_standard_standard_01", "crown_standard_standard_01"]:
			if Kit.has_piece(kit, top):
				Kit.piece(root, kit, top, Vector3(3.0 * (c + 1), height, 0.0), 0.0, "city")
				break
	# Interior: a black back wall behind the openings, side returns, then the mass of the building.
	StationBuilder.box(root, Vector3(width - 0.04, height - 0.04, 0.05), Vector3(width * 0.5, height * 0.5, -0.70), mat(Color(0.012, 0.012, 0.014), 1.0))
	for x in [0.05, width - 0.05]:
		StationBuilder.box(root, Vector3(0.1, height, 0.75), Vector3(x, height * 0.5, -0.37), StationBuilder.surface("concrete_old"))
	StationBuilder.box(root, Vector3(width - 0.1, height, depth), Vector3(width * 0.5, height * 0.5, -depth * 0.5 - 0.75), StationBuilder.surface("concrete_old"))


## A room behind a window that still has a light on: a warm glowing back wall, dimmed at random.
func _lit_room(root: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.2, 2.0)
	quad.mesh = mesh
	var warm := Color(1.0, 0.72, 0.42).lerp(Color(0.75, 0.85, 1.0), rng.randf() * 0.3)
	quad.material_override = StationBuilder.emissive(warm, rng.randf_range(0.6, 1.6))
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = pos
	root.add_child(quad)


## A slab whose top surface runs from `a` to `b` (ramps, footbridge decks).
func span_slab(a: Vector3, b: Vector3, width: float, thickness: float, kind: String) -> MeshInstance3D:
	var length := a.distance_to(b)
	var mi := slab(Vector3(width, thickness, length), (a + b) * 0.5, kind)
	mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
	mi.position -= mi.transform.basis.y.normalized() * thickness * 0.5
	return mi


## Places a CC0 model from Poly Haven standing on the ground.
func cc0(id: String, pos: Vector3, yaw_deg: float = 0.0, scale: float = 1.0) -> Node3D:
	return Kit.place(self, id, pos, yaw_deg, scale, "city")


## Places a Meshy prop (city scale) standing on the ground.
func _prop(path: String, pos: Vector3, yaw_deg: float) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	add_child(node)
	return node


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


const MARA := preload("res://assets/models/characters/mara.glb")

var _mara_anim: AnimationPlayer
var _mara_clip: String = ""


## Mara (Meshy model, rigged, six clips: Idle, Walking_Woman, Walk_Slowly_and_Look_Around,
## Injured_Walk, Short_Breathe_and_Look_Around, open_door). Hidden until a set shows her.
## The model faces +Z; the holder turns it to face −Z so look_at() points her where she walks.
func mara_figure() -> Node3D:
	if _mara:
		return _mara
	_mara = Node3D.new()
	add_child(_mara)
	var model := MARA.instantiate() as Node3D
	model.rotation_degrees.y = 180.0
	_mara.add_child(model)
	ir_overlay(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_mara_anim = players[0]
		MaraActor.add_extra_clips(_mara_anim)
		for clip in _mara_anim.get_animation_list():
			_mara_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_mara.visible = false
	play_mara("Idle")
	return _mara


## Plays a clip on Mara if it is not already playing (Idle, Walking_Woman, Injured_Walk...).
func play_mara(clip: String) -> void:
	if _mara_anim == null or clip == _mara_clip or not _mara_anim.has_animation(clip):
		return
	_mara_clip = clip
	_mara_anim.play(clip, 0.3)


## Adds the infrared "reflective tape and skin glow" pass to every mesh under `root`.
static func ir_overlay(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var base := mi.mesh.surface_get_material(0) as BaseMaterial3D if mi.mesh else null
		if base == null or base.albedo_texture == null:
			continue
		var overlay := ShaderMaterial.new()
		overlay.shader = preload("res://assets/shaders/ir_reflect.gdshader")
		overlay.set_shader_parameter("albedo_tex", base.albedo_texture)
		mi.material_overlay = overlay


## A second, independent copy of Mara's model (the rail-yard tape's "second figure").
func mara_double() -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var model := MARA.instantiate() as Node3D
	model.rotation_degrees.y = 180.0
	holder.add_child(model)
	ir_overlay(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var anim := players[0] as AnimationPlayer
		anim.get_animation("Walking_Woman").loop_mode = Animation.LOOP_LINEAR
		anim.play("Walking_Woman")
	return holder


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
			m.position = p
			play_mara("Injured_Walk" if Sim.sim and Sim.sim.mara.injured else "Walking_Woman")
			var dir := points[i + 1] - points[i]
			if dir.length() > 0.01:
				m.look_at(m.position + Vector3(dir.x, 0, dir.z), Vector3.UP)
			return
		target -= seg
