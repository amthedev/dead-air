class_name DripSpot
extends Node3D
## A leak in the ceiling and the small puddle under it (Allan, 15/10: the drips were heard with
## nothing to see). A drop swells on the ceiling, lets go, falls (free fall, ~0.7 s from 2.7 m) and
## the sound comes on the frame it hits the puddle, with a ring spreading out on the water. Placed
## on the floor; the ceiling is found above it.

const SWELL := Vector2(1.8, 5.5)   # seconds a drop takes to gather (random between)
const GRAVITY := 9.8

var _ceiling := 2.7
var _drop: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _wait := 0.0
var _falling := false
var _fall_v := 0.0
var _ring_t := -1.0


func _ready() -> void:
	_wait = randf_range(SWELL.x, SWELL.y)
	# The puddle: a thin film of water a hand or two across, its edge soft and uneven, glassy where it
	# is deepest (a flat shape, no rim: a disc read as a drain cover).
	var pool := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(0.42, 0.32)
	pool.mesh = sheet
	pool.rotation_degrees.y = randf() * 180.0
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.06, 0.06, 0.065, 0.5)   # (darkened, glassy concrete: black read as ink)
	wet.albedo_texture = _pool_texture()
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.03
	wet.metallic_specular = 1.0
	pool.material_override = wet
	pool.position.y = 0.004
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	_stain.call_deferred()
	# The drop.
	_drop = MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = 0.009
	bead.height = 0.02
	_drop.mesh = bead
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.7, 0.75, 0.8, 0.6)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.0
	water.metallic_specular = 1.0
	water.emission_enabled = true   # (a drop catches whatever light there is: it glints)
	water.emission = Color(0.55, 0.6, 0.65)
	water.emission_energy_multiplier = 0.6
	_drop.material_override = water
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop)
	# The ring it leaves on the water.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.018
	torus.outer_radius = 0.022
	_ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.8, 0.85, 0.9, 0.0)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.roughness = 0.0
	_ring.material_override = _ring_mat
	_ring.position.y = 0.006
	_ring.scale = Vector3(1, 0.05, 1)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (faded out, its shadow stayed: a dark ring on the floor)
	_ring.visible = false
	add_child(_ring)
	_find_ceiling.call_deferred()


func _find_ceiling() -> void:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 5.0))
	if not hit.is_empty():
		_ceiling = (hit["position"] as Vector3).y - global_position.y - 0.005
	_drop.position.y = _ceiling


func _process(delta: float) -> void:
	if _ring_t >= 0.0:   # the ring spreads and fades over half a second
		_ring_t += delta
		var k := _ring_t / 0.5
		_ring.scale = Vector3(1.0 + 5.0 * k, 0.05, 1.0 + 5.0 * k)
		_ring_mat.albedo_color.a = 0.5 * (1.0 - k)
		if k >= 1.0:
			_ring_t = -1.0
			_ring.visible = false
	if not _falling:
		_wait -= delta
		var swell := clampf(1.0 - _wait / SWELL.x, 0.2, 1.0)   # gathering on the ceiling
		_drop.scale = Vector3.ONE * swell
		_drop.position.y = _ceiling - 0.004 * swell
		if _wait <= 0.0:
			_falling = true
			_fall_v = 0.0
		return
	_fall_v += GRAVITY * delta
	_drop.position.y -= _fall_v * delta
	_drop.scale = Vector3(0.8, 1.6, 0.8)   # (stretched as it falls)
	if _drop.position.y <= 0.004:
		_falling = false
		_wait = randf_range(SWELL.x, SWELL.y)
		_drop.position.y = _ceiling
		_drop.scale = Vector3.ONE * 0.2
		_ring_t = 0.0
		_ring.visible = true
		AudioDirector.play_at("drip", global_position, get_parent(), -12.0, randf_range(0.85, 1.2))


func _stain() -> void:   # (the damp stain round it)
	StationBuilder.puddle(self, global_position, Vector2(0.6, 0.45))


static var _pool_tex: Texture2D


## White with an alpha that falls off from the middle, broken up by noise: an uneven puddle edge.
static func _pool_texture() -> Texture2D:
	if _pool_tex:
		return _pool_tex
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.06
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var edge := 0.75 + 0.25 * noise.get_noise_2d(x, y)
			img.set_pixel(x, y, Color(1, 1, 1, clampf((edge - d) * 4.0, 0.0, 1.0)))
	_pool_tex = ImageTexture.create_from_image(img)
	return _pool_tex
