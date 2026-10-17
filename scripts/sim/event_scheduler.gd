class_name EventScheduler
extends RefCounted
## Mission events from events.json (TECH_DESIGN §5.3).
##   {"at": "03:24", "when": cond?}  fires once when the clock crosses `at` (skipped if `when` is false then)
##   {"when": cond}                  fires once, the first step `when` holds
##   {"at": "03:24", "early": cond}  as "at", or before it, the first step `early` holds (the player's
##                                   pace: night five's next claim once the last one is answered)
## Firing sets the flag "event.<id>" right away, so later events in the same step already see it.

var _events: Array[Dictionary] = []
var _fired: Dictionary = {}


func setup(data: Dictionary) -> void:
	for e in data["events"]:
		var ev := (e as Dictionary).duplicate(true)
		if ev.has("at"):
			ev["_at_s"] = MissionClock.parse(str(ev["at"]))
		_events.append(ev)


## Events due in (from_t, to_t] whose conditions hold, in data order. Marks them fired. (Hellem's
## lines while she sleeps wait for her to wake in the Simulation, not here: the rest of an event goes
## on; R3 review, holding whole events lost night four's tape.)
func collect(from_t: float, to_t: float, sim: Simulation) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	for ev in _events:
		var id := str(ev["id"])
		if _fired.has(id):
			continue
		if ev.has("_at_s"):
			var at := float(ev["_at_s"])
			var early := ev.has("early") and to_t < at and Condition.evaluate(ev["early"], sim)
			if early or (at > from_t and at <= to_t):
				_fired[id] = true
				if Condition.evaluate(ev.get("when", {}), sim):
					due.append(ev)
					sim.world.set_flag("event.%s" % id, true)
		elif Condition.evaluate(ev.get("when", {}), sim):
			_fired[id] = true
			due.append(ev)
			sim.world.set_flag("event.%s" % id, true)
	return due


## The clock time of the next timed event still to come after `now` whose condition holds now (one
## whose condition fails is passed over silently when its time comes); INF when none is left.
func next_at(now: float, sim: Simulation) -> float:
	var best := INF
	for ev in _events:
		if ev.has("_at_s") and not _fired.has(str(ev["id"])) and float(ev["_at_s"]) > now \
				and float(ev["_at_s"]) < best and Condition.evaluate(ev.get("when", {}), sim):
			best = float(ev["_at_s"])
	return best


## Some event yet to fire would reveal this signal (its effects, through any if/then/else, have
## {"discover": id}): it can still be found tonight.
func can_still_reveal(signal_id: String) -> bool:
	for ev in _events:
		if not _fired.has(str(ev["id"])) and _reveals(ev.get("do", []), signal_id):
			return true
	return false


static func _reveals(effects: Array, signal_id: String) -> bool:
	for e in effects:
		if not (e is Dictionary):
			continue
		var d := e as Dictionary
		if str(d.get("discover", "")) == signal_id:
			return true
		if d.has("if") and (_reveals(d.get("then", []), signal_id) or _reveals(d.get("else", []), signal_id)):
			return true
	return false


func has_fired(id: String) -> bool:
	return _fired.has(id)


func to_dict() -> Dictionary:
	return {"fired": _fired.keys()}


func from_dict(d: Dictionary) -> void:
	_fired = {}
	for id in d.get("fired", []):
		_fired[str(id)] = true
