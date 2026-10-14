class_name GeneratorSound
extends Node3D
## The diesel generator's sound, as a real 60 Hz set behaves (docs/PONTOS_CEGOS.md §2.8): the
## governor holds the engine near 1800 rpm whatever the load, so the load is heard in the engine's
## labour (a light and a loaded take, crossfaded) and in a small droop, not in a rising whine.
## Switching a big load on makes it bog (the pitch dips, then the governor pulls it back in under a
## second); shedding load makes it flare. Switched off, it runs down; switched on, it spins up.

const DROOP := 0.03          # pitch lost at full load (a mechanical governor's speed droop)
const BOG := 0.08            # the dip per whole-capacity step of load, before the governor reacts
const RECOVER := 1.4         # 1/s: how fast the governor pulls the speed back
const RUN_DOWN := 0.35       # 1/s: off, the engine winds down (and spins up as fast when started)

var light: AudioStreamPlayer3D
var loaded: AudioStreamPlayer3D
var speed: float = 1.0       # the engine's speed as a pitch (1 = 1800 rpm, no load)
var spin: float = 1.0        # 0 stopped .. 1 running
var _load: float = -1.0


func _ready() -> void:
	light = AudioDirector.loop_3d("hum", self, "Ambience", -80.0)
	loaded = AudioDirector.loop_3d("hum_load", self, "Ambience", -80.0)


## `load` 0..1 of the generator's capacity (0 with the breaker open), `running` its switch.
func update(load: float, running: bool, delta: float) -> void:
	step(load, running, delta)
	var level := -8.0 + 6.0 * clampf(load, 0.0, 1.0) + linear_to_db(maxf(spin, 0.001))
	var mix := clampf(load, 0.0, 1.0) * PI * 0.5
	light.volume_db = maxf(-80.0, level + linear_to_db(maxf(cos(mix), 0.001)))
	loaded.volume_db = maxf(-80.0, level + linear_to_db(maxf(sin(mix), 0.001)))
	var pitch := maxf(0.05, speed * lerpf(0.3, 1.0, spin))
	light.pitch_scale = pitch
	loaded.pitch_scale = pitch


## The engine model alone (testable without sound).
func step(load: float, running: bool, delta: float) -> void:
	load = clampf(load, 0.0, 1.0)
	if _load < 0.0:
		_load = load
		speed = 1.0 - DROOP * load
	speed -= (load - _load) * BOG          # a step of load bogs it; shedding load flares it
	_load = load
	speed = lerpf(speed, 1.0 - DROOP * load, 1.0 - exp(-RECOVER * delta))
	spin = move_toward(spin, 1.0 if running else 0.0, RUN_DOWN * delta)
