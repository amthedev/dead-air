class_name StationMotion
extends RefCounted
## What the station's own fabric does when something happens to it (docs/ACABAMENTO.md): the
## pendant lamps swing on their chains after a jolt, each from where the jolt came and as far from
## it as it hangs, and settle and sleep; the generator's rotor runs up through its mounts' resonance
## and runs down slowly, shuddering through it again. Motion does the physics.

## A pendant's damping: it swings for some seconds, not for ever (Q of the chain and its joints).
const PENDANT_Q := 12.0
## The weight's speed (m/s) a full jolt (1.0) gives a lamp right beside it; a jolt from nowhere in
## particular (the Eco, the station shaking) is that from one side.
const JOLT_SPEED := 0.2
const JOLT_FALLOFF := 6.0     # metres: at this distance the push is half
const CALM := 0.3             # "reduce effects": the swing this much

var _pendants: Array[Dictionary] = []   # {pivot, rest: Basis, pend: Motion.Pendulum}


## A lamp hanging from `pivot` (its holder below it at the chain's length).
func add_pendant(pivot: Node3D) -> void:
	var length := 0.6
	for c in pivot.get_children():
		if c is Node3D:
			length = maxf(absf((c as Node3D).position.y), 0.15)
			break
	_pendants.append({"pivot": pivot, "rest": pivot.transform.basis, "pend": Motion.Pendulum.new(length, PENDANT_Q, 0.5)})


## A jolt of `strength` (0..1) from `from` (world space; INF: through the whole station, from one side).
func jolt(strength: float, from: Vector3 = Vector3.INF, calm: bool = false) -> void:
	for p in _pendants:
		var pivot := p["pivot"] as Node3D
		if not is_instance_valid(pivot):
			continue
		var at := pivot.global_position
		var dir := Vector3(1.0, 0.0, 0.35)
		var fall := 1.0
		if from != Vector3.INF:
			var d := at - from
			d.y = 0.0
			dir = d if d.length() > 0.05 else dir
			fall = 1.0 / (1.0 + d.length() / JOLT_FALLOFF)
		# (into the pivot's own space: the pendulum swings in the parent's axes)
		var local := pivot.get_parent_node_3d().global_transform.basis.inverse() * dir if pivot.get_parent_node_3d() else dir
		(p["pend"] as Motion.Pendulum).push(local, JOLT_SPEED * strength * fall * (CALM if calm else 1.0))


## Swings each lamp on; asleep, it is left alone (its light and shadows stand still).
func step_pendants(delta: float) -> void:
	for p in _pendants:
		var pend := p["pend"] as Motion.Pendulum
		if pend.asleep():
			continue
		pend.step(delta)
		var pivot := p["pivot"] as Node3D
		if is_instance_valid(pivot):
			pivot.transform.basis = pend.basis() * (p["rest"] as Basis)


func swinging() -> bool:
	for p in _pendants:
		if not (p["pend"] as Motion.Pendulum).asleep():
			return true
	return false


## The generator's rotor, 0 stopped .. 1 at speed: started, it runs up in about 4–5 s; stopped, it
## coasts down in about 7–8 s. The hum's pitch is this speed.
const RUN_UP := [0.3, 0.2]      # vmax (/s), amax (/s²)
const RUN_DOWN := [0.17, 0.1]
## Its mounts' resonance: passing through this share of its speed it shakes hardest.
const RESONANCE := 0.35
const RESONANCE_W := 0.08
const RESONANCE_GAIN := 3.5

var rotor := Motion.Drive.new(RUN_UP[0], RUN_UP[1], RUN_UP[1], 0.0, 1.0)
var _phase := Vector3.ZERO


func set_rotor(spin: float) -> void:
	rotor.x = clampf(spin, 0.0, 1.0)
	rotor.v = 0.0
	rotor.target = rotor.x


## Runs the rotor towards on/off; the generator's shake (its offset on its mounts, metres) at `load`.
func step_generator(running: bool, load: float, delta: float) -> Vector3:
	var goal := 1.0 if running else 0.0
	if goal != rotor.target:
		var prof: Array = RUN_UP if running else RUN_DOWN
		rotor.vmax = prof[0]
		rotor.amax = prof[1]
		rotor.brake = prof[1]
		rotor.set_target(goal)
	var s := rotor.step(delta)
	# It shakes at its own speed (the phase runs with the rotor, not with the clock), harder under
	# load, and hardest as it passes through its mounts' resonance, up or down.
	_phase += Vector3(61.0, 47.0, 53.0) * s * delta
	var near := (s - RESONANCE) / RESONANCE_W
	var amp := (0.0012 + 0.0016 * load) * s * (1.0 + RESONANCE_GAIN * exp(-near * near) * float(s < 0.98))
	return Vector3(sin(_phase.x) * amp, sin(_phase.y) * amp * 0.6, sin(_phase.z) * amp * 0.7)
