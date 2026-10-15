class_name ScreenSurface
extends Node3D
## An in-world CRT screen: a SubViewport rendered onto a quad through the CRT shader, plus an
## Area3D on the "screens" physics layer so the focused console can forward pointer input to it.
## Interfaces put Control nodes in `viewport`; camera feeds put a 3D set in it (own world).

const SHADER := preload("res://assets/shaders/crt_surface.gdshader")
const LAYER_SCREENS := 1 << 2

var size_m: Vector2
var resolution: Vector2i
var is_feed: bool
var viewport: SubViewport
var material: ShaderMaterial
var area: Area3D
var _mesh: MeshInstance3D
## Measured glass (dev/fit_overlays): heights over the screen plane, rows × cols, so the picture
## lies on the curved CRT glass instead of a flat card in front of it.
var relief: Array = []
var clearance: float = 0.0
## Paper instead of a CRT (the cork board): the picture is printed matter lit by the room, no glow,
## no scanlines, and it does not go dark without power.
var paper: bool = false
var _paper_mat: StandardMaterial3D   # baked (mipmapped) picture
var _live_mat: ShaderMaterial        # the live viewport, filtered when small (paper_live.gdshader)
var _want_live: bool = false         # live() since the last bake() began (it wins over a bake still waiting)


## A feed with `p_shared_world` renders the world it sits in (its own Camera3D somewhere in it)
## instead of a world of its own.
func _init(p_size_m: Vector2 = Vector2(0.4, 0.3), p_resolution: Vector2i = Vector2i(640, 480), p_feed: bool = false, p_shared_world: bool = false) -> void:
	size_m = p_size_m
	resolution = p_resolution
	is_feed = p_feed
	viewport = SubViewport.new()
	viewport.size = resolution
	viewport.transparent_bg = false
	viewport.handle_input_locally = true
	viewport.gui_embed_subwindows = true
	viewport.own_world_3d = p_feed and not p_shared_world
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	if p_feed:
		viewport.positional_shadow_atlas_size = 1024
	add_child(viewport)


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	if relief.is_empty():
		var quad := QuadMesh.new()
		quad.size = size_m
		_mesh.mesh = quad
	else:
		_mesh.mesh = Gauge._face_mesh(size_m, relief, clearance)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("screen_tex", viewport.get_texture())
	material.set_shader_parameter("feed", is_feed)
	_mesh.material_override = material
	if paper:
		_paper_mat = StandardMaterial3D.new()
		_paper_mat.roughness = 0.88
		_paper_mat.metallic_specular = 0.25
		_paper_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_live_mat = ShaderMaterial.new()
		_live_mat.shader = preload("res://assets/shaders/paper_live.gdshader")
		_live_mat.set_shader_parameter("tex", viewport.get_texture())
		_live_mat.set_shader_parameter("tex_size", Vector2(resolution))
		_mesh.material_override = _live_mat
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	area = Area3D.new()
	area.collision_layer = LAYER_SCREENS
	area.collision_mask = 0
	area.monitoring = false
	var shape := CollisionShape3D.new()
	if relief.is_empty():
		var box := BoxShape3D.new()
		box.size = Vector3(size_m.x, size_m.y, 0.01)
		shape.shape = box
	else:
		shape.shape = _mesh.mesh.create_trimesh_shape()   # the pointer lands where the picture is
	area.add_child(shape)
	area.set_meta("screen", self)
	add_child(area)
	if Settings.has_method("get_value"):
		material.set_shader_parameter("reduce_effects", 1.0 if Settings.get_value("access/reduce_effects") else 0.0)


## Paper only: light from inside the machine on the paper (0 = only the room lights it).
func set_paper_glow(amount: float) -> void:
	if _live_mat:
		_live_mat.set_shader_parameter("glow", amount)


## Paper only: freezes the current picture into a mipmapped texture (no shimmer on small print
## seen from across the room); live() goes back to the viewport while someone works on it.
func bake() -> void:
	if not paper or _paper_mat == null:
		return
	_want_live = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or _want_live:   # someone came to work on it meanwhile: it stays live
		return
	var img := viewport.get_texture().get_image()
	img.generate_mipmaps()
	_paper_mat.albedo_texture = ImageTexture.create_from_image(img)
	_mesh.material_override = _paper_mat
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func live() -> void:
	if not paper or _paper_mat == null:
		return
	_want_live = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mesh.material_override = _live_mat


func set_powered(on: bool) -> void:
	if paper:
		return
	material.set_shader_parameter("powered", on)
	if not is_feed:
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if on else SubViewport.UPDATE_DISABLED


## Rounds the corners to sit inside a curved CRT bezel (radius as a fraction of the height).
func set_corner_radius(r: float) -> void:
	material.set_shader_parameter("corner_radius", r)


func set_signal_quality(q: float) -> void:
	material.set_shader_parameter("signal_quality", q)


## Converts a world-space hit on the quad to viewport pixels.
func to_viewport_pos(world_pos: Vector3) -> Vector2:
	var local := to_local(world_pos)
	var uv := Vector2(local.x / size_m.x + 0.5, 0.5 - local.y / size_m.y)
	return uv * Vector2(resolution)


## Viewport pixels to the world point on the quad (inverse of to_viewport_pos).
func to_world_pos(pixel: Vector2) -> Vector3:
	var uv := pixel / Vector2(resolution)
	return to_global(Vector3((uv.x - 0.5) * size_m.x, (0.5 - uv.y) * size_m.y, 0.0))


## Forwards a pointer event that hit this screen at `world_pos`: motion, buttons, the wheel, and
## trackpad gestures (two-finger scroll on a MacBook arrives as a pan gesture, not a wheel).
func push_pointer(event: InputEvent, world_pos: Vector3) -> void:
	var pos := to_viewport_pos(world_pos)
	var ev: InputEvent = event.duplicate()
	if ev is InputEventMouse:
		(ev as InputEventMouse).position = pos
		(ev as InputEventMouse).global_position = pos
	elif ev is InputEventGesture:
		(ev as InputEventGesture).position = pos
	viewport.push_input(ev, true)
