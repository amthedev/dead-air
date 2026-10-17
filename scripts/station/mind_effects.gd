class_name MindEffects
extends CanvasLayer
## What PlayerMind does to what the operator sees and hears (Allan, 16/10: foul air and a long time
## in the dark must cost something; "ver coisas, escutar coisas que não são reais").
##
## - Foul air: the view narrows and blurs at the edges, a slow pulse with his breathing, and he hears
##   himself breathe.
## - The dark: things that are not there. Stage 1: a whisper at one ear, someone breathing behind
##   him, a murmur far off (never a sound that is also a clue). Stage 2: a figure stands in the dark ahead, at the edge of
##   what he can see; it is gone when the light falls on it, when he looks straight at it or walks up
##   to it. Stage 3: it stands closer, his heart pounds. Only his own camera sees it (no camera, no
##   robot, no Hellem ever does). Light (the station's, or the flashlight) brings him back.
## - The flashlight's battery, shown while it is on and low, or charging.

const FIGURE_SCENE := preload("res://assets/models/characters/operator.glb")
const SOUND_GAP := Vector2(7.0, 18.0)     # seconds between imagined sounds (random)
const FIGURE_GAP := Vector2(14.0, 30.0)   # and between sightings
const LOOK_GONE := 0.45                   # seconds of looking straight at it before it is gone

var station: Station
var player: Player
var _veil: ColorRect
var _battery: Label
var _figure: Node3D
var _figure_fade: float = 0.0   # 0 not there … 1 fully there
var _fading_out: bool = false
const FIGURE_FADE_IN := 1.2    # seconds to gather out of the dark
const FIGURE_FADE_OUT := 0.5
var _figure_left := 0.0
var _looked := 0.0
var _next_sound := 6.0
var _next_figure := 10.0
var _breath: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _t := 0.0


func _init(p_station: Station, p_player: Player) -> void:
	station = p_station
	player = p_player
	layer = 5


func _ready() -> void:
	# The veil: dark, blurred edges closing in, pulsing slowly (a shader over the whole view).
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float air = 0.0;     // foul air 0..1
uniform float dread = 0.0;   // the dark's hold 0..1
uniform float pulse = 0.0;   // 0..1, with the breath / heartbeat
void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float r = length(c * vec2(1.6, 1.0));
	float edge = smoothstep(0.75 - 0.45 * air - 0.15 * dread, 1.05, r + 0.05 * pulse * (air + dread));
	float blur = air * 3.0 * edge + air * 0.6;
	vec3 col = textureLod(screen, SCREEN_UV, blur).rgb;
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.5 * air);   // the colour draining
	col *= 1.0 - edge * (0.55 * air + 0.3 * dread);
	COLOR = vec4(col, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_veil.material = mat
	_veil.visible = false
	var under := CanvasLayer.new()   # (under the HUD and the subtitles: only the world blurs)
	under.layer = -1
	add_child(under)
	under.add_child(_veil)
	_battery = Label.new()
	_battery.add_theme_font_override("font", UiTheme.mono())
	_battery.add_theme_font_size_override("font_size", 20)
	_battery.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_battery.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_battery.position = Vector2(-260, -60)
	_battery.size = Vector2(240, 30)
	_battery.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_battery)
	_breath = AudioStreamPlayer.new()
	_breath.stream = AudioDirector.stream("breath")
	_breath.bus = "SFX"
	_breath.volume_db = -80.0
	add_child(_breath)
	_heart = AudioStreamPlayer.new()
	_heart.stream = AudioDirector.stream("heartbeat")
	_heart.bus = "SFX"
	_heart.volume_db = -80.0
	add_child(_heart)


## Dark here: the station's lights are off and the flashlight is not lighting the way.
func in_dark() -> bool:
	return not PowerConsole.fed("lights") and not player.flashlight.visible


func _process(delta: float) -> void:
	if Sim.sim == null:
		return
	_t += delta
	var mind := Sim.sim.mind
	mind.update(delta, in_dark() and player.console == null, player.light_on, float(Sim.sim.meters.get("co2", 0.0)), Sim.sim.power.breaker_ok and Sim.sim.power.generator_on)   # (the charger is on the station's mains)
	# "Reduce effects": the edges still close in, but without pulsing, and no sting with the figure.
	var calm := bool(Settings.get_value("access/reduce_effects"))
	var pulse := 0.0 if calm else 0.5 + 0.5 * sin(_t * TAU / (3.2 - 1.2 * mind.air))
	var show_veil := mind.air > 0.01 or mind.dread > 0.3
	_veil.visible = show_veil
	if show_veil:
		var m := _veil.material as ShaderMaterial
		m.set_shader_parameter("air", mind.air)
		m.set_shader_parameter("dread", maxf(0.0, (mind.dread - 0.3) / 0.7))
		m.set_shader_parameter("pulse", pulse)
	_loop(_breath, mind.air > 0.15, lerpf(-22.0, -6.0, mind.air))
	_loop(_heart, mind.stage() >= 3, -8.0)
	_show_battery(mind)
	_imagine(delta, mind)


func _loop(p: AudioStreamPlayer, on: bool, db: float) -> void:
	if p.stream == null:
		return
	if on and not p.playing:
		p.play()
	p.volume_db = lerpf(p.volume_db, db if on else -80.0, 0.05)
	if not on and p.playing and p.volume_db < -60.0:
		p.stop()


func _show_battery(mind: PlayerMind) -> void:
	if mind.charging:
		_battery.text = tr("torch.battery_charging") % int(mind.battery)
	elif player.light_on or mind.battery < PlayerMind.LOW:
		_battery.text = tr("torch.battery") % int(mind.battery)
	else:
		_battery.text = ""
	_battery.modulate = Color(1, 0.45, 0.35) if mind.battery < PlayerMind.LOW else Color(0.75, 0.85, 0.75)


## The things that are not there.
func _imagine(delta: float, mind: PlayerMind) -> void:
	var story := Sim.sim.eco_active or Sim.sim.ended or station.epilogue != null
	var stage := mind.stage() if player.console == null and not story else 0   # (never over the story's own moments)
	if stage == 0 or not in_dark():
		_vanish()
		return
	_next_sound -= delta
	if _next_sound <= 0.0:
		_next_sound = randf_range(SOUND_GAP.x, SOUND_GAP.y) / (1.0 + 0.5 * (stage - 1))
		_sound()
	if _figure:
		_watch_figure(delta)
	elif stage >= 2:
		_next_figure -= delta
		if _next_figure <= 0.0:
			_next_figure = randf_range(FIGURE_GAP.x, FIGURE_GAP.y)
			_place_figure(stage)


func _sound() -> void:
	var eye := player.camera.global_transform
	var back := eye.basis.z.normalized()
	var side := eye.basis.x.normalized() * (1.0 if randf() < 0.5 else -1.0)
	# Only sounds that are never a clue (R2 review, 17/10: steps, knocks and radio static are what
	# the nights' real signals sound like; imagined, they taught him to distrust his own ears).
	match randi() % 3:
		0:   # a whisper at one ear
			AudioDirector.play_at("whisper", eye.origin + side * 0.5 + back * 0.2, station, -8.0, randf_range(0.9, 1.05))
		1:   # someone breathing just behind him, slower and deeper than his own
			AudioDirector.play_at("breath", eye.origin + back * 0.6 + side * 0.15, station, -12.0, 0.72)
		2:   # a low murmur far behind, words he cannot make out
			AudioDirector.play_at("whisper", eye.origin + back * 5.0 + side * 1.5, station, -12.0, 0.62)


## A strong light reaches this point (the fire, Hellem's or the robot's lamp, a lit room): the
## figure is never stood in it (R2 review: it was, in the fire's light).
func _lit(at: Vector3) -> bool:
	for l: Node in station.find_children("*", "Light3D", true, false):
		var light := l as Light3D
		if not light.is_visible_in_tree() or light.light_energy < 1.5 or light is DirectionalLight3D \
				or light.get_world_3d() != player.get_world_3d():   # (the CCTV feeds' cities are other worlds: R2)
			continue
		var reach := (light as OmniLight3D).omni_range if light is OmniLight3D else (light as SpotLight3D).spot_range
		var to := at - light.global_position
		if to.length() > reach * 0.7:
			continue
		if light is SpotLight3D and rad_to_deg((-light.global_basis.z).angle_to(to)) > (light as SpotLight3D).spot_angle:
			continue
		return true
	return false


## Something lit behind that spot, as seen from the eye (a wall an emergency lamp reaches): dark
## against dark the figure was not there at all (R2 review); against a little light it is a shape.
func _backlit(eye: Vector3, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at, at + (at - eye).normalized() * 12.0)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var wall: Vector3 = hit["position"]
	for l: Node in station.find_children("*", "OmniLight3D", true, false):
		var light := l as OmniLight3D
		if light.is_visible_in_tree() and light.light_energy > 0.2 and light.get_world_3d() == player.get_world_3d() \
				and light.global_position.distance_to(wall) < light.omni_range * 0.75:
			return true
	return false


## Hellem stands there.
func _near_someone(at: Vector3) -> bool:
	var mara = station.get("_mara")
	return mara is Node3D and (mara as Node3D).visible and (mara as Node3D).global_position.distance_to(at) < 1.5


## A figure in the dark ahead, off to one side of where he looks, on the floor, in plain sight
## (nothing between), never inside the light.
func _place_figure(stage: int) -> void:
	var eye := player.camera.global_transform
	var space := player.get_world_3d().direct_space_state
	var fwd := Vector3(-eye.basis.z.x, 0, -eye.basis.z.z).normalized()
	# (in a corridor two and a half metres wide only a few spots are free: try them all, from the
	# far edge of sight inwards, nearer and more to the side as the dark takes hold)
	var tries: Array = []
	for dist in ([4.5, 4.0, 3.5, 5.5] if stage >= 3 else [9.0, 8.0, 7.0, 6.0, 10.0]):
		for ang in [12.0, 9.0, 16.0, 22.0, 30.0]:
			tries.append([dist, ang * (1.0 if randf() < 0.5 else -1.0)])
	for t: Array in tries:
		var dist: float = t[0]
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(float(t[1])))
		var foot := Vector3(eye.origin.x, player.global_position.y, eye.origin.z) + dir * dist
		var head := foot + Vector3(0, 1.6, 0)
		var q := PhysicsRayQueryParameters3D.create(eye.origin, head)
		q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		var body := PhysicsShapeQueryParameters3D.new()   # (room for a body there, not half in a wall)
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.7
		body.shape = cap
		body.transform = Transform3D(Basis(), foot + Vector3(0, 0.95, 0))
		if not space.intersect_shape(body, 1).is_empty():
			continue
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + Vector3.DOWN * 3.0))
		if down.is_empty():
			continue
		foot.y = (down["position"] as Vector3).y
		if _lit(foot + Vector3(0, 1.0, 0)) or _near_someone(foot) or not _backlit(eye.origin, foot + Vector3(0, 1.2, 0)):
			continue
		_figure = FIGURE_SCENE.instantiate() as Node3D
		_figure_fade = 0.0
		_fading_out = false
		station.add_child(_figure)
		_figure.global_position = foot
		_figure.look_at(Vector3(eye.origin.x, foot.y, eye.origin.z), Vector3.UP, true)
		# A shape darker than the dark around it: lit like anything else (no glow of its own), it
		# swallows the emergency light and the beam, so it reads only as a cut-out against walls
		# that are a little brighter (the pale rim it used to have looked like a computer effect in
		# total black; R1 review, 17/10).
		var dark := ShaderMaterial.new()
		var rim := Shader.new()
		rim.code = """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, depth_draw_always;
uniform float fade = 0.0;   // it gathers out of the dark and thins back into it (R3: it popped)
void fragment() {
	ALBEDO = vec3(0.006, 0.006, 0.008);
	ROUGHNESS = 1.0;
	ALPHA = fade;
}
"""
		dark.shader = rim
		for mi in _figure.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = dark
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).layers = 1 << (PlayerBody.LAYER_FIRST_PERSON - 1)   # (his eyes only)
		var ap := _figure.find_children("*", "AnimationPlayer", true, false)
		if not ap.is_empty():   # (standing, still: arms down, barely breathing)
			var anim := ap[0] as AnimationPlayer
			anim.get_animation(PlayerBody.IDLE).loop_mode = Animation.LOOP_LINEAR
			anim.play(PlayerBody.IDLE)
			anim.seek(randf() * 3.0, true)
			anim.speed_scale = 0.25
		_figure_left = randf_range(6.0, 12.0)
		_looked = 0.0
		if stage >= 3 and not bool(Settings.get_value("access/reduce_effects")):
			AudioDirector.play_sfx("slam", -16.0, 0.6)
		return


func _watch_figure(delta: float) -> void:
	if _fading_out:
		_figure_fade = maxf(0.0, _figure_fade - delta / FIGURE_FADE_OUT)
		_set_figure_fade()
		if _figure_fade <= 0.0:
			_figure.queue_free()
			_figure = null
			_fading_out = false
		return
	_figure_fade = minf(1.0, _figure_fade + delta / FIGURE_FADE_IN)
	_set_figure_fade()
	_figure_left -= delta
	var eye := player.camera.global_transform
	var to := _figure.global_position + Vector3(0, 1.4, 0) - eye.origin
	var looking := (-eye.basis.z).dot(to.normalized()) > cos(deg_to_rad(5.0))
	_looked = _looked + delta if looking else 0.0
	if _figure_left <= 0.0 or _looked >= LOOK_GONE or to.length() < 3.0 or not in_dark():
		_fading_out = true


## Gone at once (out of the dark's stage, the story's moments): no fade.
func _vanish() -> void:
	if _figure:
		_figure.queue_free()
		_figure = null
	_fading_out = false


func _set_figure_fade() -> void:
	for mi in _figure.find_children("*", "MeshInstance3D", true, false):
		((mi as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", _figure_fade)
