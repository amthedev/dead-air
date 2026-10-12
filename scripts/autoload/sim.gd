extends Node
## Owns the running Simulation (TECH_DESIGN §3). Ticks it while the tree is not paused and is the
## single entry point for intents from the station. Nodes read state through `sim`.

signal started(sim: Simulation)
signal line(key: String, heard: bool)
signal event_emitted(event_name: String)
signal ended(outcome: String)

## Real-time multiplier while the player holds "wait" at a console (on top of the clock scale).
const WAIT_SPEEDUP := 12.0
## Multiplier while skipping to the Eco after Mara is safe (nothing left to decide).
const SKIP_SPEEDUP := 45.0

var sim: Simulation
var fast_forward: bool = false
var skip_to_eco: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func new_game(mission_id: String = "m01") -> void:
	_attach(Simulation.create(mission_id))


func load_state(state: Dictionary) -> void:
	var s := Simulation.create(str(state["mission"]))
	s.from_dict(state)
	_attach(s)


func is_running() -> bool:
	return sim != null and not sim.ended


func intent(data: Dictionary) -> Dictionary:
	if sim == null:
		return {"ok": false, "reason": "no_simulation"}
	return sim.apply(data)


func _process(delta: float) -> void:
	if is_running():
		if skip_to_eco and sim.eco_active:
			skip_to_eco = false
		var speed := SKIP_SPEEDUP if skip_to_eco else (WAIT_SPEEDUP if fast_forward else 1.0)
		sim.step(delta * speed)


func _attach(s: Simulation) -> void:
	sim = s
	skip_to_eco = false
	fast_forward = false
	sim.line_requested.connect(func(key: String, heard: bool) -> void: line.emit(key, heard))
	sim.emitted.connect(func(event_name: String) -> void: event_emitted.emit(event_name))
	sim.mission_ended.connect(func(outcome: String) -> void: ended.emit(outcome))
	started.emit(sim)
