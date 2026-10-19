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
## Real seconds of the Eco at its own pace (the jolt, its sound, the last words on the radio) before
## the closing minutes hurry.
const ECO_GRACE := 12.0

var sim: Simulation
var fast_forward: bool = false
var skip_to_eco: bool = false
## The player asked to wait for the Eco (the night is settled): the clock hurries until it begins.
var wait_for_eco: bool = false
## The Eco has begun and played its first moments: the rest of the night runs at WAIT_SPEEDUP.
var hurry_after_eco: bool = false
var _since_eco: float = 0.0
var _settled_told: bool = false
var _since_arrival: float = 0.0
var traveling: bool = false
## Hellem's hints for a player who is stuck (data/nudges/<mission>.json; Nudges).
var nudges: Nudges
var _log: PlaytestLog
## Hurries the clock by itself through dead time (mission.json "idle_when"; ClockPacer).
var pacer := ClockPacer.new()
## A line is being said or read on screen (the Subtitles set it): nothing hurries meanwhile.
var presenting: bool = false
## A night's opening is playing (Cutscene): the night's clock waits for it.
var held: bool = false
## Whether the clock was hurrying at the end of the last frame: a hurry ended by the player acting
## (between frames) is told on the next one.
var _was_hurrying: bool = false
## Intents that only report what the station shows or where things are, not the player acting.
const PASSIVE_INTENTS := ["signal.observe", "signal.read", "robot.at", "robot.state", "operator.focus", "wait"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_log = PlaytestLog.new()   # what testers did each night, for whoever reads their files
	add_child(_log)


func new_game(mission_id: String = "m01") -> void:
	_attach(fresh(mission_id))


## A night at its start, with what the nights before it carried (the campaign's results).
func fresh(mission_id: String) -> Simulation:
	var s := Simulation.create(mission_id)
	s.apply_world(SaveSystem.world_before(mission_id))   # the world as the nights before left it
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
		var step := maxf(0.0, float(entry["t"]) - s.clock.time_s)
		s.advance(step)
		# The panel's contacts cool in real seconds (the station ticks them), and a replay has none:
		# cool them by the game seconds between intents, never fewer than the real ones were (R2b: a
		# replayed save set the panel on fire that had not burned).
		s.fire.update(step, s.power)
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
	if bool(result.get("ok", false)) and not PASSIVE_INTENTS.has(str(data.get("type", ""))):
		pacer.beat()   # the player acted: back to the clock's own pace
	return result


func _process(delta: float) -> void:
	if is_running() and not held:
		_update_skip(delta)
		_update_after_eco(delta)
		var walking := sim.mara.state == MaraAgent.EN_ROUTE and not sim.mara.is_waiting() and not sim.eco_active
		var group_walking := sim.group.state == MaraAgent.EN_ROUTE and not sim.group.is_waiting() and not sim.eco_active
		if (walking or group_walking) and not traveling:
			event_emitted.emit("group_travel_started" if group_walking and not walking else "travel_started")
		walking = walking or group_walking
		traveling = walking
		if fast_forward and live_moment():
			fast_forward = false   # as when someone speaks: nothing is missed at 12×
		if pacer.update(delta, sim, presenting):
			event_emitted.emit("hurry_started")
		pacer.advance(sim, delta * sim.clock.scale * pace())
		# Back at the clock's pace since the last frame (a beat in this one, or the player acting in
		# between): its note leaves with it (finishing inspector 15/10).
		if _was_hurrying and not pacer.hurrying():
			event_emitted.emit("hurry_ended")
		_was_hurrying = pacer.hurrying()
		_update_nudges(delta)


## Hellem's nudges run on real time while the night runs (this node stops under a page) and only
## where the station shows its lines: quiet means no subtitle up or waiting (Subtitles.busy).
func _update_nudges(delta: float) -> void:
	var subtitles := get_tree().get_first_node_in_group(Subtitles.GROUP) as Subtitles
	if nudges == null or subtitles == null or not is_running() or skip_to_eco or wait_for_eco:
		return
	nudges.update(delta, not subtitles.busy())


## The clock's multiplier now, on top of the mission's own time scale.
## The skip to the Eco (chapter 1 once she is safe, or asked for on the radio) waits while a line is
## said, and leaves dead time (ClockPacer.idle) to the pacer, which eases into every beat on the way.
func pace() -> float:
	if live_moment():
		return 1.0
	if skip_to_eco and not presenting and not ClockPacer.idle(sim) and sim.answerable_claims().is_empty():   # (never past a claim he can still answer: R2b)
		return SKIP_SPEEDUP
	var speed := TRAVEL_SPEEDUP if traveling else 1.0
	if fast_forward or hurry_after_eco:
		speed = maxf(speed, WAIT_SPEEDUP)
	return maxf(speed, pacer.pace)


## The clock is hurrying by itself through dead time (the radio's ▶▶).
func hurrying() -> bool:
	return pacer.hurrying()


## A moment the night wants seen as it happens (mission.json "live_when"): no speed-up of any kind
## while it lasts. Chapter 1: CAM-03's anomaly, 20 game seconds that a walk's 4× on the clock's 2×
## made 2.5 real ones (playtest 13/10: the tester and the playthrough both missed it).
func live_moment() -> bool:
	if sim == null:
		return false
	var when: Variant = sim.mission_data().get("live_when")
	return when is Dictionary and Condition.evaluate(when, sim)


## Once the Eco has begun nothing is left to decide (the radio is dead and the outcome settled), so
## after its first moments the closing minutes hurry wherever the player is (playtest 13/10: ~90 real
## seconds that only sped up inside a console). Not on a night whose last minutes still count
## (mission.json "resolve_at_end", chapter 5).
func _update_after_eco(delta: float) -> void:
	if not sim.eco_active or bool(sim.mission_data().get("resolve_at_end", false)):
		_since_eco = 0.0
		hurry_after_eco = false
		return
	_since_eco += delta
	hurry_after_eco = _since_eco >= ECO_GRACE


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
	nudges = null
	fast_forward = false
	skip_to_eco = false
	wait_for_eco = false
	hurry_after_eco = false
	_since_eco = 0.0
	traveling = false
	pacer = ClockPacer.new()
	_was_hurrying = false


func _attach(s: Simulation) -> void:
	sim = s
	skip_to_eco = false
	wait_for_eco = false
	_settled_told = false
	fast_forward = false
	_since_arrival = 0.0
	hurry_after_eco = false
	_since_eco = 0.0
	traveling = false
	pacer = ClockPacer.new()
	_was_hurrying = false
	pacer.watch(sim)
	sim.line_requested.connect(func(key: String, heard: bool) -> void:
		if heard:
			fast_forward = false   # waiting stops when someone speaks: nothing is missed at 12×
		line.emit(key, heard))
	sim.emitted.connect(func(event_name: String) -> void: event_emitted.emit(event_name))
	sim.mission_ended.connect(func(outcome: String) -> void: ended.emit(outcome))
	nudges = Nudges.create(sim)
	started.emit(sim)
