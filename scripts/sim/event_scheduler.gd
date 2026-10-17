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


## Events due in (from_t, to_t] whose conditions hold, in data order. Marks them fired. One where
## Hellem speaks waits while she is asleep in the station (R2b: she confessed in her sleep), then
## comes as soon as she wakes, its time past.
func collect(from_t: float, to_t: float, sim: Simulation) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	var asleep := sim.world.is_flag("mara.in_station") and sim.mara_condition() == "asleep"
	for ev in _events:
		var id := str(ev["id"])
		if _fired.has(id):
			continue
		if ev.has("_at_s"):
			var at := float(ev["_at_s"])
			var early := ev.has("early") and to_t < at and Condition.evaluate(ev["early"], sim)
			var late := bool(ev.get("_waiting", false)) and at <= to_t
			if (early or late or (at > from_t and at <= to_t)) and asleep and _she_speaks(ev):
				ev["_waiting"] = true
				continue
			if early or late or (at > from_t and at <= to_t):
				_fired[id] = true
				if Condition.evaluate(ev.get("when", {}), sim):
					due.append(ev)
					sim.world.set_flag("event.%s" % id, true)
		elif Condition.evaluate(ev.get("when", {}), sim):
			if asleep and _she_speaks(ev):
				continue
			_fired[id] = true
			due.append(ev)
			sim.world.set_flag("event.%s" % id, true)
	return due


static func _she_speaks(ev: Dictionary) -> bool:
	for effect in ev.get("do", []):
		if effect is Dictionary and (effect as Dictionary).has("mara_say"):
			return true
	return false


## The clock time of the next timed event still to come after `now` whose condition holds now (one
## whose condition fails is passed over silently when its time comes); INF when none is left.
func next_at(now: float, sim: Simulation) -> float:
	var best := INF
	for ev in _events:
		if ev.has("_at_s") and not _fired.has(str(ev["id"])) and float(ev["_at_s"]) > now \
				and float(ev["_at_s"]) < best and Condition.evaluate(ev.get("when", {}), sim):
			best = float(ev["_at_s"])
	return best


func has_fired(id: String) -> bool:
	return _fired.has(id)


func to_dict() -> Dictionary:
	var waiting: Array = []
	for ev in _events:
		if bool(ev.get("_waiting", false)) and not _fired.has(str(ev["id"])):
			waiting.append(str(ev["id"]))
	var d := {"fired": _fired.keys()}
	if not waiting.is_empty():
		d["waiting"] = waiting
	return d


func from_dict(d: Dictionary) -> void:
	_fired = {}
	for id in d.get("fired", []):
		_fired[str(id)] = true
	var waiting: Array = d.get("waiting", [])
	for ev in _events:
		ev["_waiting"] = waiting.has(str(ev["id"]))
