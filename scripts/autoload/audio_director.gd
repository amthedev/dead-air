extends Node
## Procedural sound (PROMPT_MESTRE §8): every effect and loop is synthesized at startup into
## AudioStreamWAV, so the prototype needs no sound files and no licences. Real recordings can
## replace any entry later by putting res://assets/audio/sfx/<name>.ogg in place.

const RATE := 22050

var _streams: Dictionary = {}
var _loops: Dictionary = {}   # name -> AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_streams["click"] = _wav(_transient(0.03, 2600.0, 0.9, 140.0))
	_streams["relay"] = _wav(_concat([_transient(0.025, 1800.0, 1.0, 90.0), _silence(0.035), _transient(0.04, 900.0, 0.7, 60.0)]))
	_streams["breaker"] = _wav(_concat([_transient(0.09, 500.0, 1.0, 45.0), _transient(0.25, 120.0, 0.6, 30.0)]))
	_streams["step"] = _wav(_transient(0.09, 380.0, 0.8, 70.0))
	_streams["chair"] = _wav(_sweep(0.22, 260.0, 190.0, 0.25))
	_streams["beep"] = _wav(_tone(0.12, 1046.0, 0.35))
	_streams["blip"] = _wav(_tone(0.05, 1568.0, 0.25))
	_streams["button"] = _wav(_transient(0.012, 4000.0, 0.6, 400.0))
	_streams["thunk"] = _wav(_transient(0.18, 160.0, 1.0, 25.0))
	_streams["tape"] = _wav(_noise_loop(1.0, 0.12, 0.6), true)
	_streams["hum"] = _wav(_hum(1.0), true)
	_streams["static"] = _wav(_noise_loop(2.0, 0.5, 0.0), true)
	_streams["drone"] = _wav(_drone(4.0), true)
	_streams["motor"] = _wav(_motor(1.0), true)
	_streams["babble"] = _wav(_babble(3.0), true)
	_streams["drip"] = _wav(_drip(0.35))
	_streams["vent"] = _wav(_vent(3.0), true)
	_streams["torch"] = _wav(_noise_loop(1.0, 0.3, 0.55), true)   # a gas torch's roar
	_streams["eco"] = _wav(_eco(5.0))


func stream(name: String) -> AudioStream:
	var override := "res://assets/audio/sfx/%s.ogg" % name
	if ResourceLoader.exists(override):
		return load(override)
	return _streams.get(name)


func play_sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = bus
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func play_at(name: String, position: Vector3, parent: Node, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = "SFX"
	player.unit_size = 3.0
	parent.add_child(player)
	player.global_position = position
	player.play()
	player.finished.connect(player.queue_free)


## A looping 3D emitter attached to `parent` (generator hum, pump motor...).
func loop_3d(name: String, parent: Node3D, bus: String = "Ambience", volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(name)
	player.bus = bus
	player.volume_db = volume_db
	player.unit_size = 4.0
	player.autoplay = true
	parent.add_child(player)
	return player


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


## Mains hum: 50 Hz with harmonics; one second holds whole cycles, so it loops cleanly.
func _hum(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 50.0 * t) * 0.5 + sin(TAU * 100.0 * t) * 0.3 + sin(TAU * 150.0 * t) * 0.15
			+ sin(TAU * 250.0 * t) * 0.06 + randf_range(-0.03, 0.03)) * 0.5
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
