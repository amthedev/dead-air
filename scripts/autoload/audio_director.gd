extends Node
## Sound (PROMPT_MESTRE §8, docs/PONTOS_CEGOS.md §2). Every effect and loop is a file in
## res://assets/audio/sfx/, made by tools/audio/foundry.py: procedural (no recordings, no
## licences), 44.1 kHz, loops that join without a click, and several takes of whatever repeats
## (<name>_1.wav, <name>_2.wav...), of which a different one plays each time. tools/audio/report.py
## measures them (the AI cannot hear). A name with no file falls back to the old in-code synthesis
## below, so a missing file never means silence.

const SFX_DIR := "res://assets/audio/sfx/"
const RATE := 22050   # the fallback synthesis only
## Every name the game plays. The foundry makes a file (or takes) for each; tests check it.
const NAMES := ["click", "relay", "breaker", "step", "step_concrete", "step_wet", "step_puddle",
	"step_metal", "chair", "page", "drawer", "door_creak", "shelf_slide", "beep", "blip", "button",
	"thunk", "tape", "hum", "hum_load", "lift", "static", "drone", "motor", "babble", "drip", "vent",
	"torch", "eco"]
const ALIASES := {"step": "step_concrete"}
## Players in this group are 3D sounds whose line to the listener RoomAcoustics checks for walls
## (meta "dry_bus": the bus they play on when nothing is in the way).
const OCCLUDABLE := "occludable_sound"

## A one-shot 3D sound placed in the world, before it starts (RoomAcoustics checks it for walls).
signal placed(player: AudioStreamPlayer3D)

var _takes: Dictionary = {}    # name -> Array[AudioStream] (its files, found on first use)
var _last: Dictionary = {}     # name -> the take played last (never the same twice in a row)
var _synth: Dictionary = {}    # name -> AudioStreamWAV (the fallback, made on first use)
var _loops: Dictionary = {}    # name -> AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func stream(name: String) -> AudioStream:
	var takes := takes_of(name)
	if takes.is_empty():
		return synth(name)
	if takes.size() == 1:
		return takes[0]
	var i := randi() % takes.size()
	if _last.has(name):
		i = randi() % (takes.size() - 1)
		if i >= int(_last[name]):
			i += 1
	_last[name] = i
	return takes[i]


## The files for `name`: <name>.ogg / <name>.wav, or its numbered takes.
func takes_of(name: String) -> Array:
	name = ALIASES.get(name, name)
	if not _takes.has(name):
		var found: Array = []
		for ext in ["ogg", "wav"]:
			if ResourceLoader.exists(SFX_DIR + name + "." + ext):
				found.append(load(SFX_DIR + name + "." + ext))
				break
		if found.is_empty():
			var k := 1
			while ResourceLoader.exists("%s%s_%d.wav" % [SFX_DIR, name, k]):
				found.append(load("%s%s_%d.wav" % [SFX_DIR, name, k]))
				k += 1
		_takes[name] = found
	return _takes[name]


## The old in-code synthesis (22 kHz, one take), kept as the fallback for a name with no file.
func synth(name: String) -> AudioStream:
	name = ALIASES.get(name, name)
	if _synth.has(name):
		return _synth[name]
	var s: AudioStreamWAV
	match name:
		"click": s = _wav(_transient(0.03, 2600.0, 0.9, 140.0))
		"relay": s = _wav(_concat([_transient(0.025, 1800.0, 1.0, 90.0), _silence(0.035), _transient(0.04, 900.0, 0.7, 60.0)]))
		"breaker": s = _wav(_concat([_transient(0.09, 500.0, 1.0, 45.0), _transient(0.25, 120.0, 0.6, 30.0)]))
		"step_concrete", "step_wet", "step_puddle", "step_metal": s = _wav(_transient(0.09, 380.0, 0.8, 70.0))
		"chair", "page", "drawer", "door_creak", "shelf_slide": s = _wav(_sweep(0.22, 260.0, 190.0, 0.25))
		"beep": s = _wav(_tone(0.12, 1046.0, 0.35))
		"blip": s = _wav(_tone(0.05, 1568.0, 0.25))
		"button": s = _wav(_transient(0.012, 4000.0, 0.6, 400.0))
		"thunk": s = _wav(_transient(0.18, 160.0, 1.0, 25.0))
		"tape": s = _wav(_noise_loop(1.0, 0.12, 0.6), true)
		"hum", "hum_load", "lift": s = _wav(_hum(1.0), true)
		"static": s = _wav(_noise_loop(2.0, 0.5, 0.0), true)
		"drone": s = _wav(_drone(4.0), true)
		"motor": s = _wav(_motor(1.0), true)
		"babble": s = _wav(_babble(3.0), true)
		"drip": s = _wav(_drip(0.35))
		"vent": s = _wav(_vent(3.0), true)
		"torch": s = _wav(_noise_loop(1.0, 0.3, 0.55), true)   # a gas torch's roar
		"eco": s = _wav(_eco(5.0))
		_:
			push_warning("AudioDirector: no sound called '%s'" % name)
			return null
	_synth[name] = s
	return s


func play_sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = bus
	add_child(player)
	player.play()
	_free_when_done(player, player.stream, pitch)


func play_at(name: String, position: Vector3, parent: Node, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = "SFX"
	player.unit_size = 3.0
	_occludable(player)
	parent.add_child(player)
	player.global_position = position
	placed.emit(player)
	player.play()
	_free_when_done(player, player.stream, pitch)


## A one-shot never outlives its sound: a looping stream played as one (the lift's motor used to
## start a loop every 0.45 s and never stop them) plays one pass, fades and goes.
func _free_when_done(player: Node, s: AudioStream, pitch: float) -> void:
	player.connect("finished", player.queue_free)
	var wav := s as AudioStreamWAV
	if wav and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		var pass_s := s.get_length() / maxf(pitch, 0.05)
		var t := player.create_tween()
		t.tween_interval(maxf(pass_s - 0.05, 0.0))
		t.tween_property(player, "volume_db", -60.0, 0.05)
		t.tween_callback(player.queue_free)


## A looping 3D emitter attached to `parent` (generator hum, pump motor...).
func loop_3d(name: String, parent: Node3D, bus: String = "Ambience", volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(name)
	player.bus = bus
	player.volume_db = volume_db
	player.unit_size = 4.0
	player.autoplay = true
	_occludable(player)
	parent.add_child(player)
	return player


func _occludable(player: AudioStreamPlayer3D) -> void:
	player.add_to_group(OCCLUDABLE)
	player.set_meta("dry_bus", player.bus)


## A global 2D loop by name, created on first use.
func set_loop(name: String, volume_db: float, pitch: float = 1.0, bus: String = "Ambience") -> void:
	var player: AudioStreamPlayer = _loops.get(name)
	if player == null:
		player = AudioStreamPlayer.new()
		player.stream = stream(name)
		player.bus = bus
		add_child(player)
		_loops[name] = player
	player.volume_db = volume_db
	player.pitch_scale = pitch
	if volume_db <= -60.0:
		player.stop()
	elif not player.playing:
		player.play()


func stop_all_loops() -> void:
	for name in _loops:
		(_loops[name] as AudioStreamPlayer).stop()


# ---------------------------------------------------------------- synthesis (float arrays −1..1)

func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


## Click/knock: filtered noise burst with a decaying low "body" tone.
func _transient(length: float, brightness: float, amp: float, body_hz: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var a := clampf(brightness / RATE * TAU, 0.0, 1.0)
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t / (length * 0.25))
		lp += (randf_range(-1.0, 1.0) - lp) * a
		out[i] = (lp * 0.8 + sin(TAU * body_hz * t) * 0.6 * exp(-t / (length * 0.5))) * env * amp
	return out


func _tone(length: float, hz: float, amp: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 200.0) * minf(1.0, (length - t) * 60.0)
		out[i] = (sin(TAU * hz * t) * 0.8 + sin(TAU * hz * 2.0 * t) * 0.15) * env * amp
	return out


func _sweep(length: float, from_hz: float, to_hz: float, amp: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(from_hz, to_hz, t) / RATE
		var grit := 0.6 + 0.4 * randf()
		out[i] = sin(phase) * sin(PI * t) * amp * grit
	return out


func _noise_loop(length: float, amp: float, smooth: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		lp = lerpf(randf_range(-1.0, 1.0), lp, smooth)
		out[i] = lp * amp
	return out


## Mains hum: 60 Hz (Brazil) with harmonics; one second holds whole cycles, so it loops cleanly.
func _hum(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 60.0 * t) * 0.5 + sin(TAU * 120.0 * t) * 0.3 + sin(TAU * 180.0 * t) * 0.15
			+ sin(TAU * 300.0 * t) * 0.06 + randf_range(-0.03, 0.03)) * 0.5
	return out


## Low room tone for the station: brown noise plus a faint 40 Hz.
func _drone(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var brown := 0.0
	for i in n:
		var t := float(i) / RATE
		brown = clampf(brown + randf_range(-0.02, 0.02), -1.0, 1.0)
		out[i] = brown * 0.5 + sin(TAU * 40.0 * t) * 0.12 * (0.7 + 0.3 * sin(TAU * 0.25 * t))
	# Crossfade the ends so the loop has no click.
	var fade := int(0.2 * RATE)
	for i in fade:
		var w := float(i) / fade
		out[i] = out[i] * w + out[n - fade + i] * (1.0 - w)
	return out


## Pump/robot motor: a buzzing 33 Hz pulse train.
func _motor(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var saw := fmod(t * 33.0, 1.0) * 2.0 - 1.0
		out[i] = (saw * 0.35 + sin(TAU * 99.0 * t) * 0.2 + randf_range(-0.05, 0.05)) * 0.6
	return out


## Mara's "radio voice" (Allan chose subtitles + processed radio, Portão A): noise shaped by two
## moving formants and a syllable envelope. It reads as speech buried in static without words.
func _babble(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1 := _Resonator.new(600.0, 0.97)
	var f2 := _Resonator.new(1500.0, 0.96)
	var syllable := 0.0
	var syllable_len := 0.18
	var t_syl := 0.0
	for i in n:
		var t := float(i) / RATE
		t_syl += 1.0 / RATE
		if t_syl >= syllable_len:
			t_syl = 0.0
			syllable_len = randf_range(0.11, 0.26)
			f1.set_freq(randf_range(350.0, 850.0))
			f2.set_freq(randf_range(1000.0, 2300.0))
			syllable = 0.0 if randf() < 0.15 else randf_range(0.6, 1.0)
		var env := sin(PI * t_syl / syllable_len) * syllable
		var src := randf_range(-1.0, 1.0) * 0.4 + (fmod(t * randf_range(110.0, 130.0), 1.0) - 0.5) * 0.8
		out[i] = (f1.process(src) * 0.6 + f2.process(src) * 0.4) * env * 0.5
	var fade := int(0.05 * RATE)
	for i in fade:
		out[i] *= float(i) / fade
		out[n - 1 - i] *= float(i) / fade
	return out


class _Resonator:
	var a1: float
	var a2: float
	var y1: float = 0.0
	var y2: float = 0.0
	var r: float

	func _init(freq: float, radius: float) -> void:
		r = radius
		set_freq(freq)

	func set_freq(freq: float) -> void:
		a1 = 2.0 * r * cos(TAU * freq / RATE)
		a2 = -r * r

	func process(x: float) -> float:
		var y := x * (1.0 - r) + a1 * y1 + a2 * y2
		y2 = y1
		y1 = y
		return y


## A water drop on a puddle: a short falling sine "plink" with a soft splash.
func _drip(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(1900.0, 900.0, minf(t / 0.05, 1.0))
		phase += TAU * f / RATE
		out[i] = sin(phase) * exp(-t / 0.035) * 0.6 + randf_range(-1.0, 1.0) * exp(-t / 0.01) * 0.15
	return out


## Ventilation: low-passed noise with a slow fan beat; loops seamlessly via crossfade.
func _vent(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.08
		lp2 += (lp - lp2) * 0.1
		out[i] = lp2 * 1.6 * (0.85 + 0.15 * sin(TAU * 2.0 * t)) + sin(TAU * 60.0 * t) * 0.03
	var fade := int(0.3 * RATE)
	for i in fade:
		var w := float(i) / fade
		out[i] = out[i] * w + out[n - fade + i] * (1.0 - w)
	return out


## The Eco: a downward sub sweep under a swelling wall of static that cuts to nothing.
func _eco(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / length / RATE
		phase += TAU * lerpf(90.0, 28.0, t) / RATE
		var swell := smoothstep(0.0, 0.7, t) * (1.0 - smoothstep(0.82, 0.86, t))
		out[i] = (sin(phase) * 0.7 + randf_range(-1.0, 1.0) * 0.45 * swell) * swell
	return out


func _silence(length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	return out


func _concat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out.append_array(p)
	return out
