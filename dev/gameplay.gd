extends Node
## Dev: gameplay clips for social media cuts (Allan, 18/10: "pedaços de gameplay" that make people
## want to play; no explaining, no text on screen). First person, the game's own systems: the player
## is driven through its input actions (walk) and its head is turned with a little hand-held sway;
## the night's events (the man in the dark, the blackout, the panel fire, foul air, the Eco) are set
## off by the same calls the game makes. No HUD, no notes, no subtitles, no voices.
##   tools/godot_slot.sh $GODOT --path . --write-movie dev/out/gameplay/<clip>.avi --fixed-fps 60 \
##       --resolution 1920x1080 res://dev/gameplay.tscn -- --clip=<clip>
## Clips: cadeira, corredor, apagao, fogo, ar, eco. Each quits itself when done.

const CLIPS := {
	"cadeira": {"mission": "m01", "seconds": 13.0, "dark": true},
	"corredor": {"mission": "m01", "seconds": 13.5, "dark": true},
	"apagao": {"mission": "m01", "seconds": 13.0},
	"fogo": {"mission": "m01", "seconds": 27.0},
	"ar": {"mission": "m02", "seconds": 15.0},
	"eco": {"mission": "m01", "seconds": 14.0, "advance_to": "04:11:52"},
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
