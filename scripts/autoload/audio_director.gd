extends Node
## Procedural sound (PROMPT_MESTRE §8): every effect and loop is synthesized at startup into
## AudioStreamWAV, so the game needs no sound files and no licences. The design is physically
## modelled — a relay is two metal impacts and a spring, a transformer hum is magnetostriction
## harmonics, a torch is coloured gas turbulence — to read as real analogue equipment (the
## Iron Lung / Alien: Isolation register), not as "game" beeps.
## Any entry can still be overridden by dropping res://assets/audio/sfx/<name>.ogg in place.

## Every one-shot that starts (dev/audio_sync logs them against what moved on screen).
signal played(name: String, at: Variant)

const RATE := 44100

## The same one-shot asked for twice in the SAME process frame at the same place — two code paths
## answering one event, both feet landing in one frame — plays once: a doubled sample phases and
## reads louder. Keyed to the frame counter, not wall-clock seconds, so a fast headless run or a
## hitch never swallows a legitimately repeated click (those always land on a later frame), and a
## pause never counts down. A deliberately repeated sound is always at least one frame apart.
## And no more than this many copies of one sound at once (a burst of clicks never piles up).
const MAX_VOICES := 6

var _streams: Dictionary = {}
var _loops: Dictionary = {}   # name -> AudioStreamPlayer
var _last_start: Dictionary = {}   # name -> [usec, position or null] of its last one-shot
var _voices: Dictionary = {}       # name -> how many of its one-shots are playing


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(0x1D4A17)   # deterministic synthesis: the sound bank is identical every run
	# --- short mechanical one-shots ----------------------------------------------------------
	_streams["click"] = _wav(_key_click())               # a panel key / switch bottoming out
	_streams["button"] = _wav(_button())                 # a small momentary push-button
	_streams["relay"] = _wav(_relay())                   # armature pull-in + spring release
	_streams["breaker"] = _wav(_breaker())               # a breaker handle slamming over
	_streams["thunk"] = _wav(_thunk())                   # a heavy object set down on metal
	_streams["step"] = _wav(_footstep())                 # a boot on gritty concrete
	_streams["chair"] = _wav(_chair_creak())             # a steel chair taking weight / a page
	_streams["drip"] = _wav(_drip())                     # a water drop into a puddle
	_streams["scrape"] = _wav(_scrape(1.2))              # a heavy steel lid dragged over concrete
	_streams["clank"] = _wav(_clank())                   # heavy metal giving way / a latch slamming
	_streams["creak"] = _wav(_creak())                   # a heavy hinge or door under slow strain
	_streams["rattle"] = _wav(_rattle(0.5))              # a loose steel part shaking / a shutter chattering
	_streams["slam"] = _wav(_slam())                     # a heavy blast door slamming shut: deep body + bolt clack
	_streams["cloth"] = _wav(_cloth())                   # a dust sheet slapped over a cabinet: a dull, low, airy flap, no metal
	_streams["cork"] = _wav(_cork())                     # bare cork board knocked on its battens: a short, soft, dry tap
	# --- console tones ------------------------------------------------------------------------
	_streams["beep"] = _wav(_beep(880.0, 0.12))          # a call / confirm beep
	_streams["blip"] = _wav(_beep(1480.0, 0.05))         # a short notification blip
	# --- loops --------------------------------------------------------------------------------
	_streams["hum"] = _wav(_hum(0.5), true)              # mains transformer hum (50 Hz + even harmonics)
	_streams["drone"] = _wav(_drone(6.0), true)          # the station's low room tone
	_streams["static"] = _wav(_radio_static(2.0), true)  # radio band hiss
	_streams["motor"] = _wav(_motor(0.5), true)          # a small electric motor / pump
	_streams["vent"] = _wav(_vent(4.0), true)            # ventilation: air rush + fan blade-pass
	_streams["torch"] = _wav(_torch(1.0), true)          # an oxy-cutting torch's roar
	_streams["tape"] = _wav(_tape(1.0), true)            # reel-to-reel transport hiss + flutter
	_streams["creak_loop"] = _wav(_creak_loop(3.6), true)  # a heavy steel hinge groaning while a leaf swings (drive volume/pitch by speed)
	_streams["airless"] = _wav(_airless(4.0), true)
	_streams["glug"] = _wav(_glug(3.2), true)          # diesel out of a can's spout into the day tank: the stream, the air glugging back in, the tank's hollow (loop)
	_streams["slosh"] = _wav(_slosh())                 # a full can's diesel shifting inside it as he walks      # foul air / no ventilation: a dull pressure in the head and a thin ringing in the ears (drive volume by the CO2 level)
	_streams["fire"] = _streams["torch"]                 # (until its own recording: assets/audio/sfx/fire.ogg)
	_streams["spray"] = _streams["vent"]                 # an extinguisher's discharge (sfx/spray.ogg)
	_streams["knock"] = _streams["thunk"]                # knuckles on a wall (sfx/knock.ogg)
	_streams["whisper"] = _streams["static"]             # something whispered at one ear (sfx/whisper.ogg)
	_streams["breath"] = _streams["vent"]                # his own laboured breathing (sfx/breath.ogg)
	_streams["heartbeat"] = _streams["thunk"]            # his heart pounding (sfx/heartbeat.ogg)
	_streams["babble"] = _wav(_babble(3.0), true)        # Hellem's radio voice (kept synthetic by design)
	# --- the Eco ------------------------------------------------------------------------------
	_streams["eco"] = _wav(_eco(5.0))


func stream(name: String) -> AudioStream:
	var override := "res://assets/audio/sfx/%s.ogg" % name
	if ResourceLoader.exists(override):
		return load(override)
	return _streams.get(name)


func play_sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0, bus: String = "SFX") -> void:
	if not _may_start(name, null):
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = bus
	add_child(player)
	player.play()
	_track(name, player)
	played.emit(name, null)


func play_at(name: String, position: Vector3, parent: Node, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _may_start(name, position):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(name)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = "SFX"
	player.unit_size = 3.0
	parent.add_child(player)
	player.global_position = position
	player.play()
	_track(name, player)
	played.emit(name, position)


## A one-shot may start unless the same sound just started at the same place (2D: anywhere), or
## too many copies of it are already playing. Looping streams are refused outright: as a one-shot
## a loop never finishes, so every call would leave one more playing for ever.
func _may_start(name: String, position: Variant) -> bool:
	var s := stream(name)
	if s == null or (s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED):
		push_warning("AudioDirector: '%s' is not a one-shot" % name)
		return false
	if int(_voices.get(name, 0)) >= MAX_VOICES:
		return false
	var now := Engine.get_process_frames()
	var last: Array = _last_start.get(name, [])
	if not last.is_empty() and now == int(last[0]):   # same frame only
		var same_place: bool = position == null or last[1] == null or (position as Vector3).distance_to(last[1]) < 0.5
		if same_place:
			return false
	_last_start[name] = [now, position]
	return true


func _track(name: String, player: Node) -> void:
	_voices[name] = int(_voices.get(name, 0)) + 1
	var state := {"open": true}
	var done := func() -> void:   # once: when it finishes, or is freed with its parent before that
		if state["open"]:
			state["open"] = false
			_voices[name] = maxi(0, int(_voices.get(name, 0)) - 1)
	player.finished.connect(done)
	player.tree_exiting.connect(done)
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


# ================================================================ synthesis (float arrays −1..1)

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


# ---------------------------------------------------------------- building blocks

func _buf(length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	return out


## One-pole low-pass coefficient for a cutoff in Hz.
func _lp_coef(hz: float) -> float:
	return clampf(hz / RATE * TAU, 0.0, 1.0)


## A struck metal body: a bank of inharmonic modes that ring and decay. This is what gives
## relays, breakers and thunks a real "tink/clack" instead of a filtered noise puff.
func _metal_hit(out: PackedFloat32Array, start: int, modes: Array, decay: float, amp: float) -> void:
	var phases := PackedFloat32Array()
	phases.resize(modes.size())
	for i in range(start, out.size()):
		var t := float(i - start) / RATE
		var env := exp(-t / decay)
		if env < 0.0008:
			break
		var s := 0.0
		for m in modes.size():
			var mode: Array = modes[m]            # [freq_hz, rel_amp, rel_decay]
			phases[m] += TAU * float(mode[0]) / RATE
			s += sin(phases[m]) * float(mode[1]) * exp(-t / (decay * float(mode[2])))
		out[i] += s * env * amp


## A noise click: a short filtered-noise transient (the contact/air part of an impact).
func _noise_click(out: PackedFloat32Array, start: int, length: float, bright_hz: float, amp: float) -> void:
	var a := _lp_coef(bright_hz)
	var lp := 0.0
	var n := int(length * RATE)
	for k in n:
		var i := start + k
		if i >= out.size():
			break
		var t := float(k) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * a
		out[i] += lp * exp(-t / (length * 0.3)) * amp


func _tone(length: float, hz: float, amp: float) -> PackedFloat32Array:
	var out := _buf(length)
	var n := out.size()
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t * 200.0) * minf(1.0, (length - t) * 60.0)
		out[i] = (sin(TAU * hz * t) * 0.8 + sin(TAU * hz * 2.0 * t) * 0.15) * env * amp
	return out


## Make a loop seamless. The buffer passed in is `fade` samples LONGER than the final loop:
## we fold that extra tail back over the head with an equal-power crossfade and return only the
## first `len - fade` samples, so the loop's last sample meets its first with no step and no
## clicks from a discontinuity. Callers that build `L` seconds of a loop pass a buffer of
## `L + fade_s` seconds (use `_loop_buf`).
func _seamless(out: PackedFloat32Array, fade_s: float) -> PackedFloat32Array:
	var full := out.size()
	var fade := mini(int(fade_s * RATE), full / 3)
	var n := full - fade                       # the looped length
	for i in fade:
		var w := float(i) / fade                # 0..1 across the fade
		# equal-power crossfade keeps the level steady through the join
		var a := cos(w * PI * 0.5)              # weight of the folded tail
		var b := sin(w * PI * 0.5)              # weight of the head
		out[i] = out[n + i] * a + out[i] * b
	out.resize(n)
	return out


## A loop buffer of `length` seconds plus `fade_s` extra for the seamless fold.
func _loop_buf(length: float, fade_s: float) -> PackedFloat32Array:
	return _buf(length + fade_s)


# ---------------------------------------------------------------- mechanical one-shots

## A panel key / rocker switch bottoming out: a tiny noise tick over a short plastic knock.
func _key_click() -> PackedFloat32Array:
	var out := _buf(0.045)
	_noise_click(out, 0, 0.006, 5500.0, 0.7)
	_metal_hit(out, 0, [[220.0, 1.0, 1.0], [540.0, 0.5, 0.7], [1300.0, 0.25, 0.4]], 0.012, 0.6)
	return out


## A small momentary push-button: brighter, even shorter, a crisp "tk".
func _button() -> PackedFloat32Array:
	var out := _buf(0.03)
	_noise_click(out, 0, 0.004, 7000.0, 0.6)
	_metal_hit(out, 0, [[900.0, 1.0, 1.0], [1700.0, 0.4, 0.6]], 0.006, 0.45)
	return out


## An electromechanical relay: the armature snaps in (a bright metallic click with a short body
## ring), then a few ms later the contacts and spring release with a softer, lower tick. Two
## distinct events a few tens of ms apart is exactly what reads as "relay".
func _relay() -> PackedFloat32Array:
	var out := _buf(0.12)
	# pull-in: coil energises, armature slams the core
	_noise_click(out, 0, 0.004, 6000.0, 0.8)
	_metal_hit(out, 0, [[1850.0, 1.0, 1.0], [3100.0, 0.5, 0.6], [820.0, 0.6, 1.2]], 0.018, 0.75)
	# contact bounce: a faint second tick ~7 ms later
	_noise_click(out, int(0.007 * RATE), 0.003, 4500.0, 0.3)
	# release: spring returns the armature, lower and softer, ~55 ms later
	var rel := int(0.055 * RATE)
	_noise_click(out, rel, 0.004, 3500.0, 0.45)
	_metal_hit(out, rel, [[640.0, 1.0, 1.0], [1150.0, 0.4, 0.7]], 0.02, 0.5)
	return out


## A moulded-case breaker thrown over: a heavy mechanical clack (handle + toggle mechanism)
## with a spring snap and a low cabinet thud that the enclosure resonates.
func _breaker() -> PackedFloat32Array:
	var out := _buf(0.3)
	# the handle's first hard knock
	_noise_click(out, 0, 0.008, 4000.0, 0.9)
	_metal_hit(out, 0, [[320.0, 1.0, 1.2], [760.0, 0.6, 0.7], [1500.0, 0.3, 0.4]], 0.03, 0.95)
	# the over-centre spring snaps ~12 ms in
	var snap := int(0.012 * RATE)
	_noise_click(out, snap, 0.004, 6000.0, 0.5)
	_metal_hit(out, snap, [[1100.0, 1.0, 0.8]], 0.012, 0.5)
	# the enclosure thuds: a low decaying body under it all
	var thud := _buf(0.3)
	for i in thud.size():
		var t := float(i) / RATE
		thud[i] = sin(TAU * 70.0 * t) * exp(-t / 0.05) * 0.55 + sin(TAU * 110.0 * t) * exp(-t / 0.035) * 0.3
	for i in out.size():
		out[i] += thud[i]
	return out


## A heavy object set down on a metal surface: a blunt low thud with a short metallic ring.
func _thunk() -> PackedFloat32Array:
	var out := _buf(0.2)
	_noise_click(out, 0, 0.01, 2500.0, 0.5)
	_metal_hit(out, 0, [[95.0, 1.0, 1.3], [160.0, 0.7, 1.0], [410.0, 0.3, 0.5], [900.0, 0.15, 0.3]], 0.06, 0.95)
	return out


## A boot on gritty concrete: a low heel knock with a scatter of grit noise over it.
func _footstep() -> PackedFloat32Array:
	var out := _buf(0.14)
	# heel body
	_metal_hit(out, 0, [[90.0, 1.0, 1.0], [150.0, 0.5, 0.7]], 0.03, 0.7)
	# grit: a brief burst of band-limited noise with a fast decay
	var lp := 0.0
	var hp := 0.0
	var a := _lp_coef(3500.0)
	for i in out.size():
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * a
		var hpf := lp - hp
		hp += lp * _lp_coef(600.0)
		out[i] += hpf * exp(-t / 0.02) * 0.45
	return out


## A steel-framed chair taking weight (also used, high-pitched, as a page turn): a creak that
## is a resonant mode whose pitch drifts, plus a little rubbing noise.
func _chair_creak() -> PackedFloat32Array:
	var out := _buf(0.26)
	var f := _Resonator.new(300.0, 0.985)
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var env := sin(PI * clampf(t / 0.26, 0.0, 1.0))
		# a slow pitch drift makes it read as timber/steel under strain, not a tone
		f.set_freq(260.0 + 90.0 * sin(TAU * 3.5 * t) + 40.0 * t)
		lp += (randf_range(-1.0, 1.0) - lp) * 0.5
		out[i] = f.process(lp * 0.6) * env * 0.9
	return out


## A dust sheet slapped down over a cabinet: a soft airy "whump" with no ring at all — a puff of
## low filtered noise with a short cloth flap over it, and a dull body thud under it.
func _cloth() -> PackedFloat32Array:
	var out := _buf(0.3)
	var lp := 0.0
	var body := _Resonator.new(70.0, 0.9)    # a low, soft body that gives the slap its weight, damped so it does not ring
	for i in out.size():
		var t := float(i) / RATE
		# the air pushed out from under the sheet: a burst of low noise that fades fast
		var air := exp(-t / 0.06)
		lp += (randf_range(-1.0, 1.0) - lp) * 0.05   # heavily low-passed: no hiss, just a woof
		var flap := randf_range(-1.0, 1.0) * exp(-t / 0.012) * 0.07   # the cloth edge snapping down
		out[i] = (body.process(lp * 0.35) + flap) * air
	return out


## Bare cork board knocked on its wooden battens: a short, dry, soft tap — a brief mid-low body
## with a touch of woody click, damped almost at once (cork does not ring).
func _cork() -> PackedFloat32Array:
	var out := _buf(0.14)
	var body := _Resonator.new(220.0, 0.9)    # dry, quick to die
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var env := exp(-t / 0.035)
		lp += (randf_range(-1.0, 1.0) - lp) * 0.3
		var tap := lp * exp(-t / 0.004) * 0.25   # the soft woody contact
		out[i] = (body.process(lp * 0.5) * 0.7 + tap) * env
	return out


## A water drop into a puddle: a falling-pitch "plink" (the cavity resonance rising as the
## bubble collapses) with a soft splash of noise at the front.
func _drip() -> PackedFloat32Array:
	var out := _buf(0.3)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		# the classic water-drop chirp: pitch rises then the resonance decays
		var f := lerpf(850.0, 1700.0, minf(t / 0.03, 1.0))
		phase += TAU * f / RATE
		out[i] = sin(phase) * exp(-t / 0.05) * 0.6
		out[i] += randf_range(-1.0, 1.0) * exp(-t / 0.006) * 0.12   # splash
	return out


## A heavy steel lid (the service hatch's cover) dragged over gritty concrete: a rough low
## grinding that judders as the edge catches and lets go, shaped to start and stop with the slide.
func _scrape(length: float) -> PackedFloat32Array:
	var out := _buf(length)
	var body := _Resonator.new(180.0, 0.992)
	var grit := 0.0
	var catch_t := 0.0
	var catch_amp := 1.0
	for i in out.size():
		var t := float(i) / RATE
		catch_t -= 1.0 / RATE
		if catch_t <= 0.0:   # stick-slip: the edge grabs, then breaks free
			catch_t = randf_range(0.018, 0.05)
			catch_amp = randf_range(0.55, 1.0)
		grit += (randf_range(-1.0, 1.0) - grit) * _lp_coef(2400.0)
		var env := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(length - 0.25, length, t))
		body.set_freq(160.0 + 40.0 * sin(TAU * 1.3 * t))
		out[i] = (body.process(grit * 3.0) * 0.8 + grit * 0.35) * catch_amp * env
	return out


## Heavy metal giving way, or a latch slamming home: a hard noise strike over a dense cluster of
## low inharmonic modes that ring a touch longer and rougher than a thunk — the clank when a
## seized valve breaks free or the VS-N1 cover's latches drop.
func _clank() -> PackedFloat32Array:
	var out := _buf(0.3)
	_noise_click(out, 0, 0.012, 3200.0, 0.85)
	_metal_hit(out, 0, [[130.0, 1.0, 1.1], [205.0, 0.8, 0.9], [340.0, 0.6, 0.6], [720.0, 0.35, 0.4], [1320.0, 0.2, 0.25]], 0.05, 0.95)
	# a short rattle of the part settling after the hit
	var g := 0.0
	for i in out.size():
		var t := float(i) / RATE
		if t < 0.03:
			continue
		g += (randf_range(-1.0, 1.0) - g) * _lp_coef(1800.0)
		out[i] += g * 0.18 * exp(-(t - 0.03) / 0.04) * (0.5 + 0.5 * sin(TAU * 90.0 * t))
	return out


## A heavy blast door slamming shut: a deep, surging body thud (the ~400 kg leaf meeting its frame,
## felt more than heard) with a bright bolt clack a few ms in and a short decaying ring of the steel
## shell. More low end than a thunk, and one event, not the two-thunks-plus-clank it replaces.
func _slam() -> PackedFloat32Array:
	var out := _buf(0.6)
	# deep body: a sub that drops in pitch as the mass settles, plus the plate's own low modes
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(85.0, 42.0, minf(t / 0.08, 1.0)) / RATE
		var body := sin(phase) * exp(-t / 0.12) * 0.95
		body += sin(TAU * 70.0 * t) * exp(-t / 0.08) * 0.4
		out[i] = body
	# the contact noise at the very front (air and dust punched out)
	_noise_click(out, 0, 0.02, 1800.0, 0.5)
	# the bolt / latch clack ~10 ms in: a bright metal strike
	var bolt := int(0.01 * RATE)
	_noise_click(out, bolt, 0.004, 5000.0, 0.45)
	_metal_hit(out, bolt, [[520.0, 1.0, 0.8], [1250.0, 0.5, 0.5]], 0.02, 0.5)
	# the steel shell's low ring decaying under it all
	_metal_hit(out, 0, [[110.0, 1.0, 1.4], [175.0, 0.6, 1.0], [300.0, 0.3, 0.6]], 0.09, 0.55)
	# keep it from clipping: the body and the modes overlap
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	if peak > 0.97:
		var g := 0.97 / peak
		for i in out.size():
			out[i] *= g
	return out


## A heavy hinge or door under slow strain: a low resonant mode whose pitch rises and falls as
## the metal flexes, with a dry rubbing noise riding it — longer and darker than the chair creak.
func _creak() -> PackedFloat32Array:
	var out := _buf(0.6)
	var f := _Resonator.new(140.0, 0.992)
	var lp := 0.0
	var slip := 0.0
	var slip_t := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.45, 0.6, t))
		# stick-slip of the hinge: the pitch jumps a little each time it catches
		slip_t -= 1.0 / RATE
		if slip_t <= 0.0:
			slip_t = randf_range(0.04, 0.11)
			slip = randf_range(-20.0, 30.0)
		f.set_freq(120.0 + slip + 25.0 * sin(TAU * 2.2 * t))
		lp += (randf_range(-1.0, 1.0) - lp) * _lp_coef(2000.0)
		out[i] = f.process(lp * 0.7) * env * 0.85
	return out


## A loose steel part shaking, or a shutter chattering against its rails: a burst of small
## irregular ticks, dense at first and thinning out.
func _rattle(length: float) -> PackedFloat32Array:
	var out := _buf(length)
	var next_tick := 0.0
	var i := 0
	var n := out.size()
	while i < n:
		var t := float(i) / RATE
		if t >= next_tick:
			# density thins toward the end; each tick a tiny metal tap
			next_tick = t + randf_range(0.012, 0.05) * (1.0 + 2.0 * t / length)
			_metal_hit(out, i, [[randf_range(700.0, 1400.0), 1.0, 1.0], [randf_range(1800.0, 2800.0), 0.4, 0.6]], 0.006, randf_range(0.3, 0.7) * (1.0 - t / length))
		i += 1
	return out


# ---------------------------------------------------------------- console tones

## A console beep/blip: a soft-edged sine with a touch of second harmonic (a VU/call tone),
## not a square buzzer.
func _beep(hz: float, length: float) -> PackedFloat32Array:
	var out := _buf(length)
	var n := out.size()
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.004) * minf(1.0, (length - t) / 0.01)
		out[i] = (sin(TAU * hz * t) * 0.8 + sin(TAU * hz * 2.0 * t) * 0.12) * env * 0.35
	return out


# ---------------------------------------------------------------- loops

## Mains transformer hum: a 50 Hz fundamental with strong even harmonics (magnetostriction
## buzzes at twice the line frequency), a faint high "sizzle" of the laminations, and almost no
## broadband noise. One tenth of a second holds whole cycles of every harmonic, so it loops.
func _hum(length: float) -> PackedFloat32Array:
	var out := _buf(length)
	for i in out.size():
		var t := float(i) / RATE
		var s := sin(TAU * 50.0 * t) * 0.35
		s += sin(TAU * 100.0 * t) * 0.5          # 2× line: the loudest, the real "transformer buzz"
		s += sin(TAU * 200.0 * t) * 0.22
		s += sin(TAU * 300.0 * t) * 0.12
		s += sin(TAU * 400.0 * t) * 0.06
		# a faint lamination sizzle keyed to the 100 Hz cycle
		s += sin(TAU * 1500.0 * t) * 0.02 * (0.5 + 0.5 * sin(TAU * 100.0 * t))
		out[i] = s * 0.5
	return out


## The station's low room tone: brown noise shaped dark, a slow 40 Hz swell and a breath of
## air. This is the bed the whole station sits on; it must be seamless and featureless.
func _drone(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.3)
	var brown := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		brown = clampf(brown + randf_range(-0.015, 0.015), -1.0, 1.0)
		lp += (brown - lp) * 0.02          # keep it dark
		var swell := 0.7 + 0.3 * sin(TAU * 0.13 * t)
		out[i] = lp * 0.55 * swell + sin(TAU * 40.0 * t) * 0.1 * swell
	return _seamless(out, 0.3)


## Radio band hiss: shaped noise with a gentle band emphasis and a slow level wander, so it
## sounds like an open channel rather than white noise. The Radio bus adds the band-pass/drive.
func _radio_static(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.1)
	var lp := 0.0
	var lp2 := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := randf_range(-1.0, 1.0)
		lp += (w - lp) * _lp_coef(5500.0)      # roll off the top so there is no near-Nyquist fizz
		lp2 += (lp - lp2) * _lp_coef(8000.0)
		var hp := lp - lp2 * 0.6               # thin out the lows: an open channel, not a rumble
		var wander := 0.8 + 0.2 * sin(TAU * 0.7 * t + sin(TAU * 0.11 * t) * 3.0)
		out[i] = hp * 0.6 * wander
	return _seamless(out, 0.1)


## A small electric motor / pump: a fundamental rotation with its harmonics (the commutation
## buzz) plus a little bearing rumble. 30 Hz = whole cycles in a 0.5 s loop.
func _motor(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.03)
	var rumble := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var s := sin(TAU * 30.0 * t) * 0.3
		s += sin(TAU * 60.0 * t) * 0.22
		s += sin(TAU * 120.0 * t) * 0.14
		# commutation buzz: a bright tone amplitude-gated by the rotation
		s += sin(TAU * 480.0 * t) * 0.06 * (0.5 + 0.5 * sin(TAU * 30.0 * t))
		rumble = clampf(rumble + randf_range(-0.03, 0.03), -1.0, 1.0)
		s += rumble * 0.08
		out[i] = s * 0.6
	return _seamless(out, 0.03)


## Ventilation: a steady rush of air (low-passed noise) with a fan blade-pass beat on top and
## a faint motor tone. Loops seamlessly.
func _vent(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.3)
	var lp := 0.0
	var lp2 := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.06
		lp2 += (lp - lp2) * 0.08           # a soft air rush
		# blade-pass: 6 blades × ~8 rev/s = 48 Hz, modulating the rush
		var blade := 0.85 + 0.15 * sin(TAU * 48.0 * t)
		out[i] = lp2 * 1.7 * blade + sin(TAU * 48.0 * t) * 0.03 + sin(TAU * 96.0 * t) * 0.02
	return _seamless(out, 0.3)


## An oxy-cutting torch: a loud low roar of turbulent combustion (brown-ish noise pushed hard)
## with a high gas sibilance and an unsteady flutter, so it breathes like a real flame.
func _torch(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.08)
	var brown := 0.0
	var hiss := 0.0
	for i in out.size():
		var t := float(i) / RATE
		brown = clampf(brown * 0.96 + randf_range(-0.08, 0.08), -1.0, 1.0)
		hiss += (randf_range(-1.0, 1.0) - hiss) * _lp_coef(7000.0)
		var flutter := 0.75 + 0.25 * sin(TAU * 17.0 * t + sin(TAU * 5.0 * t) * 2.0)
		out[i] = (brown * 0.8 + hiss * 0.35) * flutter
	return _seamless(out, 0.08)


## Reel-to-reel transport: a low tape hiss with a slow wow/flutter wander and a faint capstan
## tick, quiet enough to sit under dialogue.
func _tape(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.05)
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * _lp_coef(4000.0)
		var wow := 0.85 + 0.15 * sin(TAU * 3.3 * t)
		out[i] = lp * 0.13 * wow + sin(TAU * 60.0 * t) * 0.01
	return _seamless(out, 0.05)


## A heavy steel hinge groaning while a ~400 kg leaf swings — a continuous loop meant to be driven
## by the leaf's angular speed (the caller sets volume_db and pitch_scale 0.8–1.2). The groan is
## friction noise forced through two hinge resonances whose pitch jumps on stick-slip (the edge
## catches and lets go) rather than on any fixed LFO, so there is no obvious periodic pattern and
## no two seconds sound the same. Seamless via the fold-and-trim crossfade. No decay: it is a bed,
## not an event; the thud at the stop stays the clank/thunk the caller fires separately.
func _creak_loop(length: float) -> PackedFloat32Array:
	var out := _loop_buf(length, 0.25)
	var h1 := _Resonator.new(150.0, 0.991)   # the hinge's main groan (high enough to survive pitch 0.8)
	var h2 := _Resonator.new(320.0, 0.990)   # a second metal mode
	var drive := 0.0        # a slow random walk: how hard the hinge is grinding right now
	var catch_t := 0.0
	var f_jitter := 0.0      # the stick-slip pitch offset, held between catches
	var rough := 0.0
	var low := 0.0           # the excitation's low end, removed so it doesn't boom under the groan
	for i in out.size():
		# friction excitation: band-limited noise whose level wanders (never silent, never steady),
		# high-passed so the groan sits at the hinge resonances, not in a sub-100 Hz boom
		rough += (randf_range(-1.0, 1.0) - rough) * _lp_coef(3000.0)
		low += (rough - low) * _lp_coef(110.0)
		var exc_noise := rough - low        # high-pass ~110 Hz
		drive = clampf(drive + randf_range(-0.012, 0.012), 0.35, 1.0)
		catch_t -= 1.0 / RATE
		if catch_t <= 0.0:   # the edge grabs, then breaks free — an irregular grain of the groan
			catch_t = randf_range(0.03, 0.13)
			f_jitter = randf_range(-14.0, 22.0)
		h1.set_freq(145.0 + f_jitter)
		h2.set_freq(312.0 + f_jitter * 1.8)
		var exc := exc_noise * drive
		out[i] = (h1.process(exc) * 1.0 + h2.process(exc) * 0.55 + exc_noise * 0.1) * 0.85
	return _seamless(out, 0.25)


## Hellem's "radio voice" (Allan chose subtitles + processed radio, Portão A): noise shaped by
## two moving formants and a syllable envelope. It reads as speech buried in static, no words.
func _babble(length: float) -> PackedFloat32Array:
	var out := _buf(length)
	var n := out.size()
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


## Diesel poured from a can into a tank: a steady stream hissing out of the spout, the air pushing
## back into the can in uneven glugs (each a short low bubble that rises in pitch as it frees itself),
## and the tank's hollow ring under it. A seamless loop; the station drives its level by how much is left.
func _glug(length: float) -> PackedFloat32Array:
	var out := _buf(length + 0.3)
	var hiss := 0.0
	var tank := _Resonator.new(140.0, 0.996)
	var next := 0.05
	var bub_t := -1.0
	var bub_f := 220.0
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		hiss += (randf_range(-1.0, 1.0) - hiss) * _lp_coef(2600.0)
		if t >= next:   # the next glug: air back into the can, unevenly
			bub_t = 0.0
			bub_f = randf_range(170.0, 300.0)
			next = t + randf_range(0.18, 0.42)
		var bub := 0.0
		if bub_t >= 0.0:
			bub_t += 1.0 / RATE
			phase += TAU * bub_f * (1.0 + 2.2 * bub_t / 0.07) / RATE   # (it rises as it breaks free)
			bub = sin(phase) * exp(-bub_t / 0.035) * smoothstep(0.0, 0.004, bub_t)
			if bub_t > 0.25:
				bub_t = -1.0
		var stream := hiss * (0.55 + 0.15 * sin(TAU * 3.1 * t))
		out[i] = stream * 0.3 + bub * 0.55 + tank.process(stream * 0.4 + bub * 0.3) * 0.25
	return _seamless(out, 0.3)


## A full can's diesel shifting as he walks: a low liquid lurch inside thin steel, and its slap back.
func _slosh() -> PackedFloat32Array:
	var out := _buf(0.45)
	var wash := 0.0
	var can := _Resonator.new(420.0, 0.985)
	for i in out.size():
		var t := float(i) / RATE
		wash += (randf_range(-1.0, 1.0) - wash) * _lp_coef(900.0)
		var env := smoothstep(0.0, 0.05, t) * exp(-t / 0.12) + 0.6 * exp(-absf(t - 0.2) / 0.03) * float(t > 0.17)
		out[i] = (wash * 1.4 + can.process(wash) * 0.35) * env * 0.8
	return out


## Foul air, no ventilation: not a thing in the room but a feeling in the head — a dull low pressure
## that swells slowly as if the ears were blocked, with a thin high ring (tinnitus) drifting over it
## that fades in and out. A seamless loop; the station drives its volume by how bad the air is.
func _airless(length: float) -> PackedFloat32Array:
	var out := _buf(length + 0.3)
	# two close sub tones beat slowly against each other: a pressure that comes and goes
	var ring := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var pressure := sin(TAU * 41.0 * t) * 0.6 + sin(TAU * 43.5 * t) * 0.6   # ~2.5 Hz beat
		pressure *= 0.5 + 0.5 * sin(TAU * 0.13 * t)                              # a slower swell on top
		# the ear-ring: a thin tone wandering around 3.1 kHz, breathing in and out
		var ring_hz := 3100.0 + 120.0 * sin(TAU * 0.07 * t)
		ring += (sin(TAU * ring_hz * t) - ring) * 0.4
		var ring_env := 0.03 * (0.4 + 0.6 * maxf(0.0, sin(TAU * 0.11 * t)))
		out[i] = pressure * 0.4 + ring * ring_env
	return _seamless(out, 0.3)


## The Eco: a downward sub sweep under a swelling wall of static that cuts to nothing.
func _eco(length: float) -> PackedFloat32Array:
	var out := _buf(length)
	var n := out.size()
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(90.0, 28.0, t) / RATE
		var swell := smoothstep(0.0, 0.7, t) * (1.0 - smoothstep(0.82, 0.86, t))
		out[i] = (sin(phase) * 0.7 + randf_range(-1.0, 1.0) * 0.45 * swell) * swell
	return out


func _silence(length: float) -> PackedFloat32Array:
	return _buf(length)


func _concat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out.append_array(p)
	return out
