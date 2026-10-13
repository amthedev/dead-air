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
## Multiplier while Mara walks a stretch (playtest 1: minutes of dead waiting otherwise).
const TRAVEL_SPEEDUP := 4.0

var sim: Simulation
var fast_forward: bool = false
var skip_to_eco: bool = false
## The player asked to wait for the Eco (the night is settled): the clock hurries until it begins.
var wait_for_eco: bool = false
var _settled_told: bool = false
var _since_arrival: float = 0.0
var traveling: bool = false
var _log: PlaytestLog


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_log = PlaytestLog.new()   # what testers did each night, for whoever reads their files
	add_child(_log)


func new_game(mission_id: String = "m01") -> void:
	_attach(fresh(mission_id))


## A night at its start, with what the nights before it carried (the campaign's results).
func fresh(mission_id: String) -> Simulation:
	var s := Simulation.create(mission_id)
	s.apply_carry(SaveSystem.campaign_results(s.mission_data().get("carry_from", "")))
	if s.mission_data().has("carry_all"):   # the last chapter weighs every earlier one
		var all := {}
		for id in s.mission_data()["carry_all"]:
			all[id] = SaveSystem.campaign_results(str(id))
		s.apply_carry_all(all)
	return s


## A save written by another version of the game is played again from the start of its night:
## every intent at the moment it was given, then the clock on to where the save stood. Intents are
## the Simulation's only input and it has no randomness, so this is the same night under the rules
## of this version (an intent the new rules refuse is simply refused). false when it cannot be done.
func replay_state(state: Dictionary) -> bool:
	if not state.has("mission") or not (state.get("intent_log") is Array):
		return false
	var s := fresh(str(state["mission"]))
	for entry in state["intent_log"]:
		if not (entry is Dictionary and (entry as Dictionary).has("t") and entry.get("intent") is Dictionary):
			continue
		s.advance(maxf(0.0, float(entry["t"]) - s.clock.time_s))
		if s.ended:
			break
		s.apply(entry["intent"])
	var stood := float((state.get("clock", {}) as Dictionary).get("time_s", s.clock.time_s))
	s.advance(maxf(0.0, stood - s.clock.time_s))
	_attach(s)
	return true


func load_state(state: Dictionary) -> void:
	var s := Simulation.create(str(state["mission"]))
	s.from_dict(state)
	_attach(s)


func is_running() -> bool:
	return sim != null and not sim.ended


func intent(data: Dictionary) -> Dictionary:
	if sim == null:
		return {"ok": false, "reason": "no_simulation"}
	var result := sim.apply(data)
	_log.intent(data, result)
	return result


func _process(delta: float) -> void:
	if is_running():
		_update_skip(delta)
		var walking := sim.mara.state == MaraAgent.EN_ROUTE and not sim.mara.is_waiting() and not sim.eco_active
		var group_walking := sim.group.state == MaraAgent.EN_ROUTE and not sim.group.is_waiting() and not sim.eco_active
		if (walking or group_walking) and not traveling:
			event_emitted.emit("group_travel_started" if group_walking and not walking else "travel_started")
		walking = walking or group_walking
		traveling = walking
		var speed := 1.0
		if skip_to_eco:
			speed = SKIP_SPEEDUP
		else:
			if traveling:
				speed = TRAVEL_SPEEDUP
			if fast_forward:
				speed = maxf(speed, WAIT_SPEEDUP)
		sim.step(delta * speed)


## Once Mara is safe there is nothing left to decide: after her line lands (10 s), hurry the
## clock to the Eco. Derived from the Simulation, so it also works after loading a save. Only on a
## night where she walks to the station (chapter 1): from chapter 2 on she starts there "arrived",
## and a Hellem who left (chapter 4's walk-out, or gone before chapter 5) is not a safe arrival.
func _update_skip(delta: float) -> void:
	if wait_for_eco:   # asked for on the radio once the night was settled: until the Eco begins
		skip_to_eco = not sim.eco_active and not sim.ended
		wait_for_eco = skip_to_eco
		return
	if sim.night_settled() and not _settled_told:
		_settled_told = true
		event_emitted.emit("night_settled")
	if sim.eco_active or not sim.mara.has_routes() or sim.mara.state != MaraAgent.ARRIVED or sim.world.is_flag("mara.in_station"):
		_since_arrival = 0.0
		skip_to_eco = false
		return
	_since_arrival += delta
	if not skip_to_eco and _since_arrival >= 10.0:
		skip_to_eco = true
		event_emitted.emit("skip_to_eco")


## Drops the running mission (back to the main menu).
func stop() -> void:
	_log.close("menu")
	sim = null
	fast_forward = false
	skip_to_eco = false
	wait_for_eco = false


func _attach(s: Simulation) -> void:
	sim = s
	skip_to_eco = false
	wait_for_eco = false
	_settled_told = false
	fast_forward = false
	_since_arrival = 0.0
	sim.line_requested.connect(func(key: String, heard: bool) -> void:
		if heard:
			fast_forward = false   # waiting stops when someone speaks: nothing is missed at 12×
		line.emit(key, heard))
	sim.emitted.connect(func(event_name: String) -> void: event_emitted.emit(event_name))
	sim.mission_ended.connect(func(outcome: String) -> void: ended.emit(outcome))
	started.emit(sim)
