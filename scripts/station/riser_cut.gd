class_name RiserCut
extends Node
## Night five: the operator cuts the K cable in the K-49 shaft himself, as a scene and not a button
## (Allan, 18/10: "o corte do cabo vira uma cena física"). He is brought to face the cable, takes the
## insulated cutters off their hook into his hand, sets their jaws on the cable and squeezes: the
## view shakes and the live cable's buzz climbs for a second and a half, then it snaps. A white
## flash, the sparks, the station's lights drop for a few seconds and, in the dark, his own voice
## (the ENSAIO): "Se você me cortar, corta você junto." The Simulation hears of the cut on the snap.

signal snapped

const HIT := preload("res://assets/audio/scare/scare_hit.wav")
const VOICE := preload("res://assets/audio/scare/voice_n5_cut.wav")
const TAKE := 0.7      # the cutters from the hook to his hand
const REACH := 0.6     # from his hand to the cable
const STRAIN := 1.5    # squeezing
const DARK := 2.8      # the lights out after the snap

var station: Station
var _cable: Vector3          # the cable under the box (world)
var _hook: Node3D            # where the cutters hung
var _t: float = 0.0
var _phase: String = "face"
var _shake: float = 0.0
var _buzz: AudioStreamPlayer3D


func _init(p_station: Station, cable_at: Vector3) -> void:
	station = p_station
	_cable = cable_at
	name = "RiserCut"


func _ready() -> void:
	var p := station.player
	p.light_on = true
	# His flashlight clipped to his vest while both hands work the cutters: the cable lit, nothing
	# else (the shaft is dark).
	var lamp := SpotLight3D.new()
	lamp.name = "VestLamp"
	lamp.light_color = Color(1.0, 0.92, 0.8)
	lamp.light_energy = 2.2
	lamp.spot_range = 4.0
	lamp.spot_angle = 26.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.12, -0.3, 0.05)
	p.camera.add_child(lamp)
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	# Face the cable from a step back, eyes on it.
	var stand := _cable + (p.global_position - _cable).normalized() * 0.75
	stand.y = p.global_position.y
	var to := _cable - Vector3(stand.x, p.camera.global_position.y, stand.z)
	var yaw := atan2(-to.x, -to.z)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(p, "global_position", stand, 0.6)
	t.tween_property(p, "rotation:y", p.rotation.y + wrapf(yaw - p.rotation.y, -PI, PI), 0.6)
	t.tween_property(p.head, "rotation:x", pitch, 0.6)
	t.chain().tween_callback(_take)


## The cutters off their hook into the hand, low on the right of the view.
func _take() -> void:
	p_pitch()
	var cutters := station._cutters
	if cutters == null:
		_snap()
		return
	_hook = cutters.get_parent() as Node3D
	var at := cutters.global_transform
	cutters.get_parent().remove_child(cutters)
	station.player.camera.add_child(cutters)
	cutters.global_transform = at
	var hand := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20), deg_to_rad(100), deg_to_rad(-15))), Vector3(0.18, -0.2, -0.42))
	AudioDirector.play_sfx("click", -8.0, 0.8)
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cutters, "transform", hand, TAKE)
	t.tween_interval(0.25)
	t.tween_callback(_reach)


## The jaws onto the cable. The camera looks at the cable, so the cable is at the centre of the
## view: the tool comes up from the lower right with its jaws (its top, the model's origin) on it.
func _reach() -> void:
	var cutters := station._cutters
	var cam := station.player.camera
	var length := _length(cutters)
	var aim := cam.to_local(_cable)
	var grip := Vector3(0.16, -0.24, aim.z * 0.55)
	# The jaws are at the model's top (its origin): +Y out to the cable, the handles down to the hand.
	var y := (aim - grip).normalized()
	var x := y.cross(Vector3(0, 0, 1)).normalized()
	var basis := Basis(x, y, x.cross(y)).orthonormalized()
	var origin := aim - y * 0.02
	length = length   # (kept: the reach is the jaws' own point)
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cutters, "transform", Transform3D(basis, origin), REACH)
	t.tween_callback(func() -> void:
		_phase = "strain"
		_t = 0.0
		AudioDirector.play_sfx("click", -4.0, 0.6)   # the jaws bite the insulation
		_buzz = AudioDirector.loop_3d("hum", station, "SFX", -14.0)
		if _buzz:
			_buzz.global_position = _cable)


## How long a tool is along its hanging axis (its meshes' extent in Y).
static func _length(tool: Node3D) -> float:
	var lo := INF
	var hi := -INF
	for mi in tool.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box := m.get_aabb()
		for i in 8:
			var p := tool.global_transform.affine_inverse() * (m.global_transform * box.get_endpoint(i))
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	return maxf(hi - lo, 0.1)


## The point of a tool farthest from the eyes: its business end, held out.
static func _tip(tool: Node3D, eyes: Vector3) -> Vector3:
	var best := tool.global_position
	var far := -1.0
	for mi in tool.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box := m.get_aabb()
		for i in 8:
			var p := m.global_transform * box.get_endpoint(i)
			var d := p.distance_to(eyes)
			if d > far:
				far = d
				best = p
	return best


func _process(delta: float) -> void:
	if _phase != "strain":
		_settle_shake(delta)
		return
	_t += delta
	var k := clampf(_t / STRAIN, 0.0, 1.0)
	_shake = 0.004 + 0.02 * k * k   # his arms shaking harder as he squeezes
	if _buzz:
		_buzz.pitch_scale = 0.6 + 1.4 * k
		_buzz.volume_db = lerpf(-14.0, 0.0, k)
	var cutters := station._cutters
	if cutters:   # the handles closing a little and trembling
		cutters.position += Vector3(sin(_t * 53.0), cos(_t * 41.0), 0) * 0.0006 * k
	_apply_shake()
	if _t >= STRAIN:
		_snap()


func _settle_shake(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(0.0, _shake - delta * 0.05)
	_apply_shake()


func _apply_shake() -> void:
	var cam := station.player.camera
	var t := Time.get_ticks_msec() / 1000.0
	cam.h_offset = sin(t * 61.0) * _shake
	cam.v_offset = sin(t * 47.0 + 1.3) * _shake


## It gives: the flash, the sparks, the dark and his own voice in it.
func _snap() -> void:
	_phase = "snap"
	_shake = 0.035
	if _buzz:
		_buzz.queue_free()
	var a := AudioStreamPlayer.new()
	a.stream = HIT
	a.volume_db = -4.0 - (12.0 if bool(Settings.get_value("access/reduce_effects")) else 0.0)
	add_child(a)
	a.play()
	var cutters := station._cutters
	if cutters and _hook:   # out of his hand: _cut_riser lays them on the floor
		cutters.get_parent().remove_child(cutters)
		_hook.add_child(cutters)
	snapped.emit()
	station._flicker = 1.0
	var lights := station._room_lights.duplicate()
	for light in lights:
		light.set_meta("off", true)
	get_tree().create_timer(0.7).timeout.connect(func() -> void:
		var v := AudioStreamPlayer.new()
		v.stream = VOICE
		v.bus = "Voice"
		add_child(v)
		v.play())
	get_tree().create_timer(DARK).timeout.connect(func() -> void:
		if not is_instance_valid(station):
			return
		for light in lights:
			if is_instance_valid(light):
				light.remove_meta("off")
		var p := station.player
		var vest := p.camera.get_node_or_null("VestLamp")
		if vest:
			vest.queue_free()
		p.camera.h_offset = 0.0
		p.camera.v_offset = 0.0
		p.set_physics_process(true)
		p.set_process_unhandled_input(true)
		queue_free())


## The player's pitch follows the head the scene turned (so his look does not jump back after).
func p_pitch() -> void:
	station.player._pitch = station.player.head.rotation.x
