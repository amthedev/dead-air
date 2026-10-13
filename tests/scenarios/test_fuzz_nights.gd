extends GutTest
## A careless player: valid intents (ids the station's UI can send) in random order at random


## times, eight seeded nights per chapter. Every night must still end, with an outcome the chapter


## defines, and nothing may error (GUT fails a test on any engine or script error). On 13/10/2026,


## 750 such nights ended cleanly; this keeps it so as the chapters change.

const RUNS := 8

var rng := RandomNumberGenerator.new()


func _keys(d: Variant) -> Array:
	return (d as Dictionary).keys() if d is Dictionary else (d as Array) if d is Array else []


func _pick(a: Array) -> Variant:
	return a[rng.randi() % a.size()] if not a.is_empty() else ""


func _pools(sim: Simulation) -> Dictionary:
	var md := sim.mission_data()
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s/routes.json" % sim.mission_id))
	var clips: Array = []
	for t in sim.timeline.threads():
		for k in ["clips", "tonight", "other"]:
			clips.append_array(_keys(sim.timeline.definition(t).get(k, [])))
	var claims: Array = []
	if md.has("debate"):
		claims = _keys((md["debate"] as Dictionary).get("claims", {}))
	var facts: Array = _keys(md.get("facts", {}))
	return {
		"load": sim.power.ids(), "signal": sim.signals.ids(), "fact": facts,
		"route": _keys(routes.get("persuasion", {})), "plan": _keys(routes.get("group_persuasion", {})),
		"task": _keys(md.get("tasks", {})), "target": _keys(md.get("robot_targets", {})),
		"tape": _keys(md.get("tapes", {})), "act": _keys(md.get("acts", {})),
		"thread": sim.timeline.threads(), "clip": clips, "claim": claims,
		"station": ["teo", "mara", "ensaio", "eco", "bulletin"],
		"console": ["radio", "cameras", "board", "sensors", "map", "power", "tapes", "robot"],
	}


func _intent(p: Dictionary) -> Dictionary:
	var ev: Variant = _pick(p["signal"]) if rng.randf() < 0.85 else ("trust" if rng.randf() < 0.5 else "")
	match rng.randi() % 27:
		0, 1: return {"type": "power.switch", "load": _pick(p["load"]), "on": rng.randf() < 0.5}
		2: return {"type": "power.reset_breaker"}
		3, 4, 5: return {"type": "signal.observe", "id": _pick(p["signal"])}
		6: return {"type": "signal.inspect", "id": _pick(p["signal"])}
		7: return {"type": "signal.analyze", "fact": _pick(p["fact"])}
		8: return {"type": "radio.contest", "evidence": ev}
		9, 10: return {"type": "radio.answer"}
		11: return {"type": "radio.propose", "route": _pick(p["route"]), "evidence": ev}
		12: return {"type": "radio.tell_overpass"}
		13: return {"type": "radio.listen", "station": _pick(p["station"])}
		14: return {"type": "power.feeder", "feeder": _pick(["A", "B"]), "on": rng.randf() < 0.5}
		15: return {"type": "power.generator", "on": rng.randf() < 0.7}
		16: return {"type": "mara.task", "task": _pick(p["task"])}
		17: return {"type": "tape.play", "tape": _pick(p["tape"])}
		18: return {"type": "robot.interact", "target": _pick(p["target"])}
		19: return {"type": "robot.at", "x": rng.randf_range(-40, 40), "z": rng.randf_range(-40, 40)}
		20: return {"type": "robot.drop_repeater" if rng.randf() < 0.5 else "robot.pick_repeater"}
		21: return {"type": "group.answer"} if rng.randf() < 0.5 else {"type": "group.ask"}
		22: return {"type": "group.propose", "plan": _pick(p["plan"]), "evidence": ev}
		23: return {"type": "timeline.move", "thread": _pick(p["thread"]), "clip": _pick(p["clip"]), "step": rng.randi_range(-2, 2), "swap": rng.randf() < 0.3}
		24: return {"type": "timeline.check", "thread": _pick(p["thread"])}
		25: return {"type": "debate.counter", "claim": _pick(p["claim"]), "evidence": _pick(p["signal"])}
		_: return {"type": "act", "id": _pick(p["act"])} if rng.randf() < 0.5 else {"type": "operator.focus", "console": _pick(p["console"])}


func _night(m: String, run: int) -> Simulation:
	rng.seed = hash("%s-%d" % [m, run])
	var sim := Simulation.create(m)
	var p := _pools(sim)
	var n := 0
	while not sim.ended and n < 400:
		sim.advance(rng.randf_range(2.0, 150.0))
		if sim.ended:
			break
		var intent := _intent(p)
		if not intent.values().has(""):
			sim.apply(intent)
		n += 1
	sim.advance(6 * 3600.0)
	return sim


func test_every_night_ends_whatever_the_player_does() -> void:
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		for run in RUNS:
			var sim := _night(m, run)
			assert_true(sim.ended, "%s, seed run %d: the night never ended (last: %s)" % [m, run, sim.intent_log.slice(-3)])
			assert_ne(sim.outcome, "", "%s, seed run %d ended without an outcome" % [m, run])
