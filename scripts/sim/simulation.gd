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

const SAVE_VERSION := 8   # 2: the panel fire (PanelFire); 3: the player's mind (PlayerMind); 4: Sala K's station fuses; 5: the hand-started generator (generator_ready, generator_warm); 6: the upkeep (Upkeep: diesel, filter; PowerGrid.fuel_out, jammed); 7: the week's diesel cans, the can in hand, the log, the filter out; 8: power requests, the log's prophecy, the hollow can
const MAX_SUBSTEP := 1.0

const OUTCOME_CROSSING := "travessia"
const OUTCOME_LONG := "rota_longa"
const OUTCOME_INJURED := "ferida"
const OUTCOME_SILENCE := "silencio"

var mission_id: String = ""
var clock := MissionClock.new()
var world := WorldState.new()
var power := PowerGrid.new()
var fire := PanelFire.new()   # the power panel, overloaded: PanelFire
var upkeep := Upkeep.new()   # the generator's diesel and the ventilation's filter: Upkeep
var mind := PlayerMind.new()   # the dark, the air and the flashlight's battery, on the operator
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
var _overpass_when: Dictionary = {}   # routes.json "overpass_known_when": the player has the chained gate
var _inferences: Array = []
var _trust_rules: Dictionary = {}
var _accumulators: Dictionary = {}   # id -> {def, progress, done}
var _end_at: float = -1.0
## Chapter 2+: continuous meters (CO2), Mara's in-station tasks, data-driven outcomes.
var meters: Dictionary = {}          # id -> value
var _meter_defs: Dictionary = {}
var _tasks: Dictionary = {}
var task: Dictionary = {}            # {id, left, slow}
## Whether Hellem already stands where a task is done (task id -> bool), told by the station, which
## walks her (MaraActor). Only picks her first words: "On my way." when she is already at the panel
## (audit 15/10) becomes a task's "start_line_here" (default "m02.mara.on_it_here"). Not state: a
## line said changes nothing in the night.
var mara_at_task_spot: Callable
var _outcome_rules: Array = []
## Chapter 3+: Teo's group as a second walker (routes.json "group_routes"), its persuasion rules,
## and the timeline montage (signals.json "timeline").
var group := MaraAgent.new()
var timeline := Timeline.new()
var _group_persuasion: Dictionary = {}
## Chapter 4: the Line K gallery (mission.json "k_network"), where the robot is in it, the
## repeaters it dropped and the tunnels it has seen.
var knet := KNetwork.new()
var robot_pos := Vector2(1e6, 1e6)   # far from everything until the console reports it
var robot_in_k: bool = false
var repeaters: Array[Vector2] = []
var repeaters_left: int = 0
var k_explored: Dictionary = {}       # edge index -> true
var _k: Dictionary = {}
## The persistent world's locks (data/locks.json): what is not this night's to use stands locked.
var locks := Locks.new()


func setup(data: MissionData) -> void:
	assert(data.errors.is_empty(), "mission data errors: %s" % [data.errors])
	_mission = data.mission
	mission_id = str(_mission["id"])
	fire._power = power
	if not power.breaker_tripped.is_connected(fire.on_trip):
		power.breaker_tripped.connect(fire.on_trip)
		fire.spread.connect(func() -> void:   # (left burning, its smoke fills the station: the air turns foul)
			if meters.has("co2"):
				meters["co2"] = maxf(float(meters["co2"]), 1200.0))
	clock.time_s = MissionClock.parse(str(_mission["start"]))
	clock.scale = float(_mission.get("time_scale", 2.0))
	world.facts = (_mission["facts"] as Dictionary).duplicate(true)
	world.trust = int(_mission.get("trust_start", 50))   # (set, not added: no "trust changed" at the start)
	if _mission.has("debate"):
		world.set_flag("ensaio.hold", int(_mission["debate"].get("hold_start", 5)))
	power.setup(data.power)
	upkeep.setup(_mission.get("upkeep", {}))   # (the week's stock if no night before left one: apply_world)
	signals.setup(data.signals)
	mara.setup(data.routes["routes"])
	_persuasion = data.routes.get("persuasion", {})
	_contest = data.routes.get("contest", {})
	_overpass_when = data.routes.get("overpass_known_when", {"discovered": "S07"})
	_inferences = data.signals.get("inferences", [])
	_trust_rules = data.routes.get("trust", {})
	scheduler.setup(data.events)
	for acc in _mission.get("accumulators", []):
		_accumulators[acc["id"]] = {"def": acc, "progress": 0.0, "done": false}
	for m in _mission.get("meters", []):
		_meter_defs[m["id"]] = m
		meters[m["id"]] = float(m.get("start", 0.0))
	_tasks = _mission.get("tasks", {})
	_outcome_rules = _mission.get("outcome_rules", [])
	if bool(_mission.get("mara_in_station", false)):
		mara.state = MaraAgent.ARRIVED
		world.set_flag("mara.in_station", true)
		world.set_flag("mara.contacted", true)
	group.setup(data.routes.get("group_routes", {}))
	group.idle_outdoor = false   # waiting indoors (the hospital basement)
	_group_persuasion = data.routes.get("group_persuasion", {})
	timeline.setup(data.signals.get("timeline", {}))
	_k = _mission.get("k_network", {})
	knet.setup(_k)
	repeaters_left = int(_k.get("repeaters", 0))
	robot.battery = float(_mission.get("robot_battery", robot.battery))
	signals.signal_discovered.connect(func(id: String) -> void: timeline.add_clip(id, clip_stamp(id), clip_stamp))
	power.pulse_finished.connect(_on_pulse_finished)
	locks.setup(self)


## Carries the previous chapter's results in (trust, recorder...). Rules come from mission data:
## "carry": {"trust_from": "trust", "trust_offsets": {outcome: delta}, "flags": {result_key: flag}}.
func apply_carry(results: Dictionary) -> void:
	var rules: Dictionary = _mission.get("carry", {})
	if rules.is_empty() or results.is_empty():
		return
	if rules.has("trust_from") and results.has(rules["trust_from"]):
		world.trust = int(results[rules["trust_from"]])
	world.add_trust(int((rules.get("trust_offsets", {}) as Dictionary).get(str(results.get("outcome", "")), 0)))
	for key in rules.get("flags", {}):
		world.set_flag(str(rules["flags"][key]), results.get(key, false))


## Chapter 5: every earlier chapter's results, not only the last one's. mission.json
## "carry_all": {mission id: {"flags": {result key: flag}}}, then "after_carry" effects (Hellem gone,
## the robot lost...). `results_by_mission` maps mission ids to SaveSystem.campaign_results().
## The persistent world (data/locks.json "persist" keys) as the nights before this one left it:
## a valve opened on night 1 stays open. Applied on a fresh night, before the station is built.
func apply_world(snapshot: Dictionary) -> void:
	Locks.merge(world, snapshot)
	upkeep.restore_week(world, _mission.get("upkeep", {}))   # the diesel cans the week has left


## What this night leaves the world in, for the nights after it (SaveSystem.record_world).
func world_snapshot() -> Dictionary:
	upkeep.record_week(world)
	return Locks.snapshot(world)


func apply_carry_all(results_by_mission: Dictionary) -> void:
	var rules: Dictionary = _mission.get("carry_all", {})
	for id in rules:
		var results: Dictionary = results_by_mission.get(id, {})
		for key in (rules[id] as Dictionary).get("flags", {}):
			if results.has(key):
				world.set_flag(str(rules[id]["flags"][key]), results[key])
	run_effects(_mission.get("after_carry", []))


## The night was lost: the outcome is one the mission lists as failed (mission.json
## "failed_outcomes"). Allan, 18/10: "se a pessoa não conseguir guiar a Hellem até o eco chegar, ela
## tem que fazer a noite de novo": no next night until it is done.
func failed() -> bool:
	return outcome != "" and (mission_data().get("failed_outcomes", []) as Array).has(outcome)


## Read-only view of the mission definition (tasks, tapes...) for the station's presentation.
func mission_data() -> Dictionary:
	return _mission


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
		_update_hold(dt)
		robot.drain_scale = float(_k.get("drain_scale", 1.0)) if robot_in_k else 1.0
		robot.update(dt, power.is_powered("robot_charger"))
		_update_k(dt)
		_update_accumulators(dt)
		_update_meters(dt)
		_update_requests(dt)
		_update_task(dt)
		_update_claims()
		_release_her_words()
		for ev in mara.update(dt, self):
			_on_mara_event(ev)
		for ev in group.update(dt, self):
			_on_group_event(ev)
		for ev in scheduler.collect(from_t, clock.time_s, self):
			run_effects(ev.get("do", []))
		if _end_at >= 0.0 and clock.time_s >= _end_at:
			_finish()


func time_until(hhmm: String) -> float:
	return MissionClock.parse(hhmm) - clock.time_s


## Nothing left tonight that changes how it ends (mission.json "settled_when"): the radio offers to
## wait for the Eco instead of making the player sit through it.
func night_settled() -> bool:
	return _mission.has("settled_when") and not eco_active and not ended \
		and Condition.evaluate(_mission["settled_when"], self)


## Game seconds left before tonight's Eco (mission.json "eco_at"); 0 once it has begun.
func seconds_to_eco() -> float:
	if eco_active or ended:
		return 0.0
	return maxf(0.0, time_until(str(_mission.get("eco_at", "04:12"))))


## The clock time of the next thing tonight that is known to come by the clock alone: a timed event
## (events.json "at"), a walker reaching a line, a hazard or the end of a stretch, Hellem finishing a
## task, a counter filling (mission.json "accumulators"), the Eco. INF when nothing is due. The
## clock's hurry (ClockPacer) eases down to land on it; a beat no clock can foresee (a condition
## coming true) stops the hurry where it happens instead.
func next_beat_at() -> float:
	var now := clock.time_s
	var best := scheduler.next_at(now, self)
	if not eco_active and not ended:
		best = minf(best, MissionClock.parse(str(_mission.get("eco_at", "04:12"))))
	best = minf(best, now + mara.seconds_to_next_mark(self))
	best = minf(best, now + group.seconds_to_next_mark(self))
	if not task.is_empty():
		best = minf(best, now + maxf(0.0, float(task["left"])))
	for id in _accumulators:
		var acc: Dictionary = _accumulators[id]
		var def: Dictionary = acc["def"]
		if not acc["done"] and float(def["gain_rate"]) > 0.0 and Condition.evaluate(def["gain_when"], self):
			best = minf(best, now + maxf(0.0, float(def["target"]) - float(acc["progress"])) / float(def["gain_rate"]))
	return maxf(best, now)


## Something is going wrong that the player could still stop: a meter rising (the air, with the
## ventilation off) or the station's breaker down. The clock never hurries through it.
func building_up() -> bool:
	if not power.breaker_ok:
		return true
	for id in _meter_defs:
		var def: Dictionary = _meter_defs[id]
		if float(meters[id]) < float(def.get("max", 1e9)) and Condition.evaluate(def["gain_when"], self):
			return true
	return false


# ---------------------------------------------------------------- intents

## Applies a player intent. Returns {"ok": bool, "reason"?: String, ...}.
func apply(intent: Dictionary) -> Dictionary:
	if ended:
		return {"ok": false, "reason": "ended"}
	# A held spray comes every frame: one log entry for the whole burst (its dt summed), not one per
	# frame (R3-R5: a save carried thousands).
	var last: Dictionary = intent_log[-1] if not intent_log.is_empty() else {}
	if str(intent.get("type", "")) == "fire.spray" and str((last.get("intent", {}) as Dictionary).get("type", "")) == "fire.spray" and clock.time_s - float(last.get("until", last["t"])) < 1.0:
		last["intent"]["dt"] = float(last["intent"].get("dt", 0.0)) + float(intent.get("dt", 0.0))
		last["until"] = clock.time_s   # (it keeps the burst's first moment as "t": a replay sprays then, before the fire regrows; R6)
	else:
		intent_log.append({"t": clock.time_s, "intent": intent.duplicate(true)})
	match str(intent.get("type", "")):
		"upkeep.take_can":   # a can off the pallet into the hand ("which": full, or dark: the TURNO 213 one)
			return upkeep.take_can(str(intent.get("which", Upkeep.FULL)), MissionClock.format(clock.time_s), power.fuel_out or not power.breaker_ok)
		"upkeep.put_back":   # the full can back on the pallet
			return upkeep.put_back()
		"upkeep.drop_empty":   # the empty can set down
			return upkeep.drop_empty()
		"upkeep.pick_empty":   # an empty can picked up off the floor
			return upkeep.pick_empty()
		"upkeep.pump":   # the old drum's last dregs run into the empty can in hand (once a night, the racks bare)
			return upkeep.pump_dregs(MissionClock.format(clock.time_s))
		"upkeep.refuel":   # the can in hand poured into the generator's tank
			var r := upkeep.refuel(power)
			if bool(r.get("ok", false)) and str(r.get("poured", "")) == Upkeep.DARK:
				mind.dread = maxf(mind.dread, 0.55)   # (its fumes: the things that are not there come closer)
				world.set_flag("upkeep.dark_poured", true)
			return r
		"upkeep.take_filter":   # the ventilation's filter out of its housing (the fan stops)
			return upkeep.take_filter(power)
		"upkeep.put_filter":   # back in, beaten clean (or as it was: "cleaned": false)
			return upkeep.put_filter(power, bool(intent.get("cleaned", true)))
		"upkeep.clean":   # the ventilation's filter out, cleaned, back in (in one go)
			return upkeep.clean(power)
		"upkeep.ghost":   # the station saw nobody in the power room: the pending refuel by nobody happens
			return upkeep.apply_ghost(MissionClock.format(clock.time_s))
		"fire.spray":   # the extinguisher on the panel's fire for `dt` seconds
			return {"ok": true, "out": fire.spray(float(intent.get("dt", 0.0)))}
		"power.switch":
			var result := power.set_switch(str(intent["load"]), bool(intent["on"]))
			return {"ok": result != "unknown", "result": result}
		"power.reset_breaker":
			if fire.burning():
				return {"ok": false, "reason": "fire"}   # (the panel is on fire: nothing resets it)
			var why := power.reset_refusal()
			if power.reset_breaker():
				return {"ok": true}
			return {"ok": false, "reason": why}
		"signal.observe":
			return _observe(str(intent["id"]))
		"k49.found":   # the operator dragged the archive shelf out: door K-49 is in the open (locks: k49_shelf)
			world.set_flag("k49.found", true)
			if signals.is_defined("K5") and not signals.is_discovered("K5"):
				_observe("K5")
			return {"ok": true}
		"signal.inspect":
			return {"ok": signals.inspect(str(intent["id"]))}
		"signal.read":   # the board had this card's claims in front of the player (flag "read.<id>")
			if not signals.is_discovered(str(intent["id"])):
				return {"ok": false, "reason": "evidence_unknown"}
			world.set_flag("read.%s" % intent["id"], true)
			return {"ok": true}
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
		"radio.listen":
			return _listen(str(intent["station"]))
		"power.feeder":
			return {"ok": true, "result": power.set_feeder(str(intent["feeder"]), bool(intent["on"]))}
		"power.k_tie":
			var tie := bool(intent["on"])
			power.k_on_bus = tie
			# Tied back after the cut, the cut is undone (R2b: night five still ended "silence" with K on
			# the bus); cut again, it counts again (its event only fires once).
			if tie and world.is_flag("k.cut.station"):
				world.set_flag("k.cut.station", false)
				world.set_flag("k.retied", true)
			elif not tie and world.is_flag("k.retied"):
				world.set_flag("k.cut.station", true)
			if tie and power.breaker_ok and power.demand() > power.capacity:   # (its load back on the bus: R2b)
				power._trip()
			emitted.emit("k_tie")
			return {"ok": true}
		"power.generator":
			return _set_generator(bool(intent["on"]))
		"mara.task":
			return _start_task(str(intent["task"]))
		"tape.play":
			return _play_tape(str(intent["tape"]))
		"robot.interact":
			return _robot_interact(str(intent["target"]))
		"robot.backtrack":   # the robot lost the link in line K and backs up its own trail (robot console)
			world.set_flag("robot.backtracked", true)
			if world.is_flag("k.antenna"):   # (with the antenna down: it is the chain that broke, not the base)
				world.set_flag("robot.backtracked_antenna", true)
			emitted.emit("robot_backtrack")
			return {"ok": true}
		"robot.state":
			robot.moving = bool(intent.get("moving", robot.moving))
			robot.light = bool(intent.get("light", robot.light))
			robot.infrared = bool(intent.get("infrared", robot.infrared))
			robot.docked = bool(intent.get("docked", robot.docked))
			return {"ok": true}
		"robot.at":   # where the robot is, in the tunnel's x/z metres (sent by the robot console)
			return _robot_at(Vector2(float(intent["x"]), float(intent["z"])))
		"robot.drop_repeater":
			return _drop_repeater()
		"robot.pick_repeater":
			return _pick_repeater()
		"radio.tune":   # the receiver locked onto a station ("" = none); Teo is heard only on his
			world.set_flag("radio.tuned", str(intent.get("station", "")))
			return {"ok": true}
		"group.answer":
			return _answer_group()
		"group.propose":
			return _propose_group(str(intent["plan"]), str(intent.get("evidence", "")))
		"group.ask":
			return _ask_group()
		"timeline.arrange":
			return {"ok": timeline.arrange(str(intent["thread"]), intent.get("tonight", []), intent.get("other", []))}
		"timeline.move":
			return {"ok": timeline.move(str(intent["thread"]), str(intent["clip"]), int(intent.get("step", 0)), bool(intent.get("swap", false)))}
		"timeline.check":
			return _check_timeline(str(intent["thread"]))
		"debate.counter":
			return _counter(str(intent["claim"]), str(intent["evidence"]))
		"act":
			return _act(str(intent["id"]))
		"operator.focus":   # the operator sat down at a console (chapter 5: the ENSAIO says so first)
			return _operator_focus(str(intent["console"]))
		"wait":
			advance(float(intent["seconds"]))
			return {"ok": true}
	push_error("Simulation: unknown intent %s" % [intent])
	return {"ok": false, "reason": "unknown_intent"}


func can_talk() -> bool:
	return power.is_powered("radio") and not eco_active


## A signal tonight's chapter defines and whose data condition holds now. One the chapter does not
## define is never available (playtest 13/10: chapter 1's sensor ids read as "available" on night 2,
## and the chart recorder asked for them every frame it was watched, 3000 refusals in the save).
func is_available(signal_id: String) -> bool:
	return signals.is_defined(signal_id) \
		and Condition.evaluate(signals.definition(signal_id).get("available_when", {}), self)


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
	# Some conflicts are not settled on the board (chapter 3: the street is rebuilt on the timeline).
	return {"ok": true, "inference": "", "hint": str((_mission.get("analysis_hints", {}) as Dictionary).get(fact, ""))}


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
	var verdict := judge_contest(evidence)
	var accepted := bool(verdict["accepted"])
	var line := str(verdict["line"])
	world.add_trust(int(verdict["trust"]))
	if line != "":
		_say(line)
	world.set_flag("tried.contest.%s" % (evidence if evidence != "" else "none"), "ok" if accepted else "no")
	if accepted:
		world.set_flag("mara.doubts_deck", true)
		if mara.route_id == "deck":
			mara.cancel()
	return {"ok": true, "accepted": accepted, "line": line}


## What Mara would answer to "the road is not safe" with this evidence right now, without saying or
## changing anything: {"accepted", "line", "trust" (the change it would cost or earn)}. The radio asks
## it to keep its "already tried" marks honest (playtest 13/10: S03 lost "two against one", S01's
## metadata then made it win, and the menu still said it had failed).
func judge_contest(evidence: String) -> Dictionary:
	var rules: Dictionary = _contest.get("evidence", {})
	if evidence == "trust":
		if world.trust >= int(_contest.get("trust_me_min", 100)):
			return {"accepted": true, "line": "m01.mara.trust_me_ok", "trust": int(_trust_rules.get("trust_me", -10))}
		return {"accepted": false, "line": "m01.mara.trust_me_no", "trust": 0}
	if rules.has(evidence):
		var rule: Dictionary = rules[evidence]
		if Condition.evaluate(rule.get("requires", {}), self):
			return {"accepted": true, "line": str(rule.get("line", _contest.get("accept_line", ""))),
				"trust": int(_trust_rules.get("evidence_accepted", 5))}
		return {"accepted": false, "line": str(rule.get("counter", _contest.get("refuse_line", ""))), "trust": 0}
	return {"accepted": false, "line": str(_contest.get("refuse_line", "m01.mara.how_know")),
		"trust": int(_trust_rules.get("weak_argument", -3))}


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
	var verdict := judge_route(route, evidence)
	var line := str(verdict["line"])
	if bool(verdict["gate"]):   # she has not let go of the road yet (or already has): nothing weighed
		_say(line)
		return {"ok": true, "accepted": false, "line": line}
	var accepted := bool(verdict["accepted"])
	world.add_trust(int(verdict["trust"]))
	if line != "":
		_say(line)
	world.set_flag("tried.%s.%s" % [route, evidence if evidence != "" else "none"], "ok" if accepted else "no")
	if accepted:
		mara.start_route(route)
	return {"ok": true, "accepted": accepted, "line": line}


## What Mara would answer to this route proposal right now, without saying or changing anything:
## {"accepted", "line", "trust", "gate"}; "gate" when she does not weigh it at all (any route but the
## road before she doubts it, the road after). An accepted route says its "accept_line" from
## routes.json (playtest 13/10: only "trust me" had an answer; with real evidence she went silent).
func judge_route(route: String, evidence: String) -> Dictionary:
	var rule: Dictionary = _persuasion.get(route, {})
	var doubts := world.is_flag("mara.doubts_deck")
	if route != "deck" and not doubts:   # first she has to stop believing in the road
		return {"accepted": false, "line": "m01.mara.why_not_deck", "trust": 0, "gate": true}
	if route == "deck" and doubts:
		return {"accepted": false, "line": "m01.mara.deck_no", "trust": 0, "gate": true}
	var accepted := false
	var line := ""
	var trust := 0
	if bool(rule.get("always", false)):
		accepted = true
	elif evidence == "trust":
		if world.trust >= int(rule.get("trust_me_min", 100)):
			accepted = true
			trust = int(_trust_rules.get("trust_me", -10))
			line = "m01.mara.trust_me_ok"
		else:   # a route may say what she would need instead (playtest 13/10: refusals point somewhere)
			line = str(rule.get("trust_refuse_line", "m01.mara.trust_me_no"))
	elif evidence != "" and (rule.get("counters", {}) as Dictionary).has(evidence):
		line = str(rule["counters"][evidence])   # true but not enough: she says why
	elif evidence != "" and (rule.get("evidence", []) as Array).has(evidence):
		accepted = true
		trust = int(_trust_rules.get("evidence_accepted", 5))
		if evidence == "S12":
			line = "m01.mara.voice_q"
		line = str((rule.get("evidence_lines", {}) as Dictionary).get(evidence, line))
	elif rule.has("accept_when") and Condition.evaluate(rule["accept_when"], self):
		accepted = true
	if not accepted:
		trust = int(_trust_rules.get("refused", -5))
		if line == "":
			line = str(rule.get("refuse_line", "m01.mara.how_know"))
	elif line == "":
		line = str(rule.get("accept_line", ""))
	return {"accepted": accepted, "line": line, "trust": trust, "gate": false}


## The player has found out the yard's west gate is chained (routes.json "overpass_known_when"):
## CAM-02 cannot show the chain itself (the gate stands behind the tipped car), so the warning waits
## until a card that says so was read on the board (playtest 13/10: the button gave the find away).
func overpass_known() -> bool:
	return Condition.evaluate(_overpass_when, self)


func _tell_overpass() -> Dictionary:
	if not overpass_known():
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


## The lock comes first: a seized valve, a bolted grate or a tagged-out breaker answers with a line
## and a sound (robot_console shows and plays it), and nothing moves.
func _robot_interact(target: String) -> Dictionary:
	var targets: Dictionary = _mission.get("robot_targets", {})
	if robot.is_dead() or eco_active:
		return {"ok": false, "reason": "robot_offline"}
	var lock := locks.try(target)
	if not lock["ok"]:
		return lock
	if not targets.has(target):
		return {"ok": false, "reason": "unknown_target"}
	run_effects(targets[target]["do"])
	return {"ok": true}


# ---------------------------------------------------------------- effects

## Seconds the station stays dark after a wrong fuse is put back (Allan: "vai passar 2 minutos sem
## voltar as coisas").
const FUSE_RESTART := 120.0


## Sala K's carriers are labelled wrong (chapter 2): one that feeds the station, drawn, blacks it out
## while it is out; the robot putting it back starts the relays' two minutes.
func _station_fuse(id: String) -> void:
	var flag := "fuse.out.%s" % id
	var out := not world.is_flag(flag)
	world.set_flag(flag, out)
	var any_out := false
	for f in ["sala_k_fuse_a", "sala_k_fuse_k"]:
		any_out = any_out or world.is_flag("fuse.out.%s" % f)
	power.pull_station_fuse(any_out, FUSE_RESTART)
	emitted.emit("station_fuse_out" if out else "station_fuse_in")


## Hellem asleep in the station says nothing (R2b: she confessed in her sleep): her lines, and what
## the player learns from them (the "discover" after them in the same effects), wait in the flag
## "mara.held" and come, in order, once she wakes. Everything else in the event happens now (R3:
## holding whole events lost night four's tape and night two's trap).
var _holding_her_words := false


func _she_sleeps() -> bool:
	return world.is_flag("mara.in_station") and mara_condition() == "asleep"


const HELD_STALE := 600.0   # game seconds after which a line that only reacted is no longer said


func _hold_for_her(effect: Dictionary) -> void:
	var held: Array = world.flag("mara.held") if world.flag("mara.held") is Array else []
	var e := effect.duplicate(true)
	e["_at"] = clock.time_s
	held.append(e)
	world.set_flag("mara.held", held)


## Once she wakes: what she learned to tell (a line followed by what it reveals) comes in full;
## a line that only reacted to the moment comes only if the moment is not long gone (R4 review:
## woken, she said the fake call's "not me" and her confession in one breath, half an hour late).
func _release_her_words() -> void:
	var held: Variant = world.flag("mara.held")
	if not (held is Array) or (held as Array).is_empty() or _she_sleeps():
		return
	world.set_flag("mara.held", [])
	var list := held as Array
	var out: Array = []
	var dropping := false
	for i in list.size():
		var e: Dictionary = (list[i] as Dictionary).duplicate()
		var at := float(e.get("_at", clock.time_s))
		e.erase("_at")
		if e.has("mara_say"):
			var reveals := false
			for j in range(i + 1, list.size()):
				if (list[j] as Dictionary).has("mara_say"):
					break
				reveals = reveals or (list[j] as Dictionary).has("discover")
			dropping = not reveals and clock.time_s - at > HELD_STALE
			if dropping:
				continue
		elif e.has("trust") and dropping:
			continue   # (a reaction she slept through costs nothing)
		out.append(e)
	run_effects(out)


func run_effects(effects: Array) -> void:
	var was_holding := _holding_her_words
	for e in effects:
		var effect := e as Dictionary
		if effect.has("if"):
			var branch := "then" if Condition.evaluate(effect["if"], self) else "else"
			run_effects(effect.get(branch, []))
			continue
		if effect.has("mara_say") and _she_sleeps():
			_hold_for_her(effect)
			_holding_her_words = true
			continue
		if (effect.has("discover") or effect.has("trust")) and _holding_her_words:   # (what she learns and how she takes it go with her words: R5, trust lost in her sleep)
			_hold_for_her(effect)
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
				"phantom":
					power.set_phantom(int(value))
				"station_fuse":   # a carrier in Sala K that feeds the station, not K: drawn, or put back
					_station_fuse(str(value))
				"feeder_hold":   # she pulls a feeder open and holds it as long as she can (seconds), then lets go
					for f in value:
						power.set_feeder(str(f), false, true)
						world.set_flag("hold.%s" % f, float(value[f]))
				"feeder":   # by hand (Mara): she holds the lever, the recloser stays out
					for f in value:
						power.set_feeder(str(f), bool(value[f]), true)
				"reset_breaker":
					if not fire.burning():   # (nobody resets a panel on fire, Hellem included)
						power.reset_breaker()
				"radio_say":
					line_requested.emit(str(value), power.is_powered("radio") and not eco_active)
				"add_flag":
					for id in value:
						world.set_flag(str(id), int(world.flag(str(id)) if world.flag(str(id)) != null else 0) + int(value[id]))
				"k_bus":
					power.k_on_bus = bool(value)
				"outcome":
					outcome = str(value)
				"teo_say":
					teo_say(str(value))
				"group_route":
					group.start_route(str(value))
				"group_injure":
					group.injured = bool(value)
				"ensaio_say":
					line_requested.emit(str(value), true)   # every speaker in the station, radio on or off
				"robot_battery":
					robot.battery = float(value)
				"stamp_fact":   # a fact set to the time it happened ("se07.reclosed_at": "03:11")
					world.set_fact(str(value), MissionClock.format(clock.time_s))
				"trip_breaker":
					power.trip()
				"unlock":   # a lock opened by an item or an event (data/locks.json), for good
					locks.unlock(str(value))
				"blackout":   # the breaker out and locked for this many seconds (the generator trap)
					power.trip(float(value))
				# The night's own crises (Allan, 18/10: "dá pra zerar sem o gerador pegar fogo, sem
				# alucinação, sem desligar a ventilação"): they come whatever the player does.
				"ignite":   # the panel catches fire from the night's own overload
					if not fire.burning():
						fire._ignite()
				"starve":   # the generator's tank down to its last few %: it sputters, a can is needed
					upkeep.fuel = minf(upkeep.fuel, float(value))
				"clog":   # the ventilation's filter nearly choked: clean it or the air goes foul
					upkeep.filter = minf(upkeep.filter, float(value))
				"ghost_refuel":   # a can gone and the tank lower, logged in his hand: once nobody is watching
					upkeep.queue_ghost(value as Dictionary)
				"power_request":   # someone out there asks for a load kept on a while (the week's diesel decides who gets it)
					_request_power(value as Dictionary)
				"dread":   # a spell of the things that are not there, light or no light
					mind.dread = maxf(mind.dread, float(value))
				_:
					push_error("Simulation: unknown effect %s" % key)
	_holding_her_words = was_holding


## Every effect key run_effects understands; used by the data validation test.
static func known_effects() -> Array[String]:
	return ["if", "then", "else", "set_fact", "set_flag", "discover", "mara_say", "mara_route",
		"mara_injure", "trust", "emit", "eco", "phantom", "station_fuse", "feeder", "feeder_hold", "reset_breaker", "radio_say",
		"add_flag", "k_bus", "outcome", "teo_say", "group_route", "group_injure", "ensaio_say",
		"robot_battery", "trip_breaker", "stamp_fact", "blackout", "unlock", "ignite", "starve", "clog", "ghost_refuel", "power_request", "dread"]


func _say(key: String) -> void:
	if key.contains(".mara.") and _she_sleeps():   # (asleep, even her own replies wait: R4, "let go" and "busy" in her sleep)
		_hold_for_her({"mara_say": key})
		return
	# Inside the station Mara answers on the intercom (battery bus): heard even in a blackout.
	line_requested.emit(key, can_talk() or world.is_flag("mara.in_station"))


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
			acc["done"] = not bool(def.get("repeat", false))   # "repeat": it starts counting again
			acc["progress"] = 0.0 if bool(def.get("repeat", false)) else acc["progress"]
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
	if group.has_routes() and group.state != MaraAgent.ARRIVED and group.is_outdoor():
		group.state = MaraAgent.LOST   # caught in the street
		emitted.emit("group_lost")
	if not bool(_mission.get("resolve_at_end", false)):   # chapter 5: the last three minutes still count
		_resolve_outcome_rules()
	if mara.state != MaraAgent.ARRIVED and mara.is_outdoor():
		_say("m01.mara.last")   # heard as the signal dies
		mara.state = MaraAgent.LOST
		outcome = OUTCOME_SILENCE
	world.set_flag("final_transmission", "tx_new" if world.is_flag("tape.tx_d4") else "tx_d4")
	emitted.emit("final_transmission")
	_end_at = clock.time_s + float(_mission.get("end_after_eco_seconds", 180))


func _finish() -> void:
	_resolve_outcome_rules()
	if outcome == "":
		# Still underground and walking (tunnel or elevator): she is safe, the route decides.
		if mara.state == MaraAgent.EN_ROUTE and not mara.is_outdoor():
			outcome = OUTCOME_INJURED if mara.injured else mara.route_outcome(mara.route_id)
		else:
			outcome = OUTCOME_SILENCE
	ended = true
	eco_active = false
	mission_ended.emit(outcome)


func _resolve_outcome_rules() -> void:
	if outcome != "" or _outcome_rules.is_empty():
		return
	for rule in _outcome_rules:
		if Condition.evaluate(rule.get("when", {}), self):
			outcome = str(rule["outcome"])
			return


# ---------------------------------------------------------------- chapter 2 systems

func _update_meters(dt: float) -> void:
	for id in _meter_defs:
		var def: Dictionary = _meter_defs[id]
		var v := float(meters[id])
		if Condition.evaluate(def["gain_when"], self):
			v += float(def["gain_rate"]) * dt
		else:
			v -= float(def["loss_rate"]) * dt
		if id == "co2" and upkeep.filter_out:   # (the duct open behind the filter: the foul air comes in faster while he cleans it)
			v += float(def["gain_rate"]) * dt * DUCT_PULL
		meters[id] = clampf(v, 0.0, float(def.get("max", 1e9)))


## Someone out there asks for a load to be kept on (Allan, 20/10: "racionar gente"): with the week's
## diesel counted, who gets the light is the player's to decide. `value`: {"id", "load", "minutes" it
## must stay powered, "answer" minutes to switch it on if it is off, and the effects for "kept",
## "cut" (it went dark before the time: switched off, or the generator ran dry) and "ignored"}.
const DUCT_PULL := 2.0
var requests: Dictionary = {}   # id -> {load, need (game s still to run), answer (game s left to switch it on), kept, cut, ignored}


func _request_power(value: Dictionary) -> void:
	requests[str(value["id"])] = {"load": str(value["load"]), "need": float(value.get("minutes", 10)) * 60.0,
		"answer": float(value.get("answer", 3)) * 60.0, "on": false,
		"kept": value.get("kept", []), "cut": value.get("cut", []), "ignored": value.get("ignored", [])}


func _update_requests(dt: float) -> void:
	for id in requests.keys():
		var r: Dictionary = requests[id]
		var lit := power.is_powered(str(r["load"]))
		if not bool(r["on"]):
			if lit:
				r["on"] = true
			else:
				r["answer"] = float(r["answer"]) - dt
				if float(r["answer"]) <= 0.0:
					requests.erase(id)
					run_effects(r["ignored"])
				continue
		if not lit:
			requests.erase(id)
			world.set_flag("request.%s" % id, "cut")
			run_effects(r["cut"])
			continue
		r["need"] = float(r["need"]) - dt
		if float(r["need"]) <= 0.0:
			requests.erase(id)
			world.set_flag("request.%s" % id, "kept")
			run_effects(r["kept"])


## Mara's state inside the station from the CO2 meter: "ok" | "drowsy" | "asleep".
func mara_condition() -> String:
	if mara_away():   # (down line K or wherever an errand takes her, the control room's air is not hers: R2b)
		return "ok"
	var co2 := float(meters.get("co2", 0.0))
	var limits: Dictionary = _mission.get("co2_limits", {"drowsy": 900, "asleep": 1500})
	if co2 >= float(limits["asleep"]):
		return "asleep"
	if co2 >= float(limits["drowsy"]):
		return "drowsy"
	return "ok"


## On an errand that takes her out of the station (a task marked "away" in mission.json).
func mara_away() -> bool:
	return not task.is_empty() and bool((_tasks.get(task["id"], {}) as Dictionary).get("away", false))


func _start_task(id: String) -> Dictionary:
	if not world.is_flag("mara.in_station"):
		return {"ok": false, "reason": "mara_absent"}
	if not _tasks.has(id):
		return {"ok": false, "reason": "unknown_task"}
	if not power.breaker_ok and id != "reset_breaker":
		pass   # the intercom is wired to the battery bus: it works in a blackout
	if not task.is_empty():
		_say("m02.mara.busy")
		return {"ok": false, "reason": "busy"}
	var def: Dictionary = _tasks[id]
	if not task_available(id):
		return {"ok": false, "reason": "unavailable"}
	if world.is_flag("mara.at_lever") and id not in ["b_now", "feeder_b_off"]:
		world.set_flag("mara.at_lever", false)   # (another errand takes her off B's lever)
	if mara_condition() == "asleep":
		return {"ok": false, "reason": "asleep"}
	for refusal: Dictionary in def.get("refusals", []):   # (a reason of hers to say no, with its own line)
		if Condition.evaluate(refusal.get("when", {}), self):
			_say(str(refusal.get("line", "m02.mara.no")))
			return {"ok": true, "accepted": false}
	if def.has("refuse_when") and Condition.evaluate(def["refuse_when"], self):
		_say(str(def.get("refuse_line", "m02.mara.no")))
		return {"ok": true, "accepted": false}
	var slow := mara_condition() == "drowsy"
	task = {"id": id, "left": float(def["seconds"]) * (2.0 if slow else 1.0), "slow": slow}
	_say(task_start_line(id, def) if not slow else "m02.mara.sleepy")
	emitted.emit("task_started")
	return {"ok": true, "accepted": true}


## Her first words on taking a task: its own line, or "On my way."; when she already stands where
## the task is done, its "start_line_here" (by default for the plain "On my way.", "I'm right here.").
func task_start_line(id: String, def: Dictionary) -> String:
	var here := mara_at_task_spot.is_valid() and bool(mara_at_task_spot.call(id))
	if here and (def.has("start_line_here") or not def.has("start_line")):
		return str(def.get("start_line_here", "m02.mara.on_it_here"))
	return str(def.get("start_line", "m02.mara.on_it"))


## A task Hellem can be asked for now: its data condition holds and a one-off task is not done.
func task_available(id: String) -> bool:
	if not _tasks.has(id):
		return false
	var def: Dictionary = _tasks[id]
	if bool(def.get("once", false)) and world.is_flag("task.%s.done" % id):
		return false
	return Condition.evaluate(def.get("requires", {}), self)


## Hellem holding a heavy lever open (effect "feeder_hold"): when her strength runs out she lets go
## and it closes. A K pulse while feeder B stands open is what proves CAM-03 is not on B (K8 needs it:
## the player has to call "now" so the hold catches one; Allan, 15/10: night 2 played itself).
func _update_hold(dt: float) -> void:
	for f in ["A", "B"]:
		var key := "hold.%s" % f
		if world.flag(key) == null or float(world.flag(key)) <= 0.0:
			continue
		var left := float(world.flag(key)) - dt
		world.set_flag(key, left)
		if left <= 0.0 and not bool(power.feeder_on.get(f, true)):
			power.external_trip = true   # (she let go: a trip from that is not the player's overload; R2b)
			power.set_feeder(f, true, true)
			power.external_trip = false
			_say("m02.mara.let_go")
		# (she stays at the lever for another try; "Religar o B" or another errand sends her away)
	var holding_b := world.flag("hold.B") != null and float(world.flag("hold.B")) > 0.0
	if holding_b and not bool(power.feeder_on.get("B", true)) and RecorderWatch.pulsing(power.clock_time):
		world.set_flag("k.pulse_with_b_open", true)   # (only her timed hold proves it: R2 review)


func _update_task(dt: float) -> void:
	if task.is_empty():
		return
	if not world.is_flag("mara.in_station") and not mara_away():   # (she left the station mid-errand: it is not done by her; R5)
		task = {}
		return
	if mara_condition() == "asleep":   # (asleep in the foul air, her errand waits for her: R2 review)
		return
	# On the leg hurt at the bridge (hellem.leg) her limp is ~2.6× slower than the walk the errands'
	# times were set for: the errand's clock runs once she is there (finishing inspector 18/10: the
	# breaker came back while she was still in the corridor).
	if world.is_flag("hellem.leg") and mara_at_task_spot.is_valid() and not bool(mara_at_task_spot.call(str(task["id"]))):
		return
	task["left"] = float(task["left"]) - dt
	if float(task["left"]) > 0.0:
		return
	var def: Dictionary = _tasks[task["id"]]
	world.set_flag("task.%s.done" % task["id"], true)
	task = {}
	run_effects(def.get("do", []))
	var resets := (def.get("do", []) as Array).any(func(e: Variant) -> bool: return e is Dictionary and (e as Dictionary).has("reset_breaker"))
	if resets and not power.breaker_ok:   # (locked out, or the panel on fire: she says it would not hold; R2b)
		_say("m02.mara.breaker_wont")
	elif def.has("done_line"):
		_say(str(def["done_line"]))
	emitted.emit("task_done")


func _listen(station_id: String) -> Dictionary:
	var on_air := str(world.flag("radio.on_air")) if world.flag("radio.on_air") != null else ""
	if on_air == "" or not on_air.begins_with(station_id) or not power.is_powered("radio"):
		return {"ok": false, "reason": "nothing_on_air"}
	var key := "heard.%s" % on_air
	if world.is_flag(key):
		return {"ok": true, "new": false}
	world.set_flag(key, true)
	world.set_flag("%s.heard" % station_id, int(world.flag("%s.heard" % station_id)) + 1 if world.flag("%s.heard" % station_id) != null else 1)
	return {"ok": true, "new": true}


func _set_generator(on: bool) -> Dictionary:
	if on:
		if not power.generator_ready:   # stopped: it has to be started by hand at the generator first
			return {"ok": false, "reason": "generator_stopped"}
		if power.generator_on:
			return {"ok": true}
		power.generator_on = true
		power.generator_warm = 0.0   # it comes up to load over GENERATOR_WARM seconds
		emitted.emit("generator_on")
	else:
		power.generator_on = false
		power.generator_ready = false   # switched off at the panel, it stops: a hand start is needed to run it again
		power.generator_warm = 0.0
		emitted.emit("generator_off")
	return {"ok": true}


## The operator starts the generator by hand, at the machine (a pull/press on it): now it runs and
## can be switched on at the panel. It does not feed the bus until the panel switch and the warm-up.
func start_generator_by_hand() -> Dictionary:
	if power.generator_ready:
		return {"ok": true}
	power.generator_ready = true
	emitted.emit("generator_started")
	return {"ok": true}


# ---------------------------------------------------------------- chapter 3 systems

## Teo talks on 151.10: heard only by a radio that is on and locked onto him (the station tells the
## Simulation what it is tuned to with the "radio.tune" intent).
func teo_say(key: String) -> void:
	line_requested.emit(key, hears_teo())


func hears_teo() -> bool:
	return can_talk() and str(world.flag("radio.tuned")) == "teo"


func _answer_group() -> Dictionary:
	if not world.is_flag("teo.calling") or world.is_flag("teo.contacted"):
		return {"ok": false, "reason": "no_call"}
	if not hears_teo():
		return {"ok": false, "reason": "radio_off"}
	run_effects(_mission.get("teo_answer", []))
	return {"ok": true}


## Teo weighs a plan for his group (CHAPTER_03 §2.3), like Hellem weighed routes: some plans he
## takes on its face, others only with the right evidence; a true but weak argument gets a reply.
## evidence: a discovered signal id, "trust", or "".
func _propose_group(plan: String, evidence: String) -> Dictionary:
	if not world.is_flag("teo.contacted"):
		return {"ok": false, "reason": "not_listening"}
	if not hears_teo():
		return {"ok": false, "reason": "radio_off"}
	if not group.is_at_start():
		return {"ok": false, "reason": "already_moving"}
	if not _group_persuasion.has(plan):
		return {"ok": false, "reason": "unknown_plan"}
	if evidence != "" and evidence != "trust" and not signals.is_discovered(evidence):
		return {"ok": false, "reason": "evidence_unknown"}
	var rule: Dictionary = _group_persuasion[plan]
	if rule.has("requires") and not Condition.evaluate(rule["requires"], self):
		teo_say(str(rule.get("not_ready_line", "")))
		return {"ok": true, "accepted": false, "line": str(rule.get("not_ready_line", ""))}
	var accepted := false
	var line := ""
	if bool(rule.get("always", false)):
		accepted = true
	elif evidence == "trust":
		line = str(rule.get("trust_line", ""))
	elif evidence != "" and (rule.get("evidence", []) as Array).has(evidence):
		accepted = true
	elif evidence != "" and (rule.get("counters", {}) as Dictionary).has(evidence):
		line = str(rule["counters"][evidence])
	else:
		line = str(rule.get("refuse_line", ""))
	if accepted:
		line = str(rule.get("accept_line", ""))
	if line != "":
		teo_say(line)
	if accepted:
		run_effects(rule.get("on_accept", []))
	return {"ok": true, "accepted": accepted, "line": line}


## "How's the street?": Teo answers from what he can see; the first matching rule speaks.
func _ask_group() -> Dictionary:
	if not world.is_flag("teo.contacted"):
		return {"ok": false, "reason": "not_listening"}
	if not hears_teo():
		return {"ok": false, "reason": "radio_off"}
	for rule in _mission.get("teo_ask", []):
		if Condition.evaluate(rule.get("when", {}), self):
			teo_say(str(rule["line"]))
			run_effects(rule.get("do", []))
			return {"ok": true, "line": str(rule["line"])}
	return {"ok": true, "line": ""}


## Checking the montage costs time (rewinding and comparing tapes); a montage that holds proves
## the deductions whose clips it contains. A call that starts while the tapes run is told with the
## result ("call": who), as the radio keeps ringing: the two minutes pass in a moment, and the
## call's first words went by unheard (playtest 15/10: Teo called at 02:26, mid-check).
func _check_timeline(thread: String) -> Dictionary:
	if not timeline.has_thread(thread):
		return {"ok": false, "reason": "unknown_thread"}
	var ringing := _calls_ringing()
	advance(timeline.check_seconds(thread))
	if ended:
		return {"ok": false, "reason": "ended"}
	var result := timeline.check(thread)
	var fresh: Array[String] = []
	for id in result["deductions"]:
		if signals.discover(str(id), clock.time_s):
			fresh.append(str(id))
	world.set_flag("timeline.%s.ok" % thread, result["ok"])
	var call := ""
	for who in _calls_ringing():
		if not ringing.has(who):
			call = who
	return {"ok": true, "holds": result["ok"], "errors": result["errors"], "deductions": fresh, "call": call}


## Who is calling the station and not yet answered ("mara", "teo").
func _calls_ringing() -> Array[String]:
	var out: Array[String] = []
	for who in ["mara", "teo"]:
		if world.is_flag("%s.calling" % who) and not world.is_flag("%s.contacted" % who):
			out.append(who)
	return out


## The time a clip's stamp shows: its own stamp when the data gives one (a frame that arrived with
## a stamp of its own), otherwise when it was recorded.
func clip_stamp(id: String) -> float:
	var def := signals.definition(id)
	if def.has("stamp"):
		return MissionClock.parse(str(def["stamp"]))
	return signals.discovered_at(id)


## Which clip a camera is showing right now ("" = no picture). mission.json "feeds":
## {cam: {"live": id, "other": [ids], "period": s, "requires": cond, "steady_when": cond}}: the feed
## jumps between the live street and a frame of the other version, one period each.
func feed_frame(cam: String) -> String:
	var def: Dictionary = (_mission.get("feeds", {}) as Dictionary).get(cam, {})
	if def.is_empty() or not Condition.evaluate(def.get("requires", {}), self):
		return ""
	var live := str(def.get("live", ""))
	var other: Array = def.get("other", [])
	if other.is_empty() or Condition.evaluate(def.get("steady_when", {"any": []}), self):
		return live
	var phase := int(floor(clock.time_s / float(def.get("period", 24.0))))
	if phase % 2 == 0:
		return live
	return str(other[(phase / 2) % other.size()])


func _on_group_event(ev: Dictionary) -> void:
	match str(ev["type"]):
		"waiting":
			var seg: Dictionary = ev["segment"]
			if seg.has("wait_line"):
				teo_say(str(seg["wait_line"]))
		"segment_started":
			var seg: Dictionary = ev["segment"]
			if seg.has("start_line"):
				teo_say(str(seg["start_line"]))
			run_effects(seg.get("on_start", []))
		"segment_mid":
			teo_say(str(ev["segment"]["mid_line"]))
		"hazard":
			run_effects(ev["do"])
		"arrived":
			run_effects(group.route(str(ev["route"])).get("on_arrive", []))
			emitted.emit("group_arrived")


# ---------------------------------------------------------------- chapter 4 systems

func _robot_at(p: Vector2) -> Dictionary:
	robot_pos = p
	robot_in_k = knet.contains(p)
	if not robot_in_k:
		return {"ok": true, "in_k": false}
	k_explored[int(knet.project(p)["edge"])] = true
	var events: Dictionary = _k.get("node_events", {})
	for id in events:   # the first time the robot reaches a place, it records what is there
		var key := "k.node.%s" % id
		if not world.is_flag(key) and knet.nodes.has(id) and p.distance_to(knet.nodes[id]) <= float(_k.get("node_radius", 2.5)):
			world.set_flag(key, true)
			run_effects(events[id])
	return {"ok": true, "in_k": true}


## Where the gallery's base relay is, and how good it is: Sala K's rack, or the antenna Hellem
## lowered down the K-49 shaft.
func k_base() -> Dictionary:
	var spec: Dictionary = _k.get("antenna", {}) if world.is_flag("k.antenna") else _k.get("base", {})
	var q := float(spec.get("q", 0.0))
	if not world.is_flag("k.antenna") and world.is_flag("k.cut") and spec.has("q_if_cut"):
		q = float(spec["q_if_cut"])   # its fuse pulled on night 2: Sala K's rack no longer relays
	return {"pos": knet.nodes.get(str(spec.get("node", "")), Vector2.ZERO), "q": q}


## The robot's link while it is in the gallery (−1 outside it: the station's own radio covers the
## service tunnel and Sala K).
func k_signal() -> float:
	if not robot_in_k or eco_active:
		return -1.0 if not robot_in_k else 0.0
	var base := k_base()
	return knet.signal_at(robot_pos, base["pos"], float(base["q"]), repeaters)


## Each repeater's working quality (−1 = cut off), for the robot console's map.
func repeater_qualities() -> Array[float]:
	var base := k_base()
	return knet.relay_qualities(base["pos"], float(base["q"]), repeaters)


func _drop_repeater() -> Dictionary:
	if not robot_in_k or repeaters_left <= 0:
		return {"ok": false, "reason": "cannot_drop"}
	for r in repeaters:
		if r.distance_to(robot_pos) < 2.0:
			return {"ok": false, "reason": "too_close"}
	repeaters.append(knet.point_of(knet.project(robot_pos)))
	repeaters_left -= 1
	emitted.emit("repeater_dropped")
	return {"ok": true}


func _pick_repeater() -> Dictionary:
	for i in repeaters.size():
		if repeaters[i].distance_to(robot_pos) < 2.0:
			repeaters.remove_at(i)
			repeaters_left += 1
			emitted.emit("repeater_picked")
			return {"ok": true}
	return {"ok": false, "reason": "none_near"}


## The K cells recharge a robot plugged into them; the lab's video plays and reaches the station
## only while the link holds (k_network "video": {"seconds", "needs", "min_signal"}).
func _update_k(dt: float) -> void:
	if knet.is_empty():
		return
	if world.is_flag("robot.on_cells"):
		var cells: Dictionary = _k.get("cells", {})
		var at: Vector2 = knet.nodes.get(str(cells.get("node", "")), Vector2(INF, INF))
		if robot_pos.distance_to(at) <= float(cells.get("radius", 3.0)) and not robot.is_dead():
			robot.battery = minf(100.0, robot.battery + float(cells.get("rate", 0.5)) * dt)
		else:
			world.set_flag("robot.on_cells", false)
	if world.is_flag("lab.playing"):
		var video: Dictionary = _k.get("video", {})
		var left := _num_flag("lab.play_left") - dt
		world.set_flag("lab.play_left", left)
		if k_signal() >= float(video.get("min_signal", 0.35)):
			world.set_flag("lab.received", _num_flag("lab.received") + dt)
		if _num_flag("lab.received") >= float(video.get("needs", 90.0)) and not world.is_flag("lab.transmitted"):
			world.set_flag("lab.transmitted", true)
			run_effects(video.get("on_received", []))
		if left <= 0.0:
			world.set_flag("lab.playing", false)
			if not world.is_flag("lab.transmitted"):
				world.set_flag("lab.received", 0.0)   # a broken copy is no copy: play it again
			emitted.emit("lab_video_end")


# ---------------------------------------------------------------- chapter 5 systems

## Answering one of the ENSAIO's claims with a piece of evidence (CHAPTER_05 §2.1). mission.json
## "debate": {"hold_start": n, "claims": {id: {"accept": [ids], "burn": [ids], "accept_line",
## "burn_line", "dodge_line", "on_won": [effects]}}}. A claim is open once the ENSAIO has made it
## (flag "claim.<id>" = "open"); the right evidence wins it and lowers its hold by one; evidence that
## came through line K is burned (it can rewrite whatever passed through it).
func _counter(claim: String, evidence: String) -> Dictionary:
	var claims: Dictionary = (_mission.get("debate", {}) as Dictionary).get("claims", {})
	if not claims.has(claim) or str(world.flag("claim.%s" % claim)) != "open":
		return {"ok": false, "reason": "no_claim"}
	if not signals.is_discovered(evidence) or world.is_flag("burned.%s" % evidence):
		return {"ok": false, "reason": "evidence_unknown"}
	var rule: Dictionary = claims[claim]
	var debate: Dictionary = _mission.get("debate", {})
	var burns := (rule.get("burn", []) as Array).has(evidence) or (debate.get("burn_all", []) as Array).has(evidence) or _through_k(evidence, debate)
	if (rule.get("accept", []) as Array).has(evidence) and not burns:
		world.set_flag("claim.%s" % claim, "won")
		world.set_flag("ensaio.hold", maxi(0, int(world.flag("ensaio.hold")) - 1))
		run_effects([{"ensaio_say": str(rule.get("accept_line", ""))}])
		run_effects(rule.get("on_won", []))
		emitted.emit("claim_won")
		return {"ok": true, "result": "won"}
	if burns:
		world.set_flag("burned.%s" % evidence, true)
		run_effects([{"ensaio_say": str(rule.get("burn_line", debate.get("burn_line", "")))}])
		return {"ok": true, "result": "burned"}
	# Clean but wrong: it dodges, and gains ground (13/10 audit: guessing cost nothing). The same
	# wrong answer to the same claim is not taken twice.
	if world.is_flag("dodged.%s.%s" % [claim, evidence]):
		return {"ok": false, "reason": "already_tried"}
	world.set_flag("dodged.%s.%s" % [claim, evidence], true)
	if world.is_flag("event.all_cut"):   # (cut off and dying, a wrong answer still costs, but never past 3: the Silence it lost stays lost; R2b, R3: guessing every card cost nothing)
		world.set_flag("ensaio.hold", mini(3, int(world.flag("ensaio.hold")) + int(debate.get("dodge_cost", 1))))
		run_effects([{"ensaio_say": str(rule.get("dodge_line", debate.get("dodge_line", "")))}])
		return {"ok": true, "result": "dodged"}
	world.set_flag("ensaio.hold", mini(int(debate.get("hold_start", 5)), int(world.flag("ensaio.hold")) + int(debate.get("dodge_cost", 1))))
	run_effects([{"ensaio_say": str(rule.get("dodge_line", debate.get("dodge_line", "")))}])
	return {"ok": true, "result": "dodged"}


## Evidence that came in through line K while it is still tied to the station (debate "through_k":
## {signal: condition that makes it clean}): the ENSAIO rewrites it. Checking where each signal came
## from, the game's rule from the first night, decides whether it can be used.
func _through_k(evidence: String, debate: Dictionary) -> bool:
	var rules: Dictionary = debate.get("through_k", {})
	return rules.has(evidence) and not Condition.evaluate(rules[evidence], self)


## The claims the ENSAIO has made and not lost yet.
## The open claims he holds a piece of evidence for (one it accepts, discovered and not burned): only
## those keep the night from settling and the clock from hurrying (R3c review: a claim he had no
## evidence for, after a weak campaign, held the night open: no "wait for the Echo", the clock never
## hurried, half an hour of nothing). Kept as the flag "claims.answerable" for the mission's data.
func _update_claims() -> void:
	if (_mission.get("debate", {}) as Dictionary).is_empty():
		return
	var n := float(answerable_claims().size())   # (a float: as a save's JSON gives it back)
	if world.flag("claims.answerable") == null or float(world.flag("claims.answerable")) != n:
		world.set_flag("claims.answerable", n)


func answerable_claims() -> Array[String]:
	var out: Array[String] = []
	var claims: Dictionary = (_mission.get("debate", {}) as Dictionary).get("claims", {})
	for id in open_claims():
		for ev in (claims[id] as Dictionary).get("accept", []):
			if world.is_flag("burned.%s" % ev):
				continue
			if signals.is_discovered(str(ev)) or _still_findable(str(ev)):
				out.append(id)
				break
	return out


## Tonight's own evidence (F…) not found yet but still there to find: the drawer not opened, the new
## tape not played; Hellem's only while she is in the station (R4 review: a claim answered by the
## drawer did not hold the clock while he walked to it, and the Echo came first).
func _still_findable(id: String) -> bool:
	if not id.begins_with("F") or not signals.is_defined(id) or eco_active:
		return false
	match str(signals.definition(id).get("source", "")):
		"mara":   # (she is here and awake to tell it, and something tonight would still have her tell it,
			# or she already said it in her sleep and it waits: R4/R5, a confession that never came held the night)
			if str(world.flag("mara.held")).contains('"%s"' % id):
				return true
			return world.is_flag("mara.in_station") and mara_condition() != "asleep" and scheduler.can_still_reveal(id)
		"teo":   # (only if Teo lived to call: the group lost on night three never does)
			return str(world.flag("carry.m03")) != "perdidos" and not world.is_flag("teo.contacted")
	return true


func open_claims() -> Array[String]:
	var out: Array[String] = []
	for id in (_mission.get("debate", {}) as Dictionary).get("claims", {}):
		if str(world.flag("claim.%s" % id)) == "open":
			out.append(str(id))
	return out


## Something the operator does with the station itself (cut the cable in the K-49 shaft, put the
## truth on every frequency, speak to the frozen D1 frame). mission.json "acts": {id: {"requires":
## cond, "do": [effects]}}.
func _act(id: String) -> Dictionary:
	if not act_available(id):
		return {"ok": false, "reason": "unavailable"}
	run_effects((_mission.get("acts", {}) as Dictionary)[id].get("do", []))
	return {"ok": true}


func act_available(id: String) -> bool:
	var acts: Dictionary = _mission.get("acts", {})
	if not acts.has(id) or ended:
		return false
	return Condition.evaluate((acts[id] as Dictionary).get("requires", {}), self)


func _operator_focus(console: String) -> Dictionary:
	world.set_flag("operator.console", console)
	var lines: Dictionary = _mission.get("focus_lines", {})
	var key := "focus.%s" % console
	if lines.has(console) and not world.is_flag(key) and Condition.evaluate(_mission.get("focus_when", {}), self):
		world.set_flag(key, true)
		run_effects([{"ensaio_say": str(lines[console])}])
	return {"ok": true}


func _num_flag(id: String) -> float:
	var v: Variant = world.flag(id)
	return float(v) if v is float or v is int else 0.0


## Results carried into the rest of the campaign (MISSION_01 §10).
func campaign_results() -> Dictionary:
	if _mission.has("result_flags"):
		var out := {"outcome": outcome, "trust": world.trust}
		for key in _mission["result_flags"]:
			out[key] = world.flag(str(_mission["result_flags"][key]))
		return out
	return {
		"outcome": outcome,
		"trust": world.trust,
		"recorder": world.is_flag("mara.recorder"),
		"injured": mara.injured,   # (her leg: hurt at the bridge, it stays hurt the nights after: hellem.leg)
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
		"fire": fire.to_dict(),
		"requests": requests.duplicate(true),
		"upkeep": upkeep.to_dict(),
		"mind": mind.to_dict(),
		"signals": signals.to_dict(),
		"mara": mara.to_dict(),
		"robot": robot.to_dict(),
		"scheduler": scheduler.to_dict(),
		"accumulators": acc,
		"outcome": outcome,
		"ended": ended,
		"eco_active": eco_active,
		"end_at": _end_at,
		"meters": meters.duplicate(),
		"task": task.duplicate(),
		"group": group.to_dict(),
		"timeline": timeline.to_dict(),
		"k": {"pos": [robot_pos.x, robot_pos.y], "in_k": robot_in_k, "repeaters": repeaters.map(func(r: Vector2) -> Array: return [r.x, r.y]),
			"left": repeaters_left, "explored": k_explored.keys()},
		"intent_log": intent_log.duplicate(true),
	}


## Restores a state produced by to_dict(). Call setup() with the same mission first.
func from_dict(d: Dictionary) -> void:
	assert(int(d["save_version"]) == SAVE_VERSION, "save version mismatch")
	clock.from_dict(d["clock"])
	world.from_dict(d["world"])
	power.from_dict(d["power"])
	fire.from_dict(d.get("fire", {}))
	upkeep.from_dict(d.get("upkeep", {}))
	requests = (d.get("requests", {}) as Dictionary).duplicate(true)
	mind.from_dict(d.get("mind", {}))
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
	for id in d.get("meters", {}):
		meters[id] = float(d["meters"][id])
	task = (d.get("task", {}) as Dictionary).duplicate()
	if d.has("group"):
		group.from_dict(d["group"])
	timeline.from_dict(d.get("timeline", {}), clip_stamp)
	if d.has("k"):
		var k: Dictionary = d["k"]
		robot_pos = Vector2(float(k["pos"][0]), float(k["pos"][1]))
		robot_in_k = bool(k["in_k"])
		repeaters.clear()
		for r in k["repeaters"]:
			repeaters.append(Vector2(float(r[0]), float(r[1])))
		repeaters_left = int(k["left"])
		k_explored = {}
		for e in k["explored"]:
			k_explored[int(e)] = true
	intent_log.assign(d["intent_log"])
