class_name PanelFireView
extends Node3D
## The power panel's fire as it is seen and heard (the rule is PanelFire, in the Simulation):
## flames out of the panel's breaker box, sized by how strong the fire is, their light flickering on
## the room, smoke rolling up to the ceiling, the crackle; nothing while it does not burn.
## Placed at the front of the panel's box (PowerConsole), +Z out into the room.

const FLAME_TEX := preload("res://assets/shaders/flame_flipbook.gdshader")
const ATLAS := preload("res://assets/textures/fx/fire_flipbook.png")
const LICK_ATLAS := preload("res://assets/textures/fx/fire_tongues.png")

var _flames: GPUParticles3D   # embers: a few sparks thrown up off the burning box
var _tongues: Array[MeshInstance3D] = []   # the flames themselves (flame_tex.gdshader)
var _scorch: Decal            # the burnt patch on the panel: stays once the fire has been
var _smoke: GPUParticles3D
var _sparks: GPUParticles3D   # the short-circuit: bursts of sparks thrown out of the box
var _licks: GPUParticles3D    # tongues that break off the top and rise on their own
var _ceiling: GPUParticlesCollisionBox3D   # the smoke spreads along it
var _spark_wait := 0.0
var _burnt := 0.0             # 0 … 1: how far the fire has eaten the panel (soot, char): stays
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D
var _t := 0.0
var _glow := 0.0   # the fire's light, eased (0 out)


func _ready() -> void:
	_flames = _particles(true)
	_smoke = _particles(false)
	_thick_smoke()
	_sparks = _make_sparks()
	_licks = _make_licks()
	# The flames: overlapping tongues along the box's face, each its own seed, height and pace
	# (R2 review: particle tongues still read as an orange haze, with no flame and no burning spot).
	# Apart, each narrower than the gap: five wide ones overlapped into one creamy sheet (R2 review).
	# Sitting on the box's face (R3 review: 11-15 cm out, seen from the side they floated in the air
	# with nothing burning under them); smaller ones between the big ones, at different heights.
	var spots := [[-0.17, 0.75, 0.055], [-0.1, 0.45, 0.07], [-0.05, 1.1, 0.06], [0.0, 0.55, 0.08], [0.06, 0.9, 0.055],
		[0.11, 0.4, 0.075], [0.16, 0.7, 0.06], [-0.13, 0.35, 0.05], [0.13, 0.3, 0.05]]   # x, height, z
	for i in spots.size():
		for cross in [-1.0, 1.0]:   # (two fixed quads crossed at ±35°: seen from the side they still sit on the face, R4)
			var quad := QuadMesh.new()
			quad.size = Vector2(0.16 + 0.12 * float(spots[i][1]), 0.8)   # (R6: ~15 cm drops read as paper; a panel fire stands half a metre)
			quad.center_offset = Vector3(0, 0.4, 0)   # (it grows up from its root)
			var mat := ShaderMaterial.new()   # (a photographic flame, added: R7, noise alone read as paper)
			mat.shader = FLAME_TEX
			mat.render_priority = -1   # (behind the extinguisher's powder, which smothers it: R3)
			mat.set_shader_parameter("atlas", ATLAS)
			mat.set_shader_parameter("seed", float(i) * 1.37 + (0.5 if cross > 0.0 else 0.0))
			mat.set_shader_parameter("flip", cross > 0.0)
			mat.set_shader_parameter("brightness", 1.1)
			var tongue := MeshInstance3D.new()
			tongue.mesh = quad
			tongue.material_override = mat
			tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# 7 cm off the mesh's face (at z 0.08 here) and turned only ±20°: crossed at ±35° a cm off it,
			# half of each quad sank into the panel and faded to streaks (R6).
			tongue.position = Vector3(spots[i][0], -0.1 + 0.04 * float(i % 3), 0.15)
			tongue.rotation.y = deg_to_rad(20.0) * cross
			tongue.set_meta("height", spots[i][1])
			tongue.sorting_offset = 0.01 * float(i)
			add_child(tongue)
			_tongues.append(tongue)
	_scorch = Decal.new()
	_scorch.size = Vector3(0.7, 1.2, 0.9)
	_scorch.rotation_degrees.x = 90.0   # (projected into the panel's face, -Z)
	_scorch.position = Vector3(0, 0.25, 0.05)
	_scorch.texture_albedo = _soot()
	_scorch.modulate = Color(1, 1, 1, 0.0)
	_scorch.cull_mask = 0xFFFFF & ~((1 << (PlayerBody.LAYER_FIRST_PERSON - 1)) | (1 << (PlayerBody.LAYER_THIRD_PERSON - 1)))   # (the panel, whatever layer it is on; not his body)
	add_child(_scorch)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 5.0
	_light.shadow_enabled = true
	_light.light_size = 0.6   # (a fire is no point: the switches' shadows were hard black stars)
	_light.shadow_blur = 1.5
	_light.position = Vector3(0, 0.35, 0.65)   # (further out: close, it lit the panel as pale as the flames, which vanished into it; R6)
	add_child(_light)
	_sound = AudioDirector.loop_3d("fire", self, "SFX", -80.0)
	_set_strength(0.0)


func _process(delta: float) -> void:
	_t += delta
	var fire := Sim.sim.fire if Sim.sim else null
	_set_strength(fire.strength if fire and fire.burning() else 0.0)


## How big the fire is (0 out … 1 the panel engulfed).
func _set_strength(s: float) -> void:
	var on := s > 0.001
	_flames.emitting = on
	_smoke.emitting = on or _smoke.emitting and _t < 0.0
	_flames.amount_ratio = clampf(0.25 + s, 0.0, 1.0)
	for tongue in _tongues:
		tongue.visible = on
		# (kept near the shape it was drawn for, about 1 wide to 2 tall: stretched to 1:4 its noise ran
		# into vertical streaks, the "paper strips" of R6)
		var h := float(tongue.get_meta("height")) * lerpf(0.4, 0.75, s)
		tongue.scale = Vector3(lerpf(0.75, 1.1, s), h, 1.0)
		(tongue.material_override as ShaderMaterial).set_shader_parameter("strength", clampf(s * 2.5, 0.0, 1.0))
	_licks.emitting = on
	_licks.amount_ratio = clampf(0.3 + s, 0.0, 1.0)
	_smoke.amount_ratio = clampf(0.35 + s, 0.0, 1.0)
	if on:   # it eats the panel: the soot spreads and darkens the longer it burns, and stays after
		_burnt = minf(1.0, _burnt + get_process_delta_time() / 45.0)
		_scorch.modulate.a = minf(1.0, maxf(_scorch.modulate.a, 0.75) + get_process_delta_time() * 0.08)
		# (it climbs over the dials and spreads as it burns: R8, it hid behind the flames)
		_scorch.size = Vector3(lerpf(0.6, 1.3, _burnt), 1.2, lerpf(0.9, 1.5, _burnt))   # (deep enough to reach the panel's face behind the box)
		_scorch.position.y = lerpf(0.5, 0.75, _burnt)
		_spark_wait -= get_process_delta_time()
		if _spark_wait <= 0.0:   # a short-circuit now and then: a burst of sparks and its crack
			_spark_wait = randf_range(1.2, 3.5) / (0.5 + s)   # (fewer: R8, a confetti storm)
			_sparks.restart()
			_sparks.emitting = true
			AudioDirector.play_at("relay", global_position, get_parent(), -10.0, randf_range(1.6, 2.2))
	var flicker := 0.75 + 0.25 * sin(_t * 23.0) * sin(_t * 7.3 + 1.0)
	# (dimmer than it was: the panel lit as bright as the flames hid them.) Put out, its light dies
	# over half a second, not in one frame (R3 review).
	_glow = move_toward(_glow, s if on else 0.0, get_process_delta_time() * (4.0 if on else 2.0))
	_light.light_energy = (0.3 + 1.3 * _glow) * flicker * minf(1.0, _glow * 4.0)
	_light.visible = _glow > 0.001
	_sound.volume_db = linear_to_db(maxf(0.0001, 0.3 + 0.7 * s)) if on else -80.0


## Sparks: a short-circuit's burst, thrown out of the box and falling, white-hot to red streaks.
func _make_sparks() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.85
	p.emitting = false
	p.local_coords = false
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.18, 0.12, 0.01)
	mat.direction = Vector3(0, 0.5, 1)
	mat.spread = 55.0
	mat.initial_velocity_min = 1.2
	mat.initial_velocity_max = 3.5
	mat.gravity = Vector3(0, -9.8, 0)
	mat.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	mat.collision_bounce = 0.3
	mat.collision_friction = 0.6
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 0.95, 0.8), Color(1.0, 0.7, 0.25), Color(0.9, 0.3, 0.05), Color(0.3, 0.03, 0.0, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.003, 0.035)
	var draw := StandardMaterial3D.new()
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	draw.vertex_color_use_as_albedo = true
	draw.albedo_color = Color(2.0, 2.0, 2.0)
	quad.material = draw
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	p.position = Vector3(0, 0.1, 0.12)
	add_child(p)
	return p


## Tongues that tear off the top of the fire and rise on their own, thinning out: the flame always
## going up, its tips licking higher (Allan, 17/10). Frames of the same photographic atlas.
func _make_licks() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.35   # (short: at 0.75 s they floated a metre over the panel; R8)
	p.emitting = false
	p.local_coords = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.2, 0.05, 0.03)
	mat.direction = Vector3.UP
	mat.spread = 10.0
	mat.initial_velocity_min = 0.4
	mat.initial_velocity_max = 0.8
	mat.gravity = Vector3(0, 0.6, 0)
	mat.anim_offset_min = 0.0
	mat.anim_offset_max = 1.0
	mat.angle_min = -10.0
	mat.angle_max = 10.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.7))
	grow.add_point(Vector2(0.3, 1.0))
	grow.add_point(Vector2(1, 0.3))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(0, 0, 0), Color(0.9, 0.85, 0.8), Color(0.6, 0.4, 0.3), Color(0, 0, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 0.28)
	var draw := StandardMaterial3D.new()
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	draw.vertex_color_use_as_albedo = true
	draw.albedo_texture = LICK_ATLAS
	draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw.particles_anim_h_frames = 4
	draw.particles_anim_v_frames = 1
	draw.render_priority = -1
	quad.material = draw
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	p.position = Vector3(0, 0.45, 0.13)
	add_child(p)
	return p


## The smoke rolls up to the ceiling and spreads under it (a collision box at the ceiling, found by
## a ray straight up), more of it and darker the bigger the fire.
func _thick_smoke() -> void:
	var mat := _smoke.process_material as ParticleProcessMaterial
	mat.initial_velocity_min = 0.8
	mat.initial_velocity_max = 1.4
	mat.gravity = Vector3(0, 0.6, 0.05)
	mat.turbulence_enabled = true
	mat.turbulence_noise_strength = 0.8
	mat.turbulence_noise_scale = 3.0
	mat.turbulence_influence_min = 0.05
	mat.turbulence_influence_max = 0.2
	mat.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	mat.collision_bounce = 0.0
	mat.collision_friction = 0.0
	(_smoke.draw_pass_1 as QuadMesh).size = Vector2(0.9, 0.9)
	_smoke.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 5, 8))
	_smoke.local_coords = false
	_place_ceiling.call_deferred()


func _place_ceiling() -> void:
	if not is_inside_tree():
		return
	var from := global_position + Vector3(0, 0.6, 0.4)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 4.0))
	var top: float = (hit["position"] as Vector3).y if not hit.is_empty() else global_position.y + 1.8
	_ceiling = GPUParticlesCollisionBox3D.new()
	_ceiling.size = Vector3(12, 1.0, 12)
	_ceiling.top_level = true
	add_child(_ceiling)
	_ceiling.global_position = Vector3(global_position.x, top + 0.5, global_position.z)
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0, 0.3), from + Vector3(0, -4.0, 0.3)))
	var floor_y: float = (down["position"] as Vector3).y if not down.is_empty() else 0.0
	var ground := GPUParticlesCollisionBox3D.new()   # (the sparks land and skip on the floor)
	ground.size = Vector3(12, 1.0, 12)
	ground.top_level = true
	add_child(ground)
	ground.global_position = Vector3(global_position.x, floor_y - 0.5, global_position.z)


## Flames: short-lived tongues licking up off the box's face, standing upright, yellow-white at the
## root to a dull red as they thin out (additive but faint, so a crowd of them never burns to white).
## Smoke: dark, lit by the room and the flames, rolling slowly up from above the flames to the
## ceiling. Both fade where they touch the panel or the wall (R1 review, 17/10: it was a floating orb
## of light, then a white "popcorn" pile, its smoke cut by the panel's mesh).
func _particles(flame: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 16 if flame else 140
	p.lifetime = 1.3 if flame else 8.0
	p.emitting = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.2, 0.1, 0.03) if flame else Vector3(0.15, 0.05, 0.05)
	mat.direction = Vector3.UP
	mat.spread = 28.0 if flame else 18.0
	mat.initial_velocity_min = 0.7 if flame else 0.25
	mat.initial_velocity_max = 1.5 if flame else 0.45
	mat.gravity = Vector3(0, 0.9 if flame else 0.12, 0.05)
	mat.damping_min = 0.2
	mat.damping_max = 0.5
	mat.scale_min = 0.7
	mat.scale_max = 1.2
	if flame:
		mat.angle_min = -8.0
		mat.angle_max = 8.0
		mat.turbulence_enabled = true
		mat.turbulence_noise_strength = 0.6
		mat.turbulence_noise_speed = Vector3(0, 1.5, 0)
		mat.turbulence_influence_min = 0.05
		mat.turbulence_influence_max = 0.15
	var fade := Gradient.new()
	if flame:
		fade.offsets = PackedFloat32Array([0.0, 0.1, 0.45, 1.0])
		fade.colors = PackedColorArray([Color(1.0, 0.75, 0.35, 1.0), Color(1.0, 0.6, 0.2, 1.0),
				Color(0.9, 0.3, 0.05, 0.8), Color(0.4, 0.05, 0.0, 0.0)])
	else:
		fade.offsets = PackedFloat32Array([0.0, 0.08, 0.85, 1.0])
		fade.colors = PackedColorArray([Color(0.05, 0.045, 0.04, 0.0), Color(0.05, 0.045, 0.04, 0.97),
				Color(0.045, 0.045, 0.045, 0.9), Color(0.05, 0.05, 0.05, 0.0)])   # (black and thick, as Allan's photos of burning trains; lit by the fire it still reads: R8)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	var grow := Curve.new()
	if flame:   # (a tongue: full at its root, shrinking as it rises and goes out)
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(0.25, 1.0))
		grow.add_point(Vector2(1, 0.35))
	else:   # (smoke spreads as it climbs)
		grow.add_point(Vector2(0, 0.4))
		grow.add_point(Vector2(1, 3.2))
		grow.max_value = 3.2
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012) if flame else Vector2(0.55, 0.55)   # (embers)
	var draw := StandardMaterial3D.new()
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.vertex_color_use_as_albedo = true
	draw.proximity_fade_enabled = true
	draw.proximity_fade_distance = 0.3
	if flame:
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		draw.albedo_texture = _soft_dot()
		draw.proximity_fade_enabled = false
	else:
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		draw.albedo_texture = _soft_dot()
	quad.material = draw
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	# Out in front of the box's face, never inside it; the smoke from above the flames.
	p.position = Vector3(0, 0.0, 0.08) if flame else Vector3(0, 0.4, 0.14)
	add_child(p)
	return p


static var _soot_tex: Texture2D


## A patch of soot: dark, densest low where the flames sat, fading out irregularly.
static func _soot() -> Texture2D:
	if _soot_tex:
		return _soot_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	for y in n:
		for x in n:
			var u := (float(x) / (n - 1) - 0.5) * 2.0
			var v := 1.0 - float(y) / (n - 1)   # 0 top … 1 bottom on the panel (the decal maps the image upside down: R8, the soot sat on the wall above)
			# a plume of soot: narrow where the flames sit (low), spreading as it climbs, ragged
			var spread := lerpf(0.45, 1.0, 1.0 - v)
			var edge := absf(u) / spread
			var a := clampf((1.0 - edge) * 1.6 + 0.45 * noise.get_noise_2d(x, y), 0.0, 1.0) * smoothstep(1.0, 0.75, v)
			img.set_pixel(x, y, Color(0.015, 0.012, 0.01, minf(1.0, a * 1.4)))
	_soot_tex = ImageTexture.create_from_image(img)
	return _soot_tex


static var _tongue_tex: Texture2D


## A flame's tongue: a soft teardrop, wide and bright low, pointed and thin at the top.
static func _tongue() -> Texture2D:
	if _tongue_tex:
		return _tongue_tex
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var v := 1.0 - float(y) / float(h - 1)   # 0 bottom … 1 top
		var half := 0.5 * sin(PI * clampf(v * 0.9 + 0.1, 0.0, 1.0)) * pow(1.0 - v, 0.35)
		for x in w:
			var u := absf(float(x) / float(w - 1) - 0.5)
			var a := 0.0
			if half > 0.001:
				a = clampf(1.0 - u / half, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a) * smoothstep(0.0, 0.12, v)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tongue_tex = ImageTexture.create_from_image(img)
	return _tongue_tex


static var _dot: Texture2D


static func _soft_dot() -> Texture2D:
	if _dot:
		return _dot
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_dot = t
	return t
