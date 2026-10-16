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
	_flames = _particles(Color(1.0, 0.5, 0.12), 0.7, 0.32, 160, Vector3(0, 1.3, 0), 0.09, true)
	_smoke = _particles(Color(0.08, 0.08, 0.08, 0.55), 0.5, 3.5, 40, Vector3(0, 0.35, 0), 0.35, false)
	_smoke.position.y = 0.35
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


func _particles(color: Color, life: float, size: float, amount: int, velocity: Vector3, spread_r: float, glow: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.22, 0.12, 0.04)
	mat.direction = velocity.normalized()
	mat.spread = 14.0
	mat.initial_velocity_min = velocity.length() * 0.6
	mat.initial_velocity_max = velocity.length()
	mat.gravity = Vector3(0, 0.6 if glow else 0.3, 0)
	mat.damping_min = 0.4
	mat.damping_max = 0.9
	mat.scale_min = 0.6
	mat.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(color.r, color.g, color.b, 0.0))
	fade.add_point(0.15, color)
	fade.set_color(fade.get_point_count() - 1, Color(color.r * 0.4, color.g * 0.2, color.b * 0.1, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(0.5, 1.0))
	grow.add_point(Vector2(1, 0.6 if glow else 1.6))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(size * 0.4, size * 0.5) if glow else Vector2(size * 0.4, size * 0.4)
	var draw := StandardMaterial3D.new()
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	draw.vertex_color_use_as_albedo = true
	draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glow else BaseMaterial3D.BLEND_MODE_MIX
	draw.albedo_texture = _soft_dot()
	if glow:
		draw.emission_enabled = true
		draw.emission = color
		draw.emission_energy_multiplier = 1.6
	quad.material = draw
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4, 3))
	p.position.z = 0.02 + spread_r * 0.0
	add_child(p)
	return p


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
