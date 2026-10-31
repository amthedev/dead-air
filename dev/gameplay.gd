extends Node
## Dev: gameplay clips for social media cuts (Allan, 18/10: "pedaços de gameplay" that make people
## want to play; no explaining, no text on screen). First person, the game's own systems: the player
## is driven through its input actions (walk) and its head is turned with a little hand-held sway;
## the night's events (the man in the dark, the blackout, the panel fire, foul air, the Eco) are set
## off by the same calls the game makes. No HUD, no notes, no subtitles, no voices.
##   tools/godot_slot.sh $GODOT --path . --write-movie dev/out/gameplay/<clip>.avi --fixed-fps 60 \
##       --resolution 1920x1080 res://dev/gameplay.tscn -- --clip=<clip>
## Clips: cadeira, corredor, apagao, fogo, ar, eco, susto, soco. Each quits itself when done.

const CLIPS := {
	"cadeira": {"mission": "m01", "seconds": 13.0, "dark": true},
	"corredor": {"mission": "m01", "seconds": 13.5, "dark": true},
	"apagao": {"mission": "m01", "seconds": 13.0},
	"fogo": {"mission": "m01", "seconds": 27.0},
	"ar": {"mission": "m02", "seconds": 15.0},
	"eco": {"mission": "m01", "seconds": 14.0, "advance_to": "04:11:52"},
	"susto": {"mission": "m01", "seconds": 12.5, "dark": true},
	"soco": {"mission": "m01", "seconds": 6.5, "dark": true},
	# "Vendeu milhões, o meu vendeu zero" (Allan, 20/10): plain, still, funny beats for his rant.
	"porta": {"mission": "m01", "seconds": 7.0},
	"vendas": {"mission": "m01", "seconds": 7.0, "dark": true},
	"desistiu": {"mission": "m02", "seconds": 12.0},
	"robo_parede": {"mission": "m02", "seconds": 12.0},
	"gratis": {"mission": "m01", "seconds": 6.0, "dark": true},
}

var station: Station
var player: Player
var me: MindEffects
var _name := "cadeira"
var _clip: Dictionary
var _t := 0.0
# The head: a move from one yaw/pitch to another over a time (eased), plus the hand-held sway.
var _yaw := 0.0
var _pitch := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _turn_t := 0.0
var _turn_len := 0.0
var _sway := 1.0
var _hold_dread := -1.0   # the dread kept at least this high (the dark's stage, set by the clip)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			_name = arg.trim_prefix("--clip=")
	_clip = CLIPS[_name]
	Sim.new_game(str(_clip["mission"]))
	if _clip.has("advance_to"):
		Sim.sim.advance(maxf(0.0, Sim.sim.time_until(str(_clip["advance_to"]))))
	if _clip.get("dark", false):   # (dark before the station is up: no lit first frames)
		Sim.sim.apply({"type": "power.switch", "load": "lights", "on": false})
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child(station)
	player = station.player
	await get_tree().process_frame
	station.skip_chapter_card()
	station.apply_quality("high")
	for c in player.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false   # no crosshair or prompts
	station._subtitles.visible = false
	station._subtitles.offset = Vector2(0, 100000)
	station.hint.visible = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Voice"), true)
	for c in station._subtitles.line_started.get_connections():
		station._subtitles.line_started.disconnect(c["callable"])
	for n in station.find_children("*", "MindEffects", true, false):
		me = n as MindEffects
	me._next_figure = 1e9   # (the clip places him itself)
	me._next_sound = 1e9
	me._battery.visible = false
	call(_name)


func _process(delta: float) -> void:
	_t += delta
	if me:
		me._battery.visible = false
		me._next_figure = 1e9
		me._next_sound = 1e9
		if me._figure:   # (he stays until the clip lets the light take him)
			me._figure_left = 1e9
			me._looked = 0.0
	if _hold_dread >= 0.0 and Sim.sim:
		Sim.sim.mind.dread = maxf(Sim.sim.mind.dread, _hold_dread)
	if _turn_len > 0.0:
		_turn_t = minf(_turn_t + delta, _turn_len)
		var k := smoothstep(0.0, 1.0, _turn_t / _turn_len)
		_yaw = lerp_angle(_from.x, _to.x, k)
		_pitch = lerpf(_from.y, _to.y, k)
	var sway := _sway * Vector2(0.006 * sin(_t * 0.71) + 0.003 * sin(_t * 1.93 + 1.0), 0.004 * sin(_t * 1.13 + 0.4) + 0.002 * sin(_t * 2.7))
	player.rotation.y = _yaw + sway.x
	player._pitch = _pitch + sway.y
	player.head.rotation.x = player._pitch
	if _t >= float(_clip["seconds"]):
		_release_all()
		get_tree().quit()


# ---------------------------------------------------------------- the clip's verbs

func _at(t: float) -> void:
	while _t < t:
		await get_tree().process_frame


func _place(pos: Vector3, yaw_deg: float, pitch_deg: float = 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	_yaw = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	_turn_len = 0.0


## Turns the head to this yaw/pitch (degrees) over `secs` (eased; a quick one is a start).
func _turn(yaw_deg: float, pitch_deg: float, secs: float) -> void:
	_from = Vector2(_yaw, _pitch)
	_to = Vector2(deg_to_rad(yaw_deg), deg_to_rad(pitch_deg))
	_turn_t = 0.0
	_turn_len = maxf(secs, 0.01)


## Turns to look at a point.
func _look_at(p: Vector3, secs: float) -> void:
	var eye := player.camera.global_position
	var d := p - eye
	_turn(rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), secs)


func _walk(action: String, secs: float) -> void:
	Input.action_press(action)
	get_tree().create_timer(secs, false).timeout.connect(func() -> void: Input.action_release(action))


func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(a)


func _lights(on: bool) -> void:
	Sim.intent({"type": "power.switch", "load": "lights", "on": on})


## The man, seated in this chair (MindEffects' own placing, without its checks).
func _seat_him(chair_name: String) -> void:
	var chair := station.get_node(chair_name) as Node3D
	var seat := me._seat_of(chair)
	var facing: Vector3 = seat[1]
	var spot: Vector3 = seat[0] - facing * MindEffects.SEAT_BACK
	me._spawn_figure(Transform3D(Basis(), spot), spot + facing, "Dozing_Elderly")
	me._look_gone = 1e9


## The man standing here, facing the player; `sudden` puts him there at once (no gathering out of the dark).
func _stand_him(at: Vector3, sudden: bool = false, clip: String = "Stare") -> void:
	me._vanish()
	var eye := player.camera.global_position
	me._spawn_figure(Transform3D(Basis(), at), Vector3(eye.x, at.y, eye.z), clip)
	me._look_gone = 1e9
	var ap := me._figure.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty() and clip == "Tilt":
		(ap[0] as AnimationPlayer).seek(2.2, true)   # (upright still: the head goes over on camera)
	if sudden:
		me._figure_fade = 1.0
		me._set_figure_fade()


## A faint light on him alone (his layer), from between him and the player: his outline against
## the dark for a viewer's eyes (the game's own glow is above and in front of him).
func _rim(energy: float = 1.6) -> void:
	if me._figure == null:
		return
	var rim := OmniLight3D.new()
	rim.light_color = Color(0.7, 0.78, 0.85)
	rim.omni_range = 2.4
	rim.light_cull_mask = 1 << (PlayerBody.LAYER_FIRST_PERSON - 1)
	rim.shadow_enabled = false
	me._figure.add_child(rim)
	var to := player.global_position - me._figure.global_position
	rim.global_position = me._figure.global_position + Vector3(to.x, 0, to.z).normalized() * 0.9 + Vector3(0.4, 1.9, 0)
	var base := energy
	rim.set_meta("base", base)
	rim.light_energy = 0.0
	var tw := create_tween()
	tw.tween_property(rim, "light_energy", base, 1.2)


func _whisper_behind() -> void:
	var eye := player.camera.global_transform
	AudioDirector.play_at("whisper", eye.origin + eye.basis.z * 0.5 + eye.basis.x * 0.3, station, -6.0, 0.95)


# ---------------------------------------------------------------- the clips

## Someone sitting at the radio in the dark, his back to you. The light comes on: the chair is empty.
func cadeira() -> void:
	_place(Vector3(-2.35, 0, -1.7), -34.0, -5.0)
	_hold_dread = 0.62
	await _at(0.5)
	_seat_him("RadioChair")
	_rim()
	await _at(1.8)
	_walk("move_forward", 1.5)
	_look_at(Vector3(0.1, 1.0, -6.9), 2.2)
	await _at(4.4)
	_hold_dread = 0.85   # (his heart)
	_turn(rad_to_deg(_yaw) + 1.5, rad_to_deg(_pitch) - 1.0, 2.5)
	await _at(7.4)
	_hold_dread = -1.0
	player.light_on = true   # (the arm comes up, the click: he is gone with the beam)
	await _at(10.2)
	_whisper_behind()
	await _at(10.45)
	_turn(92.0, -6.0, 0.5)   # (round to the camera screens on the west wall)


## The flashlight dying in the corridor; a man at the far end; in the dark, nearer; the light: no one.
func corredor() -> void:
	_lights(false)
	_place(Vector3(10.0, 0, 0.1), 90.0, -2.0)
	Sim.sim.mind.battery = 6.0   # (low: it flickers)
	player.light_on = true
	await _at(0.8)
	_walk("move_forward", 2.6)
	await _at(4.2)
	player.light_on = false   # (it dies)
	Sim.sim.mind.battery = 0.0
	_hold_dread = 0.7
	await _at(5.0)
	_stand_him(Vector3(-3.5, 0, 0.35))
	_turn(rad_to_deg(_yaw) - 1.0, -1.0, 1.5)
	await _at(8.6)
	_hold_dread = 0.9
	_stand_him(player.global_position + Vector3(-2.7, 0, 0.05), true, "Tilt")
	AudioDirector.play_sfx("slam", -12.0, 0.6)
	_walk("move_back", 0.35)
	_turn(rad_to_deg(_yaw), 2.0, 0.25)
	await _at(10.6)
	_hold_dread = -1.0
	Sim.sim.mind.battery = 9.0
	player.light_on = true


## For the social cut's jump scare (Allan, 19/10: "um susto do caralho"): the corridor in the beam;
## far down it, at the edge of the light, the other Hellem standing still; the flashlight dies; it
## comes back and she is gone; the breath out; he turns round, and she is right there, her face a
## hand from his, in his own beam. The cut ends on her (the edit adds the hit and the scream).
func susto() -> void:
	_lights(false)
	_place(Vector3(10.0, 0, 0.1), 90.0, -2.0)
	Sim.sim.mind.battery = 9.0
	player.light_on = true
	_hold_dread = 0.4
	await _at(0.6)
	_walk("move_forward", 2.2)
	await _at(2.2)
	var far := _ghost(player.global_position + Vector3(-4.6, 0, 0.3), 0.35)
	await _at(5.2)
	_hold_dread = 0.85
	Sim.sim.mind.battery = 6.0   # (the beam stutters)
	await _at(6.0)
	player.light_on = false   # (it dies: the dark, his heart)
	Sim.sim.mind.battery = 0.0
	await _at(7.4)
	far.queue_free()
	Sim.sim.mind.battery = 9.0
	player.light_on = true   # (back: no one there)
	_hold_dread = 0.5
	_turn(rad_to_deg(_yaw) + 4.0, -1.0, 1.4)
	await _at(9.4)
	var behind := -player.global_transform.basis.z   # (where he faces now: she goes the other way)
	behind.y = 0.0
	_ghost(player.global_position - behind.normalized() * 0.78, 0.9)
	_sway = 0.4
	_turn(rad_to_deg(_yaw) + 180.0, -5.0, 0.5)   # (round, and she is there)


## The social cut's punch line (Allan, 19/10: after the scare she gives him a big punch in the face,
## then from her eyes we watch him go down "parecendo uma batata"). Both moves are Meshy library
## clips on the game's own rigs (Right Uppercut from Guard on Hellem, Shot and Fall Backward on the
## operator; dev/social_models, not shipped). Her fist is followed bone by bone: the hit lands on the
## frame her right hand is nearest his face, never before; then the view is hers.
const UPPERCUT := "res://dev/social_models/hellem_uppercut.glb"
const FALL := "res://dev/social_models/operator_fall.glb"


func soco() -> void:
	_lights(false)
	_place(Vector3(7.6, 0, 0.1), -90.0, -12.0)
	Sim.sim.mind.battery = 9.0
	player.light_on = true
	_sway = 0.4
	await get_tree().process_frame
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var her := _ghost(player.global_position + fwd * 0.62, 0.9, UPPERCUT)
	var anim := her.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var clip := anim.get_animation_list()[0]
	anim.play(clip)
	anim.speed_scale = 0.0   # (her guard, held)
	var hand := _bone(her, "righthand")
	# Where in her clip the fist is nearest his chin (past the wind-up): sampled pose by pose first.
	var chin := player.camera.global_position + Vector3(0, -0.12, 0)
	var length := anim.get_animation(clip).length
	var hit_at := 0.0
	var best := INF
	var k := 0.25
	while k < length:
		anim.seek(k, true)
		var d: float = (hand.call() as Vector3).distance_to(chin)
		if d < best:
			best = d
			hit_at = k
		k += 1.0 / 60.0
	anim.seek(0.0, true)
	await _at(0.5)
	anim.speed_scale = 1.15
	while anim.current_animation_position < hit_at and _t < 2.5:
		await get_tree().process_frame
	_hit_t = _t
	print("soco: hit at %.2f s (clip %.2f s), fist %.2f m from his chin" % [_t, hit_at, best])
	_turn(rad_to_deg(_yaw) - 9.0, 28.0, 0.12)   # (his head snaps back and up)
	player.camera.rotation.z = deg_to_rad(-8.0)
	await _at(_hit_t + 0.22)
	_her_view(her)


var _hit_t := 0.0


## Over her shoulder: the operator (his own model, the fall clip) where he stood, going down backwards.
func _her_view(her: Node3D) -> void:
	var at := player.global_position
	var her_pos := her.global_position
	var eye := her_pos + Vector3(0, 1.56, 0)
	player.visible = false   # (his first-person arms and torch out; his whole body stands in)
	var him := (load(FALL) as PackedScene).instantiate() as Node3D
	station.add_child(him)
	him.global_position = at
	him.look_at(Vector3(her_pos.x, at.y, her_pos.z), Vector3.UP, true)
	var a := him.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	a.play(a.get_animation_list()[0])
	a.seek(0.15, true)
	a.speed_scale = 1.3
	var fill := OmniLight3D.new()   # (her torch-less dark: a cold light over him so he reads)
	fill.light_color = Color(0.72, 0.8, 0.95)
	fill.light_energy = 0.8
	fill.omni_range = 4.0
	station.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = player.camera.fov
	station.add_child(cam)
	# Just behind her right shoulder: her fist still up in the frame, him going down past it.
	var d := (at - her_pos)
	d.y = 0.0
	d = d.normalized()
	var right := d.cross(Vector3.UP)
	cam.global_position = eye - d * 0.7 + right * 0.62 - Vector3(0, 0.1, 0)
	fill.global_position = cam.global_position + Vector3(0, 0.6, 0) + d * 0.6
	cam.look_at(at + Vector3(0, 1.1, 0))
	cam.current = true
	# The view follows him down to the floor.
	var down := at + d * 1.0 + Vector3(0, 0.2, 0)
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(0.4)
	t.tween_method(func(k: float) -> void: cam.look_at((at + Vector3(0, 1.1, 0)).lerp(down, k)), 0.0, 1.0, 1.4)


## A bone's world position, read live (for the hit's timing).
func _bone(model: Node3D, name_part: String) -> Callable:
	for sk in model.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for i in skel.get_bone_count():
			if skel.get_bone_name(i).to_lower().replace("_", "").contains(name_part):
				return func() -> Vector3: return skel.global_transform * skel.get_bone_global_pose(i).origin
	return func() -> Vector3: return model.global_position + Vector3(0, 1.4, 0)


## The other Hellem standing here, facing the eyes: pale and dim, nothing lit in her but what the
## flashlight reaches (CitySet's model; the epilogue's apparition does the same).
func _ghost(at: Vector3, glow: float, model: String = "") -> Node3D:
	var her := (CitySet.MARA if model == "" else load(model) as PackedScene).instantiate() as Node3D
	station.add_child(her)
	her.global_position = Vector3(at.x, player.global_position.y, at.z)
	var eye := player.camera.global_position
	her.look_at(Vector3(eye.x, her.global_position.y, eye.z), Vector3.UP, true)
	for mi in her.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var src := m.get_active_material(0) as BaseMaterial3D
		var dim := StandardMaterial3D.new()
		if src:
			dim.albedo_texture = src.albedo_texture
			dim.normal_enabled = src.normal_enabled
			dim.normal_texture = src.normal_texture
		dim.albedo_color = Color(0.5, 0.5, 0.52)
		dim.roughness = 0.9
		m.material_override = dim
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := her.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty() and model == "":
		var anim := ap[0] as AnimationPlayer
		for clip in anim.get_animation_list():
			if str(clip).to_lower().contains("idle"):
				anim.play(clip)
				anim.speed_scale = 0.3   # (barely breathing)
				break
	# A cold light from under her chin, up her face: all of her the dark lets show.
	var under := OmniLight3D.new()
	under.light_color = Color(0.72, 0.82, 1.0)
	under.light_energy = glow
	under.omni_range = 0.9
	under.omni_attenuation = 1.6
	under.shadow_enabled = false   # (the nose's own shadow up the face read as a hole)
	her.add_child(under)
	var to_eye := (Vector3(eye.x, 0, eye.z) - Vector3(at.x, 0, at.z)).normalized()
	under.global_position = her.global_position + Vector3(0, 1.3, 0) + to_eye * 0.38
	return her


## The generator coughing on its last diesel; the lights stutter and die; the dark; the light.
func apagao() -> void:
	_place(Vector3(0.7, 0, -4.4), 10.0, -6.0)
	await _at(0.6)
	Sim.sim.upkeep.fuel = 2.0   # (it sputters: the lights stutter)
	AudioDirector.play_at("motor", Vector3(-8.3, 0.8, 6.3), station, -2.0, 0.6)
	_turn(35.0, -2.0, 2.4)
	await _at(4.6)
	Sim.sim.upkeep.fuel = 0.001   # (dry: it dies)
	_hold_dread = 0.7
	await _at(5.6)
	_stand_him(Vector3(0.05, 0, -1.65), false, "Tilt")   # (in the doorway, against the corridor's emergency lamps)
	_rim(1.2)
	_turn(176.0, -3.0, 3.0)
	await _at(10.0)
	_hold_dread = -1.0
	player.light_on = true
	await _at(11.6)
	AudioDirector.play_at("slam", Vector3(-6.0, 1.2, 0.0), station, -6.0, 0.8)
	_turn(150.0, -1.0, 0.6)


## The panel trips in a spray of sparks, the room goes dark, the panel catches; the extinguisher.
func fogo() -> void:
	_place(Vector3(-8.7, 0, 3.4), 85.0, -6.0)
	await _at(1.2)
	Sim.sim.power._trip()   # (sparks, the room dark, the contacts hot)
	await _at(2.7)
	Sim.sim.fire.heat = 1.05   # (it catches)
	await _at(3.2)
	_walk("move_back", 0.45)
	_turn(80.0, 2.0, 1.2)
	await _at(7.5)
	var ext: Extinguisher = station._extinguisher
	_look_at(ext.global_position + Vector3(0, 0.3, 0), 0.9)
	await _at(8.4)
	_walk("move_forward", 0.55)
	await _at(9.3)
	ext._take()
	await _at(10.8)
	_look_at(station._fire_view.global_position + Vector3(0, 0.3, 0), 1.0)
	await _at(12.0)
	_walk("move_forward", 0.8)
	await _at(13.2)
	_look_at(station._fire_view.global_position + Vector3(0, 0.3, 0), 0.4)
	await _at(13.8)
	ext.dev_spray = true
	await _at(21.5)
	ext.dev_spray = false


## No air: the view closing in, his breath, heavy legs, the corridor towards the power room.
func ar() -> void:
	_place(Vector3(3.0, 0, 0.0), 90.0, -3.0)
	Sim.sim.meters["co2"] = 1350.0
	await _at(0.5)
	_walk("move_forward", 6.5)
	await _at(4.0)
	_turn(98.0, -6.0, 3.0)
	await _at(7.0)
	_lights(false)
	player.light_on = true
	await _at(9.0)
	_turn(70.0, -14.0, 3.5)
	await _at(13.0)
	_turn(80.0, -30.0, 2.0)


func _physics_process(delta: float) -> void:
	if _name == "ar" and Sim.sim:   # (the air going: it gets worse as he goes)
		Sim.sim.meters["co2"] = minf(1600.0, float(Sim.sim.meters["co2"]) + 30.0 * delta)


## 04:12: the Eco. The camera feeds go to snow, the lights stutter, the radio roars.
func eco() -> void:
	_place(Vector3(-0.6, 0, -4.8), 60.0, -8.0)
	await _at(1.5)
	_turn(88.0, -6.0, 3.0)
	await _at(8.0)
	_turn(10.0, -10.0, 2.6)


# ---------------------------------------------------------------- "vendeu zero" (Allan, 20/10)

## The blast door at the corridor's end, shut, lit, and nothing happening: the "FNAF is a bear at a
## door" beat. The edit lays a cricket over it.
func porta() -> void:
	_place(Vector3(8.6, 0, 0.1), -90.0, -3.0)
	_sway = 0.25


## The radio's own screen reads "VENDAS: 0", blinking like a fault light, in the dark room.
func vendas() -> void:
	_sign("VENDAS: 0", Color(1.0, 0.25, 0.18), true)


## The same screen, the demo's news: "CAPÍTULO 1: GRÁTIS" lit green, steady (Allan, 20/10).
func gratis() -> void:
	_sign("CAPÍTULO 1\nGRÁTIS", Color(0.35, 1.0, 0.45), false)


func _sign(text: String, color: Color, blink: bool) -> void:
	var radio := station.get_node("RadioChair") as Node3D
	var at := radio.global_position + Vector3(0.0, 1.32, -0.85)
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = 96
	sign.pixel_size = 0.0016
	sign.modulate = color
	sign.outline_size = 0
	sign.shaded = false
	sign.no_depth_test = false
	station.add_child(sign)
	sign.global_position = at
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 0.6
	glow.omni_range = 1.4
	station.add_child(glow)
	glow.global_position = at + Vector3(0, 0, 0.25)
	_place(radio.global_position + Vector3(0.0, 0, 1.1), 0.0, -8.0)
	_look_at(at, 0.01)
	_sway = 0.3
	if not blink:
		return
	var t := create_tween().set_loops()
	t.tween_callback(func() -> void: sign.visible = true; glow.visible = true)
	t.tween_interval(0.7)
	t.tween_callback(func() -> void: sign.visible = false; glow.visible = false)
	t.tween_interval(0.35)


## Hellem at her mug looks at the operator, then turns her back on him and drinks: "até a Hellem
## desistiu".
func desistiu() -> void:
	var mara := station._mara
	_place(Vector3(-0.4, 0, -3.7), -90.0, -6.0)
	await get_tree().process_frame
	mara._face(player.global_position - mara.global_position, true)
	_look_at(mara.global_position + Vector3(0, 1.45, 0), 0.01)
	_sway = 0.3
	await _at(2.6)
	mara._face(mara.global_position - player.global_position)   # (round, her back to him)
	await _at(5.2)
	mara._play_once("z/mug_stand")
	_turn(rad_to_deg(_yaw), rad_to_deg(_pitch) - 1.0, 4.0)


## The robot in the tunnel driving into the wall, backing off and driving into it again: "o único
## que jogou foi o robô". A camera stands off to its side; a work light so it reads.
func robo_parede() -> void:
	var robot := station.robot
	var tunnel := station.tunnel
	await get_tree().physics_frame
	(station.consoles["robot"] as RobotConsole).lift_state = "down"
	station.lift.position.y = -Station.TUNNEL_DEPTH
	var space := robot.get_world_3d().direct_space_state
	var at := tunnel.to_global(Vector3(0, 0, -26.0))
	robot.global_position = at
	await get_tree().physics_frame
	at = robot.global_position
	# The nearest wall round it: it will face that, 1.6 m off.
	var best := Vector3.ZERO
	var best_d := INF
	for i in 16:
		var dir := Vector3(sin(i * TAU / 16), 0, cos(i * TAU / 16))
		var from := at + Vector3(0, 0.4, 0)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 8.0, 1, [robot.get_rid()]))
		if h and from.distance_to(h["position"]) < best_d:
			best_d = from.distance_to(h["position"])
			best = dir
	robot.global_position = at - best * maxf(0.0, 1.6 - best_d) if best_d < 1.6 else at + best * (best_d - 1.6)
	robot.look_at(robot.global_position + best, Vector3.UP)
	robot.velocity = Vector3.ZERO
	robot.carried = false
	robot._approach = {}
	robot.returning = false
	robot.set_light("lamp")
	print("robo_parede: wall %.2f m off" % best_d)
	var cam := Camera3D.new()
	cam.fov = 55.0
	station.add_child(cam)
	var side := best.cross(Vector3.UP).normalized()
	cam.global_position = robot.global_position - best * 1.3 + side * 0.9 + Vector3(0, 1.0, 0)
	cam.look_at(robot.global_position + best * 0.9 + Vector3(0, 0.3, 0))
	cam.current = true
	var work := OmniLight3D.new()
	work.light_color = Color(1.0, 0.85, 0.65)
	work.light_energy = 1.4
	work.omni_range = 6.0
	station.add_child(work)
	work.global_position = cam.global_position + Vector3(0, 1.0, 0) - side * 0.6
	# Into the wall, a clank and a jolt, back off, again: moved by hand (its own physics off), each run
	# a little more stubborn than the last.
	robot.set_physics_process(false)
	var start := robot.global_position
	var stop_at := start + best * 1.05
	var pitch0 := robot.rotation.x
	for n in 3:
		await _at(0.8 + n * 3.4)
		var run := create_tween()
		run.tween_property(robot, "global_position", stop_at, 1.1 - n * 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await run.finished
		AudioDirector.play_at("clank", stop_at + Vector3(0, 0.4, 0), station, 2.0, 0.8)
		var jolt := create_tween()
		jolt.tween_property(robot, "global_position", stop_at - best * 0.12, 0.08)
		jolt.parallel().tween_property(robot, "rotation:x", pitch0 + deg_to_rad(6.0), 0.08)
		jolt.tween_property(robot, "rotation:x", pitch0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		jolt.tween_interval(0.5)
		jolt.tween_property(robot, "global_position", start, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await jolt.finished
