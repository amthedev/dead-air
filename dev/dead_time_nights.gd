extends RefCounted
## The nights played for dead time (dev/dead_time.gd, tests/scenarios/test_dead_time.gd): each a
## winning intent sequence from tests/scenarios/, run at 60 real frames a second. A step waits for
## its clock time ("at") or its condition ("ready"), then the player does it; a step may run the
## clock itself (driving the robot), and that time counts as play, never as dead time.

const NIGHTS := ["m01", "m02", "m03", "m04", "m05"]
enum { BEFORE_NO_T, BEFORE_HOLD_T, AFTER }
const MODE_NAMES := ["before_no_t", "before_hold_t", "after"]
const DT := 1.0 / 60.0
## Real seconds a line holds the screen (the subtitles give 3-12 s by its length; voiced, longer).
const LINE_S := 5.0
## The clock as it ran before ClockPacer (scripts/autoload/sim.gd).
const WAIT_SPEEDUP := 12.0
const SKIP_SPEEDUP := 45.0
const TRAVEL_SPEEDUP := 4.0
const ECO_GRACE := 12.0
const ROBOT_SPEED := 1.4   # metres per real second (RobotBody.SPEED)


## One night in one mode:
##   dead       real seconds while the night was idle (nothing left before its next beat) and no line
##              was on screen, before the Eco;
##   longest    the longest of those without a beat;
##   after_eco  real seconds from the Eco to the end;
##   real       the whole night;
##   hurried_beats  timed events that happened in a frame run at 2x or more ("before" counts the
##              walks' 4x and chapter 1's skip; "after" must have none in dead time);
##   hurried_ids    which, and at what pace;
##   jumped     of those, the ones passed by more than one Simulation step in that frame.
## `campaign` / `plan`: another week behind night five, another way through the night (empty: the
## full campaign and plan_for's winning intents).
static func run(night: String, mode: int, campaign: Dictionary = {}, custom_plan: Array = []) -> Dictionary:
	var sim := Simulation.create(night)
	if night == "m05" and not campaign.is_empty():
		sim.apply_carry(campaign.get("m04", {}))
		sim.apply_carry_all(campaign)
	elif night == "m05":   # the last night weighs a whole campaign (tests/scenarios/test_m05_dead_air.gd FULL)
		var full := {
			"m01": {"outcome": "travessia", "trust": 70, "recorder": true},
			"m02": {"outcome": "isolado", "trust": 70, "teo_heard": 3, "tape_k": true},
			"m03": {"outcome": "aurora", "trust": 72, "drawer_214": true, "montage": true},
			"m04": {"outcome": "fita", "trust": 75, "robot_lost": false, "hellem_left": false, "confessed": true, "video": false, "tape_home": true, "scar": true},
		}
		sim.apply_carry(full["m04"])
		sim.apply_carry_all(full)
	var plan: Array = custom_plan if not custom_plan.is_empty() else plan_for(night)
	var pacer := ClockPacer.new()
	pacer.watch(sim)
	var state := {"hold": 0.0, "beat": false}
	sim.line_requested.connect(func(_k: String, _h: bool) -> void:
		state["hold"] = float(state["hold"]) + LINE_S
		state["beat"] = true)
	sim.emitted.connect(func(_e: String) -> void: state["beat"] = true)
	sim.signals.signal_discovered.connect(func(_id: String) -> void: state["beat"] = true)
	var r := {"dead": 0.0, "longest": 0.0, "after_eco": 0.0, "real": 0.0, "outcome": "", "hurried_beats": 0, "jumped": 0, "hurried_ids": []}
	var step := 0
	var since_beat := 0.0
	var since_arrival := 0.0
	var since_eco := 0.0
	var timed := _timed_events(night)
	while not sim.ended and float(r["real"]) < 20000.0:
		while step < plan.size() and _ready(plan[step], sim):
			var t0 := sim.clock.time_s
			(plan[step]["do"] as Callable).call(sim)
			r["real"] = float(r["real"]) + (sim.clock.time_s - t0) / sim.clock.scale
			pacer.beat()
			step += 1
		var presenting := float(state["hold"]) > 0.0
		var idle := ClockPacer.idle(sim)
		# The clock before ClockPacer: walks, chapter 1's skip once she is safe, the after-Eco hurry.
		var walking := (sim.mara.state == MaraAgent.EN_ROUTE and not sim.mara.is_waiting() and not sim.eco_active) \
			or (sim.group.state == MaraAgent.EN_ROUTE and not sim.group.is_waiting() and not sim.eco_active)
		if sim.eco_active or not sim.mara.has_routes() or sim.mara.state != MaraAgent.ARRIVED or sim.world.is_flag("mara.in_station"):
			since_arrival = 0.0
		else:
			since_arrival += DT
		var skip := since_arrival >= 10.0
		since_eco = since_eco + DT if sim.eco_active and not bool(sim.mission_data().get("resolve_at_end", false)) else 0.0
		var pace := TRAVEL_SPEEDUP if walking else 1.0
		if since_eco >= ECO_GRACE:
			pace = maxf(pace, WAIT_SPEEDUP)
		if mode == AFTER:
			pacer.update(DT, sim, presenting)
			if skip and not presenting and not idle:
				pace = SKIP_SPEEDUP
			pace = maxf(pace, pacer.pace)
		else:
			if skip:
				pace = SKIP_SPEEDUP
			if mode == BEFORE_HOLD_T and idle and not presenting:
				pace = maxf(pace, WAIT_SPEEDUP)
		if _live(sim):
			pace = 1.0
		if idle and not sim.eco_active and not presenting:   # a line on screen is not dead time
			r["dead"] = float(r["dead"]) + DT
			since_beat += DT
			r["longest"] = maxf(float(r["longest"]), since_beat)
		else:
			since_beat = 0.0
		if sim.eco_active:
			r["after_eco"] = float(r["after_eco"]) + DT
		state["beat"] = false
		var from_t := sim.clock.time_s
		var frame_dt := DT * sim.clock.scale * pace
		if mode == AFTER:
			pacer.advance(sim, frame_dt)
		else:
			sim.advance(frame_dt)
		# The night's own crises (data: events "crisis_*") come whatever the plan does: the player
		# answers them as anyone would, the extinguisher on the fire, a can, the filter cleaned.
		var crisis := sim.fire.burning() or sim.upkeep.fuel < Upkeep.LOW or sim.upkeep.filter < Upkeep.FILTER_WARN
		if sim.fire.burning():
			sim.apply({"type": "fire.spray", "dt": PanelFire.SPRAY_TO_OUT + 0.5})
		if sim.upkeep.fuel < Upkeep.LOW:
			sim.apply({"type": "upkeep.refuel"})
		if sim.upkeep.filter < Upkeep.FILTER_WARN:
			sim.apply({"type": "upkeep.clean"})
		if crisis:   # (running to the panel with the extinguisher is not dead time)
			state["beat"] = true
		for ev in timed:   # a timed event that happened this frame: did it come at the clock's own pace?
			var at := float(ev[0])
			if at > from_t and at <= sim.clock.time_s and sim.world.is_flag("event.%s" % ev[1]):
				if pace >= ClockPacer.SHOWN:
					r["hurried_beats"] = int(r["hurried_beats"]) + 1
					(r["hurried_ids"] as Array).append("%s@%.0fx" % [ev[1], pace])
					if sim.clock.time_s - at > Simulation.MAX_SUBSTEP + 0.001:
						r["jumped"] = int(r["jumped"]) + 1
		if bool(state["beat"]):
			since_beat = 0.0
		state["hold"] = maxf(0.0, float(state["hold"]) - DT)
		r["real"] = float(r["real"]) + DT
	r["outcome"] = sim.outcome
	return r


static func _ready(s: Dictionary, sim: Simulation) -> bool:
	if s.has("at") and sim.clock.time_s < MissionClock.parse(str(s["at"])):
		return false
	if s.has("ready") and not bool((s["ready"] as Callable).call(sim)):
		return false
	return true


static func _live(sim: Simulation) -> bool:
	var when: Variant = sim.mission_data().get("live_when")
	return when is Dictionary and Condition.evaluate(when, sim)


## [clock time, id] of a night's timed events (events.json "at").
static func _timed_events(night: String) -> Array:
	var out: Array = []
	for ev in MissionData.load_mission(night).events["events"]:
		if (ev as Dictionary).has("at"):
			out.append([MissionClock.parse(str(ev["at"])), str(ev["id"])])
	return out


static func _do(sim: Simulation, intent: Dictionary) -> void:
	var r := sim.apply(intent)
	if not bool(r.get("ok", false)):
		print("dead_time %s: %s refused (%s)" % [sim.mission_id, intent, r])


static func _intents(list: Array) -> Callable:
	return func(sim: Simulation) -> void:
		for intent in list:
			_do(sim, intent)


static func plan_for(night: String) -> Array:
	match night:
		"m01":   # tests/scenarios/test_m01_routes.gd test_long_route_guided_over_the_overpass
			return [
				{"at": "03:02:30", "do": _intents([{"type": "radio.answer"}])},
				{"at": "03:06:30", "do": _intents([{"type": "signal.observe", "id": "S03"}, {"type": "signal.observe", "id": "S01"},
					{"type": "signal.inspect", "id": "S01"}, {"type": "radio.contest", "evidence": "S03"}])},
				{"at": "03:08", "do": _intents([{"type": "signal.observe", "id": "S07"}, {"type": "radio.propose", "route": "long", "evidence": "S07"},
					{"type": "signal.read", "id": "S07"}, {"type": "radio.tell_overpass"}])},
				{"ready": func(sim: Simulation) -> bool: return sim.mara.current_segment().get("id", "") == "elevator_wait" and sim.mara.is_waiting(),
					"do": _intents([{"type": "power.switch", "load": "cam01", "on": false}, {"type": "power.switch", "load": "elevator", "on": true}])},
			]
		"m02":   # test_m02_ghost_power.gd test_ending_isolated, and Teo heard on each broadcast
			return [
				{"at": "01:40", "do": _intents([{"type": "power.k_tie", "on": false}])},
				{"at": "02:00:20", "do": _intents([{"type": "radio.tune", "station": "teo"}, {"type": "radio.listen", "station": "teo"}])},
				{"at": "02:40:20", "do": _intents([{"type": "radio.listen", "station": "teo"}])},
				{"at": "03:20:20", "do": _intents([{"type": "radio.listen", "station": "teo"}])},
			]
		"m03":   # test_m03_impossible_city.gd test_viaduct_with_the_gate_opened_from_the_station
			return [
				{"at": "02:26:20", "do": _intents([{"type": "radio.tune", "station": "teo"}, {"type": "group.answer"}])},
				{"at": "02:45", "do": func(sim: Simulation) -> void:
					for id in ["R2", "R3", "R4"]:
						_do(sim, {"type": "signal.observe", "id": id})
					var tonight: Array = []
					for id in sim.timeline.arrangement["aurora"]["tonight"]:
						if not ["R2", "R3", "R4", "R5"].has(id):
							tonight.append(id)
					var other: Array = []
					for id in ["R2", "R3", "R4", "R5"]:
						if sim.signals.is_discovered(id):
							other.append(id)
					_do(sim, {"type": "timeline.arrange", "thread": "aurora", "tonight": tonight, "other": other})
					_do(sim, {"type": "timeline.check", "thread": "aurora"})
					_do(sim, {"type": "group.propose", "plan": "viaduto", "evidence": "T1"})},
				{"at": "03:10", "do": _intents([{"type": "power.switch", "load": "gate_patio", "on": true}])},
			]
		"m04":   # test_m04_out_of_reach.gd test_bringing_the_master_tape_home
			return [
				{"at": "02:52", "do": func(sim: Simulation) -> void:
					var n: Dictionary = sim.knet.nodes
					_drive(sim, [Vector2(0, -1.5), Vector2(0, -12), Vector2(-8.4, -12), n["SK"], n["N0"]])
					for id in ["N1", "N3", "N7"]:
						_drive(sim, [n[id]])
						_do(sim, {"type": "robot.drop_repeater"})
					_drive(sim, [n["N7"], n["N8"], n["LAB"]])
					_do(sim, {"type": "robot.interact", "target": "lab_tape"})
					_drive(sim, [n["N8"], n["N7"], n["N6"], n["N3"], n["N1"], n["N0"], n["SK"], Vector2(-8.4, -12), Vector2(0, -12), Vector2(0, -1.5)], false)
					_do(sim, {"type": "robot.state", "docked": true})},
				{"ready": func(sim: Simulation) -> bool: return sim.world.is_flag("lab.tape_home"),
					"do": _intents([{"type": "power.switch", "load": "cam01", "on": false}, {"type": "power.switch", "load": "tape_deck", "on": true},
						{"type": "tape.play", "tape": "lab_master"}])},
			]
		"m05":   # test_m05_dead_air.gd test_silence_cuts_line_k_everywhere, each claim answered half a minute after it is made
			return [
				{"at": "02:50:30", "do": _intents([{"type": "debate.counter", "claim": "E1", "evidence": "C1"}])},
				{"at": "03:00", "do": _intents([{"type": "power.k_tie", "on": false}, {"type": "act", "id": "cut_riser"},
					{"type": "robot.interact", "target": "lab_breaker"}])},
				{"ready": func(sim: Simulation) -> bool: return not sim.power.breaker_ok and sim.power.lockout_left <= 0.0,
					"do": _intents([{"type": "power.reset_breaker"}])},
				{"at": "03:01", "do": _intents([{"type": "radio.tune", "station": "teo"}, {"type": "group.answer"}])},
				{"at": "03:05:30", "do": _intents([{"type": "debate.counter", "claim": "E2", "evidence": "C5"}])},
				{"at": "03:20:30", "do": _intents([{"type": "debate.counter", "claim": "E3", "evidence": "C3"}])},
				{"at": "03:35:30", "do": _intents([{"type": "debate.counter", "claim": "E4", "evidence": "C6"}])},
				{"at": "03:50:30", "do": _intents([{"type": "debate.counter", "claim": "E5", "evidence": "C2"}])},
			]
	return []


## Drives the robot through the points a metre at a time, at its real speed (as the m04 scenarios do).
static func _drive(sim: Simulation, points: Array, light: bool = true) -> void:
	_do(sim, {"type": "robot.state", "moving": true, "light": light, "docked": false})
	var at: Vector2 = sim.robot_pos if sim.robot_pos.x < 1e5 else points[0]
	for target in points:
		var to: Vector2 = target
		while at.distance_to(to) > 0.01:
			at = at.move_toward(to, 1.0)
			_do(sim, {"type": "robot.at", "x": at.x, "z": at.y})
			sim.advance(sim.clock.scale / ROBOT_SPEED)
	_do(sim, {"type": "robot.state", "moving": false})
