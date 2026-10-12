class_name Simulation
extends RefCounted
## Composition root of the mission rules (TECH_DESIGN §1). Pure logic, no nodes: the `Sim`
## autoload ticks it and the station nodes read its state and send intents.
##
## Time:     step(real_dt) scales real time; advance(game_dt) also serves long actions.
## Intents:  apply({"type": ..., ...}) is the only way the player changes the world. Every intent
##           is logged with its game time, so a log replays to the same result.

signal line_requested(key: String, heard: bool)
signal emitted(event_name: String)
signal mission_ended(outcome: String)

const SAVE_VERSION := 1
const MAX_SUBSTEP := 1.0

const OUTCOME_CROSSING := "travessia"
const OUTCOME_LONG := "rota_longa"
const OUTCOME_INJURED := "ferida"
const OUTCOME_SILENCE := "silencio"

var mission_id: String = ""
var clock := MissionClock.new()
var world := WorldState.new()
var power := PowerGrid.new()
var signals := SignalGraph.new()
var mara := MaraAgent.new()
var robot := RobotModel.new()
var scheduler := EventScheduler.new()

var outcome: String = ""          # decided outcome (may be known before the mission ends)
var ended: bool = false
var eco_active: bool = false
var intent_log: Array[Dictionary] = []

var _mission: Dictionary = {}
var _persuasion: Dictionary = {}
var _contest: Dictionary = {}
var _inferences: Array = []
var _trust_rules: Dictionary = {}
var _accumulators: Dictionary = {}   # id -> {def, progress, done}
var _end_at: float = -1.0


func setup(data: MissionData) -> void:
	assert(data.errors.is_empty(), "mission data errors: %s" % [data.errors])
	_mission = data.mission
	mission_id = str(_mission["id"])
	clock.time_s = MissionClock.parse(str(_mission["start"]))
	clock.scale = float(_mission.get("time_scale", 2.0))
	world.facts = (_mission["facts"] as Dictionary).duplicate(true)
	world.trust = int(_mission.get("trust_start", 50))
	power.setup(data.power)
	signals.setup(data.signals)
	mara.setup(data.routes["routes"])
	_persuasion = data.routes.get("persuasion", {})
	_contest = data.routes.get("contest", {})
	_inferences = data.signals.get("inferences", [])
	_trust_rules = data.routes.get("trust", {})
	scheduler.setup(data.events)
	for acc in _mission.get("accumulators", []):
		_accumulators[acc["id"]] = {"def": acc, "progress": 0.0, "done": false}
	power.pulse_finished.connect(_on_pulse_finished)


static func create(id: String) -> Simulation:
	var sim := Simulation.new()
	sim.setup(MissionData.load_mission(id))
	return sim


# ---------------------------------------------------------------- time

func step(real_dt: float) -> void:
	advance(real_dt * clock.scale)


func advance(game_dt: float) -> void:
	var remaining := game_dt
	while remaining > 0.0 and not ended:
		var dt := minf(remaining, MAX_SUBSTEP)
		remaining -= dt
		var from_t := clock.time_s
		clock.time_s += dt
		power.update(dt)
		robot.update(dt, power.is_powered("robot_charger"))
		_update_accumulators(dt)
		for ev in mara.update(dt, self):
			_on_mara_event(ev)
		for ev in scheduler.collect(from_t, clock.time_s, self):
			run_effects(ev.get("do", []))
		if _end_at >= 0.0 and clock.time_s >= _end_at:
			_finish()


func time_until(hhmm: String) -> float:
	return MissionClock.parse(hhmm) - clock.time_s


# ---------------------------------------------------------------- intents

## Applies a player intent. Returns {"ok": bool, "reason"?: String, ...}.
func apply(intent: Dictionary) -> Dictionary:
	if ended:
		return {"ok": false, "reason": "ended"}
	intent_log.append({"t": clock.time_s, "intent": intent.duplicate(true)})
	match str(intent.get("type", "")):
		"power.switch":
			var result := power.set_switch(str(intent["load"]), bool(intent["on"]))
			return {"ok": result != "unknown", "result": result}
		"power.reset_breaker":
			return {"ok": power.reset_breaker()}
		"signal.observe":
			return _observe(str(intent["id"]))
		"signal.inspect":
			return {"ok": signals.inspect(str(intent["id"]))}
		"signal.analyze":
			return _analyze(str(intent["fact"]))
		"radio.contest":
			return _contest_deck(str(intent.get("evidence", "")))
		"radio.answer":
			return _answer()
		"radio.propose":
			return _propose(str(intent["route"]), str(intent.get("evidence", "")))
		"radio.tell_overpass":
			return _tell_overpass()
		"tape.play":
			return _play_tape(str(intent["tape"]))
		"robot.interact":
			return _robot_interact(str(intent["target"]))
		"robot.state":
			robot.moving = bool(intent.get("moving", robot.moving))
			robot.light = bool(intent.get("light", robot.light))
			robot.docked = bool(intent.get("docked", robot.docked))
			return {"ok": true}
		"wait":
			advance(float(intent["seconds"]))
			return {"ok": true}
	push_error("Simulation: unknown intent %s" % [intent])
	return {"ok": false, "reason": "unknown_intent"}


func can_talk() -> bool:
	return power.is_powered("radio") and not eco_active


func is_available(signal_id: String) -> bool:
	return Condition.evaluate(signals.definition(signal_id).get("available_when", {}), self)


func _observe(id: String) -> Dictionary:
	if not signals.is_defined(id):
		return {"ok": false, "reason": "unknown_signal"}
	if not is_available(id):
		return {"ok": false, "reason": "unavailable"}
	return {"ok": true, "new": signals.discover(id, clock.time_s)}


func _answer() -> Dictionary:
	if not world.is_flag("mara.calling") or world.is_flag("mara.contacted"):
		return {"ok": false, "reason": "no_call"}
	if not can_talk():
		return {"ok": false, "reason": "radio_off"}
	world.set_flag("mara.contacted", true)
	_say("m01.mara.contact_2")
	_say("m01.mara.where")
	signals.discover("S06", clock.time_s)
	return {"ok": true}


## Analysing a conflict on the board: if the right signals are in hand, a deduction appears as a
## new signal (e.g. lamps lit on CAM-01 + sector N2 dead since D1 = CAM-01 is a frozen frame).
func _analyze(fact: String) -> Dictionary:
	var has_conflict := false
	for c in signals.conflicts():
		if c["fact"] == fact:
			has_conflict = true
	if not has_conflict:
		return {"ok": false, "reason": "no_conflict"}
	for inf in _inferences:
		if inf["fact"] != fact:
			continue
		var ready := true
		for id in inf.get("needs", []):
			ready = ready and signals.is_discovered(str(id))
		var any_of: Array = inf.get("needs_any", [])
		if not any_of.is_empty():
			var found := false
			for id in any_of:
				found = found or signals.is_discovered(str(id))
			ready = ready and found
		if ready:
			var id := str(inf["produces"])
			world.set_flag("inference.%s" % id, true)
			signals.discover(id, clock.time_s)
			return {"ok": true, "inference": id}
	return {"ok": true, "inference": ""}


## Convincing Mara the bridge road is unsafe (MISSION_01 §6). She trusts the bulletin and the
## camera, so a lone sensor loses "two against one" unless the player has shown that one source
## copies the other, or that the camera is a frozen frame. Until she doubts the road she will not
## consider any other route.
func _contest_deck(evidence: String) -> Dictionary:
	if not world.is_flag("mara.contacted") or not mara.is_at_start():
		return {"ok": false, "reason": "not_listening"}
	if not can_talk():
		return {"ok": false, "reason": "radio_off"}
	if world.is_flag("mara.doubts_deck"):
		return {"ok": false, "reason": "already_convinced"}
	if evidence != "" and evidence != "trust" and not signals.is_discovered(evidence):
		return {"ok": false, "reason": "evidence_unknown"}
	var rules: Dictionary = _contest.get("evidence", {})
	var accepted := false
	var line := ""
	if evidence == "trust":
		if world.trust >= int(_contest.get("trust_me_min", 100)):
			accepted = true
			world.add_trust(int(_trust_rules.get("trust_me", -10)))
			line = "m01.mara.trust_me_ok"
		else:
			line = "m01.mara.trust_me_no"
	elif rules.has(evidence):
		var rule: Dictionary = rules[evidence]
		if Condition.evaluate(rule.get("requires", {}), self):
			accepted = true
			world.add_trust(int(_trust_rules.get("evidence_accepted", 5)))
			line = str(rule.get("line", _contest.get("accept_line", "")))
		else:
			line = str(rule.get("counter", _contest.get("refuse_line", "")))
	else:
		world.add_trust(int(_trust_rules.get("weak_argument", -3)))
		line = str(_contest.get("refuse_line", "m01.mara.how_know"))
	if line != "":
		_say(line)
	if accepted:
		world.set_flag("mara.doubts_deck", true)
		if mara.route_id == "deck":
			mara.cancel()
	return {"ok": true, "accepted": accepted, "line": line}


## Mara weighs a route proposal against the evidence offered (MISSION_01 §6).
## evidence: a discovered signal id, "trust" ("trust me"), or "" (no argument).
func _propose(route: String, evidence: String) -> Dictionary:
	if not world.is_flag("mara.contacted") or not mara.is_at_start():
		return {"ok": false, "reason": "not_listening"}
	if not can_talk():
		return {"ok": false, "reason": "radio_off"}
	if not _persuasion.has(route):
		return {"ok": false, "reason": "unknown_route"}
	if evidence != "" and evidence != "trust" and not signals.is_discovered(evidence):
		return {"ok": false, "reason": "evidence_unknown"}
	var rule: Dictionary = _persuasion[route]
	var accepted := false
	var line := ""
	var doubts := world.is_flag("mara.doubts_deck")
	if route != "deck" and not doubts:
		_say("m01.mara.why_not_deck")   # first she has to stop believing in the road
		return {"ok": true, "accepted": false, "line": "m01.mara.why_not_deck"}
	if route == "deck" and doubts:
		_say("m01.mara.deck_no")
		return {"ok": true, "accepted": false, "line": "m01.mara.deck_no"}
	if bool(rule.get("always", false)):
		accepted = true
	elif evidence == "trust":
		if world.trust >= int(rule.get("trust_me_min", 100)):
			accepted = true
			world.add_trust(int(_trust_rules.get("trust_me", -10)))
			line = "m01.mara.trust_me_ok"
		else:
			line = "m01.mara.trust_me_no"
	elif evidence != "" and (rule.get("counters", {}) as Dictionary).has(evidence):
		line = str(rule["counters"][evidence])   # true but not enough: she says why
	elif evidence != "" and (rule.get("evidence", []) as Array).has(evidence):
		accepted = true
		world.add_trust(int(_trust_rules.get("evidence_accepted", 5)))
		if evidence == "S12":
			line = "m01.mara.voice_q"
	elif rule.has("accept_when") and Condition.evaluate(rule["accept_when"], self):
		accepted = true
	if not accepted:
		world.add_trust(int(_trust_rules.get("refused", -5)))
		if line == "":
			line = str(rule.get("refuse_line", "m01.mara.how_know"))
	if line != "":
		_say(line)
	if accepted:
		mara.start_route(route)
	return {"ok": true, "accepted": accepted, "line": line}


func _tell_overpass() -> Dictionary:
	if not signals.is_discovered("S07"):
		return {"ok": false, "reason": "evidence_unknown"}
	if not can_talk():
		return {"ok": false, "reason": "radio_off"}
	world.set_flag("mara.knows_overpass", true)
	_say("m01.mara.overpass_ok")
	return {"ok": true}


func _play_tape(tape: String) -> Dictionary:
	var tapes: Dictionary = _mission.get("tapes", {})
	if not tapes.has(tape):
		return {"ok": false, "reason": "unknown_tape"}
	if world.is_flag("tape.%s" % tape):
		return {"ok": false, "reason": "already_played"}
	var def: Dictionary = tapes[tape]
	if not Condition.evaluate(def.get("requires", {}), self):
		return {"ok": false, "reason": "unavailable"}
	advance(float(def["minutes"]) * 60.0)
	if ended:
		return {"ok": false, "reason": "ended"}
	run_effects(def["do"])
	return {"ok": true}


func _robot_interact(target: String) -> Dictionary:
	var targets: Dictionary = _mission.get("robot_targets", {})
	if not targets.has(target):
		return {"ok": false, "reason": "unknown_target"}
	if robot.is_dead() or eco_active:
		return {"ok": false, "reason": "robot_offline"}
	run_effects(targets[target]["do"])
	return {"ok": true}


# ---------------------------------------------------------------- effects

func run_effects(effects: Array) -> void:
	for e in effects:
		var effect := e as Dictionary
		if effect.has("if"):
			var branch := "then" if Condition.evaluate(effect["if"], self) else "else"
			run_effects(effect.get(branch, []))
			continue
		for key in effect:
			var value: Variant = effect[key]
			match key:
				"set_fact":
					for id in value:
						world.set_fact(str(id), value[id])
				"set_flag":
					for id in value:
						world.set_flag(str(id), value[id])
				"discover":
					signals.discover(str(value), clock.time_s)
				"mara_say":
					_say(str(value))
				"mara_route":
					mara.start_route(str(value))
				"mara_injure":
					mara.injured = bool(value)
				"trust":
					world.add_trust(int(value))
				"emit":
					emitted.emit(str(value))
				"eco":
					_start_eco()
				_:
					push_error("Simulation: unknown effect %s" % key)


## Every effect key run_effects understands; used by the data validation test.
static func known_effects() -> Array[String]:
	return ["if", "then", "else", "set_fact", "set_flag", "discover", "mara_say", "mara_route",
		"mara_injure", "trust", "emit", "eco"]


func _say(key: String) -> void:
	line_requested.emit(key, can_talk())


# ---------------------------------------------------------------- systems

func _update_accumulators(dt: float) -> void:
	for id in _accumulators:
		var acc: Dictionary = _accumulators[id]
		if acc["done"]:
			continue
		var def: Dictionary = acc["def"]
		if Condition.evaluate(def["gain_when"], self):
			acc["progress"] = float(acc["progress"]) + float(def["gain_rate"]) * dt
		else:
			acc["progress"] = maxf(0.0, float(acc["progress"]) - float(def["loss_rate"]) * dt)
		if float(acc["progress"]) >= float(def["target"]):
			acc["done"] = true
			run_effects(def.get("on_complete", []))


func accumulator_progress(id: String) -> float:
	var acc: Dictionary = _accumulators[id]
	return clampf(float(acc["progress"]) / float(acc["def"]["target"]), 0.0, 1.0)


func _on_pulse_finished(id: String) -> void:
	run_effects(power.definition(id).get("on_pulse_done", []))


func _on_mara_event(ev: Dictionary) -> void:
	match str(ev["type"]):
		"waiting":
			var waiting: Dictionary = ev["segment"]
			if waiting.has("wait_line"):
				_say(str(waiting["wait_line"]))
		"segment_mid":
			_say(str(ev["segment"]["mid_line"]))
		"segment_started":
			var seg: Dictionary = ev["segment"]
			if seg.has("start_line"):
				_say(str(seg["start_line"]))
		"hazard":
			run_effects(ev["do"])
		"arrived":
			_on_arrival(str(ev["route"]))


func _on_arrival(route: String) -> void:
	if mara.injured:
		outcome = OUTCOME_INJURED
	else:
		outcome = mara.route_outcome(route)
		world.add_trust(int(_trust_rules.get("arrived_safe", 10)))
	_say("m01.mara.arrive")
	if not mara.injured and world.trust >= int(_mission.get("recorder_trust_min", 60)):
		world.set_flag("mara.recorder", true)
		_say("m01.mara.recorder")
	emitted.emit("mara_arrived")


func _start_eco() -> void:
	eco_active = true
	emitted.emit("eco_start")
	if mara.state != MaraAgent.ARRIVED and mara.is_outdoor():
		_say("m01.mara.last")   # heard as the signal dies
		mara.state = MaraAgent.LOST
		outcome = OUTCOME_SILENCE
	world.set_flag("final_transmission", "tx_new" if world.is_flag("tape.tx_d4") else "tx_d4")
	emitted.emit("final_transmission")
	_end_at = clock.time_s + float(_mission.get("end_after_eco_seconds", 180))


func _finish() -> void:
	if outcome == "":
		# Still underground and walking (tunnel or elevator): she is safe, the route decides.
		if mara.state == MaraAgent.EN_ROUTE and not mara.is_outdoor():
			outcome = OUTCOME_INJURED if mara.injured else mara.route_outcome(mara.route_id)
		else:
			outcome = OUTCOME_SILENCE
	ended = true
	eco_active = false
	mission_ended.emit(outcome)


## Results carried into the rest of the campaign (MISSION_01 §10).
func campaign_results() -> Dictionary:
	return {
		"outcome": outcome,
		"trust": world.trust,
		"recorder": world.is_flag("mara.recorder"),
		"heard_tx": world.is_flag("tape.tx_d4"),
		"saw_cam03_anomaly": signals.is_discovered("S13"),
		"energy_unit_minutes": int(round(power.energy_used / 60.0)),
	}


# ---------------------------------------------------------------- save / load

func to_dict() -> Dictionary:
	var acc := {}
	for id in _accumulators:
		acc[id] = {"progress": _accumulators[id]["progress"], "done": _accumulators[id]["done"]}
	return {
		"save_version": SAVE_VERSION,
		"mission": mission_id,
		"clock": clock.to_dict(),
		"world": world.to_dict(),
		"power": power.to_dict(),
		"signals": signals.to_dict(),
		"mara": mara.to_dict(),
		"robot": robot.to_dict(),
		"scheduler": scheduler.to_dict(),
		"accumulators": acc,
		"outcome": outcome,
		"ended": ended,
		"eco_active": eco_active,
		"end_at": _end_at,
		"intent_log": intent_log.duplicate(true),
	}


## Restores a state produced by to_dict(). Call setup() with the same mission first.
func from_dict(d: Dictionary) -> void:
	assert(int(d["save_version"]) == SAVE_VERSION, "save version mismatch")
	clock.from_dict(d["clock"])
	world.from_dict(d["world"])
	power.from_dict(d["power"])
	signals.from_dict(d["signals"])
	mara.from_dict(d["mara"])
	robot.from_dict(d["robot"])
	scheduler.from_dict(d["scheduler"])
	for id in d["accumulators"]:
		if _accumulators.has(id):
			_accumulators[id]["progress"] = float(d["accumulators"][id]["progress"])
			_accumulators[id]["done"] = bool(d["accumulators"][id]["done"])
	outcome = str(d["outcome"])
	ended = bool(d["ended"])
	eco_active = bool(d["eco_active"])
	_end_at = float(d["end_at"])
	intent_log.assign(d["intent_log"])
