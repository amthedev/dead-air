class_name PanelFireView
extends Node3D
## The power panel's fire as it is seen and heard (the rule is PanelFire, in the Simulation):
## flames out of the panel's breaker box, sized by how strong the fire is, their light flickering on
## the room, smoke rolling up to the ceiling, the crackle; nothing while it does not burn.
## Placed at the front of the panel's box (PowerConsole), +Z out into the room.

var _flames: GPUParticles3D
var _smoke: GPUParticles3D
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D
var _t := 0.0


func _ready() -> void:
	_flames = _particles(true)
	_smoke = _particles(false)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 5.0
	_light.shadow_enabled = true
	_light.position = Vector3(0, 0.3, 0.35)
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
	_flames.scale = Vector3.ONE * lerpf(0.5, 1.4, s)
	var flicker := 0.75 + 0.25 * sin(_t * 23.0) * sin(_t * 7.3 + 1.0)
	_light.light_energy = (1.0 + 4.0 * s) * flicker if on else 0.0
	_light.visible = on
	_sound.volume_db = linear_to_db(maxf(0.0001, 0.3 + 0.7 * s)) if on else -80.0


## Flames: short-lived tongues licking up off the box's face, standing upright, yellow-white at the
## root to a dull red as they thin out (additive but faint, so a crowd of them never burns to white).
## Smoke: dark, lit by the room and the flames, rolling slowly up from above the flames to the
## ceiling. Both fade where they touch the panel or the wall (R1 review, 17/10: it was a floating orb
## of light, then a white "popcorn" pile, its smoke cut by the panel's mesh).
func _particles(flame: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 55 if flame else 36
	p.lifetime = 0.55 if flame else 4.5
	p.emitting = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.2, 0.1, 0.03) if flame else Vector3(0.15, 0.05, 0.05)
	mat.direction = Vector3.UP
	mat.spread = 8.0 if flame else 18.0
	mat.initial_velocity_min = 0.5 if flame else 0.25
	mat.initial_velocity_max = 0.9 if flame else 0.45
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
		fade.colors = PackedColorArray([Color(1.0, 0.7, 0.3, 0.0), Color(0.95, 0.55, 0.18, 0.32),
				Color(0.85, 0.26, 0.05, 0.25), Color(0.3, 0.04, 0.0, 0.0)])
	else:
		fade.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
		fade.colors = PackedColorArray([Color(0.06, 0.05, 0.05, 0.0), Color(0.07, 0.065, 0.06, 0.6),
				Color(0.1, 0.1, 0.1, 0.35), Color(0.12, 0.12, 0.12, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	var grow := Curve.new()
	if flame:   # (a tongue: full at its root, shrinking as it rises and goes out)
		grow.add_point(Vector2(0, 0.6))
		grow.add_point(Vector2(0.25, 1.0))
		grow.add_point(Vector2(1, 0.35))
	else:   # (smoke spreads as it climbs)
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.8))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.3) if flame else Vector2(0.55, 0.55)
	quad.center_offset = Vector3(0, 0.12, 0) if flame else Vector3.ZERO   # (a tongue grows up from its root)
	var draw := StandardMaterial3D.new()
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.vertex_color_use_as_albedo = true
	draw.proximity_fade_enabled = true
	draw.proximity_fade_distance = 0.3
	if flame:
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		draw.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y   # (tongues stand up, whatever the camera)
		draw.billboard_keep_scale = true
		draw.albedo_texture = _tongue()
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
