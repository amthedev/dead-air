class_name Nudges
extends RefCounted
## A hint at the right time, in Hellem's voice (DIVERSAO §4 item 1; Schell: "give hints"). When the
## player makes no progress on the same step for a few real minutes, she says something in character
## that points the way without giving the answer; still stuck a few minutes later, a second, clearer
## line. It is a line like any other (Simulation.line_requested → the radio or the intercom →
## subtitles → the dub), never an instruction on the screen.
##
## Data: data/nudges/<mission>.json, one entry per step that can stall, first match wins:
##   {"id": "doubt", "objective": "obj.m01.route" | [...], "step": "obj.m02.step.recorder",
##    "when": {condition}, "nudges": [{"after_min": 2.5, "line": key}, {"after_min": 5, "line": key}]}
## An entry whose lines were all said steps aside for the next one that matches.
## "objective" names the objective rule of data/hints/<mission>.json that is current (the same keys
## as the optional objective line), "step" that rule's first step not yet ticked, and "when" any
## finer condition (Condition). Every part is optional; an entry needs at least one.
##
## Progress, which starts the minutes again: a signal discovered, a dependency revealed on the Board,
## Hellem's trust going up, any event the Simulation emits (a task done, a claim won, a repeater
## dropped...), the objective changing or one of its steps being ticked, or the step itself changing.
## Never while a call is pending, while the caller says it is not quiet (a line playing; the night is
## paused under a page: then nothing is ticked at all), during a live moment (mission "live_when"),
## once the night is settled or the Eco has begun, or when Hellem cannot speak (asleep in bad air,
## gone, not on the air yet). A nudge given is remembered in the world's flags ("nudge.<line>"), so
## it is saved with the night and never said twice.
## Real time, not the mission clock: the minutes are the player's, whatever the clock's pace.

## Seconds of silence (no line, no call) before she speaks: never on the heels of another line.
const QUIET_HOLD_S := 3.0
## At least this long between two nudges, whatever the data says.
const MIN_GAP_S := 60.0
const FLAG_PREFIX := "nudge."

var _sim: Simulation
var _steps: Array = []
var _rules: Array = []          # data/hints/<mission>.json "objectives"
var _step_id: String = ""
var _objective_sig: String = ""
var _progressed: bool = false
var _idle: float = 0.0
var _quiet_for: float = 0.0
var _since_nudge: float = MIN_GAP_S


## The player's choice (Settings "game/hints"); full when there are no settings (tests, tools).
static func hint_level() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null("Settings") if tree else null
	return int(settings.get_value("game/hints")) if settings else 2


static func path_for(mission_id: String) -> String:
	return "res://data/nudges/%s.json" % mission_id


## The nudges of the Simulation's mission (none when it has no file).
static func create(sim: Simulation) -> Nudges:
	var n := Nudges.new()
	n.setup(sim, _read(path_for(sim.mission_id)), _read("res://data/hints/%s.json" % sim.mission_id))
	return n


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func setup(sim: Simulation, data: Dictionary, hints: Dictionary) -> void:
	_sim = sim
	_steps = data.get("steps", [])
	_rules = hints.get("objectives", [])
	sim.signals.signal_discovered.connect(_on_progress)
	sim.signals.dependencies_revealed.connect(_on_progress)
	sim.emitted.connect(_on_progress)
	sim.world.trust_changed.connect(_on_trust)


func _on_progress(_what: String) -> void:
	_progressed = true


func _on_trust(delta: int) -> void:
	if delta > 0:
		_progressed = true


## Real seconds without progress on the current step.
func idle_seconds() -> float:
	return _idle


func given(line: String) -> bool:
	return _sim.world.is_flag(FLAG_PREFIX + line)


## Called every frame the night runs (not while it is paused) with the real seconds that passed and
## whether nothing is being said. Returns the line it just had Hellem say, or "".
func update(real_dt: float, quiet: bool) -> String:
	if _steps.is_empty() or _sim == null or _sim.ended or _sim.eco_active or _sim.night_settled():
		return ""
	var objective := _objective()
	var step := current_step(objective)
	# Where the player is, spent entries included: a step that just said its last line and stepped
	# aside for the next one is not a change of place (the minutes go on).
	var id := str(_first_match(objective, false).get("id", ""))
	var sig := "%d|%d" % [int(objective["index"]), int(objective["done"])]
	if id != _step_id or sig != _objective_sig or _progressed:
		_step_id = id
		_objective_sig = sig
		_progressed = false
		_idle = 0.0
	_since_nudge += real_dt
	_quiet_for = _quiet_for + real_dt if quiet and not call_pending() else 0.0
	if step.is_empty():
		return ""
	_idle += real_dt
	var line := _due(step)
	if line == "" or _quiet_for < QUIET_HOLD_S or _since_nudge < MIN_GAP_S or _live() or not hellem_can_speak():
		return ""
	_sim.world.set_flag(FLAG_PREFIX + line, true)
	_since_nudge = 0.0
	_quiet_for = 0.0
	_sim.line_requested.emit(line, true)
	return line


## The step's next nudge not given yet, once its minutes have passed ("" otherwise). In order: the
## second never comes before the first.
func _due(step: Dictionary) -> String:
	var level := hint_level()
	var n := 0
	for nudge in step.get("nudges", []):
		n += 1
		if level == 0 or (level == 1 and n > 1):   # (off; subtle: only her first, pointing the way)
			return ""
		var line := str(nudge["line"])
		if given(line):
			continue
		return line if _idle >= float(nudge["after_min"]) * 60.0 else ""
	return ""


## The data entry for where the player is now ({} when none applies): the first that matches and
## still has a nudge to give (one whose lines were all said steps aside for the next).
func current_step(objective: Dictionary = {}) -> Dictionary:
	if objective.is_empty():
		objective = _objective()
	return _first_match(objective, true)


func _first_match(objective: Dictionary, skip_spent: bool) -> Dictionary:
	for step in _steps:
		if _matches(step, objective) and not (skip_spent and _spent(step)):
			return step
	return {}


func _spent(step: Dictionary) -> bool:
	for nudge in step.get("nudges", []):
		if not given(str(nudge["line"])):
			return false
	return true


func _matches(step: Dictionary, objective: Dictionary) -> bool:
	if step.has("objective"):
		var wanted: Variant = step["objective"]
		var names: Array = wanted if wanted is Array else [wanted]
		if not names.has(objective["text"]):
			return false
	if step.has("step") and str(step["step"]) != str(objective["next"]):
		return false
	return not step.has("when") or Condition.evaluate(step["when"], _sim)


## The objective rule that holds now (as ObjectiveHint picks it), how many of its steps are ticked
## and the first one that is not.
func _objective() -> Dictionary:
	for i in _rules.size():
		var rule: Dictionary = _rules[i]
		if Condition.evaluate(rule.get("when", {}), _sim):
			var done := 0
			var next := ""
			for s in rule.get("steps", []):
				if s.has("done") and Condition.evaluate(s["done"], _sim):
					done += 1
				elif next == "":
					next = str(s["text"])
			return {"index": i, "text": str(rule["text"]), "done": done, "next": next}
	return {"index": -1, "text": "", "done": 0, "next": ""}


## Someone is calling and nobody answered: the call lamp speaks first.
func call_pending() -> bool:
	var w := _sim.world
	return (w.is_flag("mara.calling") and not w.is_flag("mara.contacted")) \
		or (w.is_flag("teo.calling") and not w.is_flag("teo.contacted"))


## Hellem is there to say it: in the station and awake, or on the air (chapter 1, after the first
## contact, with the radio working); never once she has left.
func hellem_can_speak() -> bool:
	var w := _sim.world
	if w.is_flag("hellem.left"):
		return false
	if w.is_flag("mara.in_station"):
		return _sim.mara_condition() != "asleep"
	return w.is_flag("mara.contacted") and _sim.mara.state != MaraAgent.LOST and _sim.can_talk()


func _live() -> bool:
	var when: Variant = _sim.mission_data().get("live_when")
	return when is Dictionary and Condition.evaluate(when, _sim)


## Problems with a mission's nudge file (empty when it is sound): its steps must name objectives and
## steps that exist in the mission's hints, use known condition keys, and give lines whose minutes
## grow. Line keys are checked against the translations by the tests.
static func validate(mission_id: String) -> Array[String]:
	var problems: Array[String] = []
	var path := path_for(mission_id)
	if not FileAccess.file_exists(path):
		return problems
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not (data as Dictionary).get("steps") is Array:
		problems.append("%s: needs {\"steps\": [...]}" % path)
		return problems
	var rules: Dictionary = {}   # objective text -> [step texts]
	for rule in _read("res://data/hints/%s.json" % mission_id).get("objectives", []):
		var texts: Array = rules.get(str(rule["text"]), [])
		for s in rule.get("steps", []):
			texts.append(str(s["text"]))
		rules[str(rule["text"])] = texts
	var ids := {}
	for step in data["steps"]:
		var id := str(step.get("id", ""))
		var where := "%s/%s" % [mission_id, id]
		if id == "" or ids.has(id):
			problems.append("%s: every step needs its own id" % where)
		ids[id] = true
		if not (step.has("objective") or step.has("step") or step.has("when")):
			problems.append("%s: no objective, step or condition (it would always apply)" % where)
		var objectives: Array = []
		if step.has("objective"):
			objectives = step["objective"] if step["objective"] is Array else [step["objective"]]
			for o in objectives:
				if not rules.has(str(o)):
					problems.append("%s: objective '%s' is not in data/hints/%s.json" % [where, o, mission_id])
		if step.has("step"):
			var found := false
			for o in (objectives if not objectives.is_empty() else rules.keys()):
				found = found or (rules.get(str(o), []) as Array).has(str(step["step"]))
			if not found:
				problems.append("%s: step '%s' is not a step of its objective" % [where, step["step"]])
		if step.has("when"):
			_check_condition(step["when"], where, problems)
		var nudges: Variant = step.get("nudges")
		if not nudges is Array or (nudges as Array).is_empty():
			problems.append("%s: no nudges" % where)
			continue
		var last := 0.0
		for nudge in nudges:
			if not (nudge is Dictionary and nudge.has("line") and nudge.has("after_min")):
				problems.append("%s: a nudge needs \"line\" and \"after_min\"" % where)
				continue
			if float(nudge["after_min"]) <= last:
				problems.append("%s: '%s' must come later than the nudge before it" % [where, nudge["line"]])
			last = float(nudge["after_min"])
	return problems


static func _check_condition(cond: Variant, where: String, problems: Array[String]) -> void:
	if not cond is Dictionary:
		problems.append("%s: condition is not an object" % where)
		return
	for k in cond:
		if not Condition.known_keys().has(k):
			problems.append("%s: unknown condition key '%s'" % [where, k])
	for k in ["all", "any"]:
		if cond.has(k):
			for sub in cond[k]:
				_check_condition(sub, where, problems)
	if cond.has("not"):
		_check_condition(cond["not"], where, problems)
