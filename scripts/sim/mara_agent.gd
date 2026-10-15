class_name MaraAgent
extends RefCounted
## Mara's position along a route and her decisions (MISSION_01 §6). She waits at a segment
## until its requirement holds, walks it in game time, and reports hazards and arrival as events
## for the Simulation to resolve. Trust lives in WorldState; persuasion rules come from data.

const IDLE := "idle"            # at the east bridgehead, no route
const EN_ROUTE := "en_route"
const ARRIVED := "arrived"
const LOST := "lost"

var state: String = IDLE
var route_id: String = ""
var segment_index: int = 0
var segment_elapsed: float = 0.0
var injured: bool = false
var _hazard_done: bool = false
var _segment_started: bool = false
var _wait_reported: bool = false
var _mid_done: bool = false
var _routes: Dictionary = {}
## Where an idle walker waits: Hellem at the bridgehead is out in the open (chapter 1); Teo's group
## waits in the hospital basement (chapter 3).
var idle_outdoor: bool = true


func setup(routes: Dictionary) -> void:
	_routes = routes


func has_route(id: String) -> bool:
	return _routes.has(id)


func has_routes() -> bool:
	return not _routes.is_empty()


func route(id: String) -> Dictionary:
	return _routes.get(id, {})


func route_outcome(id: String) -> String:
	return str(_routes[id].get("outcome", ""))


func start_route(id: String) -> void:
	route_id = id
	segment_index = 0
	segment_elapsed = 0.0
	_hazard_done = false
	_segment_started = false
	_wait_reported = false
	_mid_done = false
	state = EN_ROUTE


## Back to standing at the bridgehead with no route (she was talked out of the one she waited on).
func cancel() -> void:
	state = IDLE
	route_id = ""
	segment_index = 0
	segment_elapsed = 0.0
	_segment_started = false
	_wait_reported = false
	_mid_done = false


func current_segment() -> Dictionary:
	if state != EN_ROUTE:
		return {}
	var segments: Array = _routes[route_id]["segments"]
	return segments[segment_index] if segment_index < segments.size() else {}


## Outdoors (exposed to the Eco) unless she is inside a sheltered segment or has arrived.
func is_outdoor() -> bool:
	if state == ARRIVED:
		return false
	if state == LOST:
		return true
	if state == IDLE:
		return idle_outdoor
	return bool(current_segment().get("outdoor", true))


## Still at the east bridgehead: no route yet, or blocked at the first segment of one (a locked
## gate, the flooded stairs). She can still be talked into another route, and her patience runs.
func is_at_start() -> bool:
	return state == IDLE or (state == EN_ROUTE and segment_index == 0 and is_waiting())


func is_waiting() -> bool:
	return state == EN_ROUTE and segment_elapsed <= 0.0 and not _segment_started


## Minutes left on the current route, assuming every requirement is met right away.
## A whole route from its start, as it would take tonight (detours included: extra_minutes unless
## their condition holds).
func route_minutes(id: String, sim: Simulation) -> float:
	var total := 0.0
	for seg in (_routes.get(id, {}) as Dictionary).get("segments", []):
		total += _segment_minutes(seg, sim)
	return total


func minutes_left(sim: Simulation) -> float:
	if state != EN_ROUTE:
		return 0.0
	var segments: Array = _routes[route_id]["segments"]
	var total := -segment_elapsed / 60.0
	for i in range(segment_index, segments.size()):
		total += _segment_minutes(segments[i], sim)
	return maxf(total, 0.0)


## Advances along the route. Returns events:
## {type: "waiting"|"segment_started"|"segment_mid"|"hazard"|"arrived", ...}. "waiting" fires once per segment,
## the first time its requirement blocks her.
func update(dt: float, sim: Simulation) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var budget := dt
	while state == EN_ROUTE and budget > 0.0:
		var seg := current_segment()
		if not _segment_started:
			if not Condition.evaluate(seg.get("requires", {}), sim):
				if not _wait_reported:
					_wait_reported = true
					events.append({"type": "waiting", "segment": seg})
				break
			_wait_reported = false
			_segment_started = true
			events.append({"type": "segment_started", "segment": seg})
		if seg.has("progress_when") and not Condition.evaluate(seg["progress_when"], sim):
			break
		var length := _segment_minutes(seg, sim) * 60.0
		var step := clampf(length - segment_elapsed, 0.0, budget)
		segment_elapsed += step
		budget -= step
		if seg.has("mid_line") and not _mid_done and segment_elapsed >= length * 0.5:
			_mid_done = true
			events.append({"type": "segment_mid", "segment": seg})
		if seg.has("hazard") and not _hazard_done and segment_elapsed >= length * float(seg["hazard"].get("at", 0.5)):
			_hazard_done = true
			if Condition.evaluate(seg["hazard"].get("when", {}), sim):
				events.append({"type": "hazard", "segment": seg, "do": seg["hazard"]["do"]})
				return events   # the hazard's effects usually reroute her
		if segment_elapsed >= length - 0.0001:
			segment_index += 1
			segment_elapsed = 0.0
			_segment_started = false
			_hazard_done = false
			_mid_done = false
			if segment_index >= (_routes[route_id]["segments"] as Array).size():
				state = ARRIVED
				events.append({"type": "arrived", "route": route_id})
	return events


## Game seconds until her walk next reaches something that happens on it (the segment's mid line,
## its hazard, its end, where the next segment's line or requirement comes); INF when she is not
## walking, or stands waiting on a requirement (whatever lifts it is not on the clock). The clock's
## hurry (ClockPacer) eases down so this lands at the clock's own pace.
func seconds_to_next_mark(sim: Simulation) -> float:
	if state != EN_ROUTE or not _segment_started:
		return INF
	var seg := current_segment()
	var length := _segment_minutes(seg, sim) * 60.0
	var marks: Array[float] = [length]
	if seg.has("mid_line") and not _mid_done:
		marks.append(length * 0.5)
	if seg.has("hazard") and not _hazard_done:
		marks.append(length * float(seg["hazard"].get("at", 0.5)))
	var best := INF
	for mark in marks:
		if mark >= segment_elapsed:
			best = minf(best, mark - segment_elapsed)
	return best


func _segment_minutes(seg: Dictionary, sim: Simulation) -> float:
	var minutes := float(seg.get("minutes", 0.0))
	if seg.has("extra_minutes") and not Condition.evaluate(seg.get("extra_unless", {}), sim):
		minutes += float(seg["extra_minutes"])
	return minutes


func to_dict() -> Dictionary:
	return {"state": state, "route_id": route_id, "segment_index": segment_index,
		"segment_elapsed": segment_elapsed, "injured": injured, "hazard_done": _hazard_done,
		"segment_started": _segment_started, "wait_reported": _wait_reported, "mid_done": _mid_done}


func from_dict(d: Dictionary) -> void:
	state = str(d["state"])
	route_id = str(d["route_id"])
	segment_index = int(d["segment_index"])
	segment_elapsed = float(d["segment_elapsed"])
	injured = bool(d["injured"])
	_hazard_done = bool(d["hazard_done"])
	_segment_started = bool(d["segment_started"])
	_wait_reported = bool(d.get("wait_reported", false))
	_mid_done = bool(d.get("mid_done", false))
