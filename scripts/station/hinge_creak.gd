class_name HingeCreak
extends Node3D
## A heavy door's hinges groan for as long as its leaf swings, and as hard as it swings: the groan
## swells as the leaf gathers speed, rises in pitch with it and stops with the leaf (a 0.6 s creak
## played once at the start of a 2.4–3.2 s swing left most of the swing silent). It watches the leaf's
## own rotation, so whatever moves the leaf (a tween, a cutscene, a loaded pose) is heard alike.
## With the "creak_loop" stream it drives one looping player; without it, it chains "creak"
## one-shots on two players of its own, whose volume follows the speed the whole time (they die with
## the leaf, not 0.6 s after it).

const FULL_SPEED := 50.0   # degrees a second at which the hinge groans at full voice
const QUIET := 3.0         # below this the hinge is silent
const SHOT_EVERY := 0.42   # one-shot fallback: a new creak as the last one fades (it is 0.6 s long)

var leaf: Node3D
var volume_db: float = -2.0
var pitch: float = 0.6
var _last: Basis
var _known: bool = false
var _voice: float = 0.0        # 0 silent … 1 full, eased (attack and release in a few frames)
var _loop: AudioStreamPlayer3D
var _shots: Array[AudioStreamPlayer3D] = []
var _turn: int = 0
var _next_shot: float = 0.0
var _hushed: bool = false      # stop_now(): silent until the leaf has stopped
## The leaf's angular speed in degrees a second, as of the last frame (for dev/audio_sync).
var speed: float = 0.0


## A hinge for `leaf`, heard from `at` (world space), added under `parent`.
static func attach(parent: Node, leaf_node: Node3D, at: Vector3, volume: float = -2.0, base_pitch: float = 0.6) -> HingeCreak:
	var h := HingeCreak.new()
	h.name = "HingeCreak"
	h.leaf = leaf_node
	h.volume_db = volume
	h.pitch = base_pitch
	parent.add_child(h)
	h.global_position = at
	return h


func _process(delta: float) -> void:
	if leaf == null or not is_instance_valid(leaf) or delta <= 0.0:
		return
	var now := leaf.global_basis.orthonormalized()
	if not _known:
		_last = now
		_known = true
		return
	speed = rad_to_deg((_last.inverse() * now).get_rotation_quaternion().get_angle()) / delta
	_last = now
	if speed > 720.0:   # posed in one frame (a loaded save), not swung
		speed = 0.0
	var target := clampf((speed - QUIET) / (FULL_SPEED - QUIET), 0.0, 1.0)
	if _hushed:
		target = 0.0
		_hushed = speed >= QUIET
	# it swells with the leaf and dies the moment the leaf stops (a slammed leaf stops dead)
	_voice = move_toward(_voice, target, delta * (12.0 if target > _voice else 30.0))
	if _loop == null and AudioDirector.stream("creak_loop") != null:
		_loop = AudioDirector.loop_3d("creak_loop", self, "SFX", -80.0)
		_loop.autoplay = false
		_loop.stop()
	if _loop:
		_drive_loop()
	else:
		_drive_shots(delta)


## The leaf hit something and stopped dead: the groan dies away from this frame, in the ~30 ms it
## takes the impact to sound (a hard cut left a hole of silence before the slam).
func stop_now() -> void:
	_hushed = true


func _drive_loop() -> void:
	if _voice <= 0.0:
		if _loop.playing:
			_loop.stop()
		return
	_loop.volume_db = volume_db + linear_to_db(maxf(_voice, 0.001))
	_loop.pitch_scale = pitch * lerpf(0.8, 1.2, _voice)
	if not _loop.playing:
		_loop.play()
		AudioDirector.played.emit("creak_loop", global_position)   # (dev/audio_sync logs what starts)


func _drive_shots(delta: float) -> void:
	if _shots.is_empty():
		for i in 2:
			var p := AudioStreamPlayer3D.new()
			p.stream = AudioDirector.stream("creak")
			p.bus = "SFX"
			p.unit_size = 3.0
			add_child(p)
			_shots.append(p)
	_next_shot -= delta
	if _voice <= 0.0:
		_next_shot = 0.0
		for p in _shots:
			if p.playing:
				p.stop()
		return
	if _next_shot <= 0.0:
		_next_shot = SHOT_EVERY
		_turn = (_turn + 1) % _shots.size()
		_shots[_turn].pitch_scale = pitch * lerpf(0.85, 1.15, _voice) * randf_range(0.97, 1.03)
		_shots[_turn].play()
		AudioDirector.played.emit("creak", global_position)   # (dev/audio_sync logs what starts)
	for p in _shots:
		p.volume_db = volume_db + linear_to_db(maxf(_voice, 0.001))
