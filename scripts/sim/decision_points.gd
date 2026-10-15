class_name DecisionPoints
extends RefCounted
## Save points right before the night's big decisions (audit 15/10: "Repeat this night" started the
## whole night again, 36 to 82 real minutes to the Eco, to try one decision another way). When a
## point's moment comes, the station writes the "decision" save slot; the ending card then offers
## "Repeat from the decision" beside "Repeat this night".
##
## Data: data/decision_points.json, per mission, in the night's order:
##   {"m01": [{"id": "route", "objective": "obj.m01.route" | [...], "when": {condition}}, ...]}
## "objective" names the rule of data/hints/<mission>.json that is current (the same keys as the
## optional objective line and the nudges); "when" any condition (Condition). A point needs at least
## one of the two; both must hold. A point's moment is the first frame they hold: the point is taken
## then, once, and not again while they keep holding (they hold for as long as the decision is open).
## Its label on the ending card is "decision.<mission>.<id>" (the moment, in the player's words).

const PATH := "res://data/decision_points.json"

var _points: Array = []
var _rules: Array = []           # data/hints/<mission>.json "objectives"
var _held: Dictionary = {}       # point id -> its condition held at the last check
var _primed: bool = false


static func create(mission_id: String) -> DecisionPoints:
	var d := DecisionPoints.new()
	d._points = (_read(PATH).get(mission_id, []) as Array)
	d._rules = _read("res://data/hints/%s.json" % mission_id).get("objectives", [])
	return d


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func ids() -> Array[String]:
	var out: Array[String] = []
	for p in _points:
		out.append(str((p as Dictionary)["id"]))
	return out


## The point whose moment came since the last check ("" = none). The first check after a night
## starts or a save is loaded only learns what holds (`take_open`: or takes an open one at once),
## so loading in the middle of an open decision does not write over the save just loaded.
func check(sim: Simulation, take_open: bool = false) -> String:
	if sim == null or sim.ended or sim.eco_active:
		return ""
	var text := objective_text(sim)
	var due := ""
	for p in _points:
		var point: Dictionary = p
		var id := str(point["id"])
		var holds := _holds(point, sim, text)
		var was := bool(_held.get(id, false))
		_held[id] = holds
		if holds and not was and due == "" and (_primed or take_open):
			due = id
	_primed = true
	return due


func _holds(point: Dictionary, sim: Simulation, text: String) -> bool:
	if point.has("objective"):
		var wanted: Variant = point["objective"]
		var names: Array = wanted if wanted is Array else [wanted]
		if not names.has(text):
			return false
	if point.has("when") and not Condition.evaluate(point["when"], sim):
		return false
	return point.has("objective") or point.has("when")


## The objective rule's text that holds now (first match, as ObjectiveHint picks it).
func objective_text(sim: Simulation) -> String:
	for rule in _rules:
		if Condition.evaluate((rule as Dictionary).get("when", {}), sim):
			return str(rule["text"])
	return ""


## Problems with the data (empty when sound): every point needs an id, an objective or a condition,
## objectives that exist in the mission's hints, and its ending-card label in both languages.
static func audit(mission_id: String) -> Array[String]:
	var problems: Array[String] = []
	var texts: Array = []
	for rule in _read("res://data/hints/%s.json" % mission_id).get("objectives", []):
		texts.append(str(rule["text"]))
	var seen := {}
	for p in (_read(PATH).get(mission_id, []) as Array):
		var point: Dictionary = p
		var id := str(point.get("id", ""))
		if id == "" or seen.has(id):
			problems.append("%s: a point without an id, or twice: '%s'" % [mission_id, id])
		seen[id] = true
		if not (point.has("objective") or point.has("when")):
			problems.append("%s.%s: no objective and no condition" % [mission_id, id])
		if point.has("objective"):
			var names: Array = point["objective"] if point["objective"] is Array else [point["objective"]]
			for n in names:
				if not texts.has(str(n)):
					problems.append("%s.%s: objective '%s' is not in data/hints/%s.json" % [mission_id, id, n, mission_id])
	return problems
