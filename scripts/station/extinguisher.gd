class_name Extinguisher
extends Node3D
## The power room's fire extinguisher, the one way to put out the panel (PanelFire). [E] on it takes
## it off the floor into the right hand (seen low in the view, its nozzle forward); holding [E]
## sprays a white cloud out of the nozzle, and with the fire within reach and in front it puts it
## out (Simulation intent "fire.spray"). [Q] sets it down where you stand.

const MODEL := "korean_fire_extinguisher_01"
const REACH := 3.2          # metres from the eyes to the fire it reaches
const AIM := 0.8            # how straight at the fire (cos of the angle) the nozzle has to point
const IN_HAND := Vector3(0.3, -0.62, -0.5)   # in the camera's space: low on the right, its top and nozzle in view

var player: Player
var fire_at: Node3D        # the panel's fire (PanelFireView)
var carried: bool = false
var _model: Node3D
var _area: Interactable
var _cloud: GPUParticles3D
var _hiss: AudioStreamPlayer
var _spraying: bool = false


func _ready() -> void:
	_model = Kit.place(self, MODEL, Vector3.ZERO)
	_area = Interactable.new("station.extinguisher", Vector3(0.4, 0.8, 0.4))
	_area.position = Vector3(0, 0.4, 0)
	add_child(_area)
	_area.used.connect(func(_p: Node) -> void: _take())
	_cloud = GPUParticles3D.new()
	_cloud.amount = 120
	_cloud.lifetime = 0.9
	_cloud.emitting = false
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0, -1)
	mat.spread = 9.0
	mat.initial_velocity_min = 4.0
	mat.initial_velocity_max = 6.0
	mat.damping_min = 3.0
	mat.damping_max = 5.0
	mat.gravity = Vector3(0, -0.6, 0)
	mat.scale_min = 0.6
	mat.scale_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 4.0))
	grow.max_value = 4.0
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.78, 0.78, 0.76, 0.3))
	fade.set_color(1, Color(0.9, 0.9, 0.9, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	_cloud.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var draw := StandardMaterial3D.new()
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.vertex_color_use_as_albedo = true
	draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw.albedo_texture = PanelFireView._soft_dot()
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # (a dry-powder cloud: pale even in the dark)
	quad.material = draw
	_cloud.draw_pass_1 = quad
	_cloud.local_coords = false
	_cloud.visibility_aabb = AABB(Vector3(-4, -2, -6), Vector3(8, 4, 8))
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = AudioDirector.stream("spray")
	_hiss.bus = "SFX"
	add_child(_hiss)


func _take() -> void:
	if carried or player == null:
		return
	carried = true
	_area.enabled = false
	_area.visible = false
	remove_child(_model)
	player.camera.add_child(_model)
	_model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(200.0)), IN_HAND)
	player.camera.add_child(_cloud)   # (out of the hose's end, ahead of the eyes: from the camera it filled the view)
	_cloud.position = Vector3(0.12, -0.25, -0.75)
	AudioDirector.play_sfx("clank", -12.0, 1.3)


func _put_down() -> void:
	carried = false
	_spray(false)
	_cloud.get_parent().remove_child(_cloud)
	_model.get_parent().remove_child(_model)
	add_child(_model)
	global_position = Vector3(player.global_position.x, 0.0, player.global_position.z) - player.global_basis.z * 0.5
	_model.transform = Transform3D.IDENTITY
	_area.enabled = true
	_area.visible = true
	AudioDirector.play_sfx("thunk", -10.0, 1.2)


func _process(delta: float) -> void:
	if not carried:
		return
	if player.console != null or get_tree().paused:
		_spray(false)
		return
	if Input.is_action_just_pressed("focus_exit"):
		_put_down()
		return
	var on := Input.is_action_pressed("interact")
	_spray(on)
	if on and reaches_fire():
		Sim.intent({"type": "fire.spray", "dt": delta})


## The nozzle points at the panel's fire, near enough.
func reaches_fire() -> bool:
	if fire_at == null or Sim.sim == null or not Sim.sim.fire.burning():
		return false
	var eye := player.camera.global_transform
	var to := fire_at.global_position + Vector3(0, 0.3, 0) - eye.origin
	return to.length() <= REACH and (-eye.basis.z).dot(to.normalized()) >= AIM


func _spray(on: bool) -> void:
	if on == _spraying:
		return
	_spraying = on
	_cloud.emitting = on
	if on:
		_hiss.play()
	else:
		_hiss.stop()
