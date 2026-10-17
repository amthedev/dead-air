extends Node
## Plays the whole game by itself, night 1 to night 5, as one campaign: each night starts as the game
## starts it (Sim.fresh: the world and the results the nights before left), the player's moves are a
## winning plan (dev/dead_time_nights.gd, chapter 4 with the door, the torch and the antenna first),
## and each night's end is recorded as the station records it (SaveSystem). It says where the game
## would leave a player stuck: an intent the game refuses, a night that never ends, a night whose
## ending is not the one the plan plays for.
##
##   $GODOT --headless --path . res://dev/autoplay.tscn [-- --nights=m01,m02 --strict]
##
## Writes dev/out/autoplay/report.json and prints one line a night; exit code 0 = every night played
## through to the ending it should, 1 = something stuck (the report says what and when).

const Nights := preload("res://dev/dead_time_nights.gd")
const STEP := 1.0                 # game seconds a tick (the Simulation substeps inside)
const OVERTIME := 1800.0          # game seconds past the night's last clock time: stuck if still going
## The ending each night's plan plays for (with the campaign the nights before left).
const EXPECT := {"m01": ["travessia", "rota_longa"], "m02": ["isolado"], "m03": ["viaduto"], "m04": ["fita"],
	"m05": ["silencio", "silencio_real", "no_ar", "antes_do_silencio"]}


func _ready() -> void:
	var nights: Array = Nights.NIGHTS.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nights="):
			nights = Array(arg.trim_prefix("--nights=").split(","))
	SaveSystem.start_over()
	var report := {"nights": [], "ok": true}
	for night in nights:
		var r := _play(str(night))
		report["nights"].append(r)
		report["ok"] = bool(report["ok"]) and bool(r["ok"])
		print("autoplay %s: %s · ending %s · %s game min · %d refused%s" % [r["night"], "OK" if r["ok"] else "STUCK",
			r["outcome"], r["minutes"], (r["refused"] as Array).size(), "" if r["ok"] else " · " + str(r["why"])])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://dev/out/autoplay"))
	var f := FileAccess.open("res://dev/out/autoplay/report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	print("autoplay: %s" % ("the whole game plays through" if report["ok"] else "STUCK somewhere: dev/out/autoplay/report.json"))
	get_tree().quit(0 if report["ok"] else 1)


func _play(night: String) -> Dictionary:
	Sim.new_game(night)
	var sim: Simulation = Sim.sim
	var r := {"night": night, "ok": false, "outcome": "", "minutes": 0, "refused": [], "why": "", "lines": 0}
	sim.line_requested.connect(func(_k: String, _h: bool) -> void: r["lines"] = int(r["lines"]) + 1)
	var plan := _plan(night)
	var start := sim.clock.time_s
	var end_t := MissionClock.parse(str(sim.mission_data().get("end", "04:15"))) if sim.mission_data().has("end") else start + 3.0 * 3600.0
	var step := 0
	while not sim.ended:
		while step < plan.size() and Nights._ready(plan[step], sim):
			var refused_before := (r["refused"] as Array).size()
			_run_step(sim, plan[step], r)
			if (r["refused"] as Array).size() > refused_before:
				(r["refused"] as Array).back()["step"] = step
			step += 1
		if sim.clock.time_s > end_t + OVERTIME:
			r["why"] = "the night never ended (clock %s, plan step %d of %d)" % [MissionClock.format(sim.clock.time_s), step, plan.size()]
			break
		sim.advance(STEP)
	r["outcome"] = sim.outcome
	r["minutes"] = int((sim.clock.time_s - start) / 60.0)
	if sim.ended:
		if step < plan.size():
			r["why"] = "the night ended before the plan's step %d of %d" % [step, plan.size()]
		elif not (EXPECT.get(night, [sim.outcome]) as Array).has(sim.outcome):
			r["why"] = "ending %s, not %s" % [sim.outcome, EXPECT[night]]
		elif not (r["refused"] as Array).is_empty():
			r["why"] = "the game refused a move the plan needed"
		else:
			r["ok"] = true
		# As the station does at the end of a night (Station._on_mission_ended, EndingCard):
		SaveSystem.record_campaign(night, sim.campaign_results())
		SaveSystem.record_world(night, Station.world_record(sim))
		SaveSystem.advance_after(night)
	return r


## Runs one plan step, catching every intent the game refuses (Nights._do only prints them).
func _run_step(sim: Simulation, s: Dictionary, r: Dictionary) -> void:
	var real_apply := func(intent: Dictionary) -> void:
		var res := sim.apply(intent)
		if not bool(res.get("ok", false)):
			(r["refused"] as Array).append({"at": MissionClock.format(sim.clock.time_s), "intent": intent, "reason": str(res.get("reason", res))})
	if s.has("intents"):
		for intent in s["intents"]:
			real_apply.call(intent)
	else:
		(s["do"] as Callable).call(sim)


func _plan(night: String) -> Array:
	var plan: Array = Nights.plan_for(night)
	if night != "m04":
		return plan
	# Chapter 4 as it is now (Allan, 17/10): the door behind the archive shelf is found by the player,
	# Hellem cuts its welds, lowers the antenna, and only then does the robot go down.
	var drive: Array = plan.duplicate()
	drive[0] = drive[0].duplicate()
	drive[0].erase("at")
	drive[0]["ready"] = func(sim: Simulation) -> bool: return sim.world.is_flag("k.antenna")
	return [
		{"at": "02:51:30", "intents": [{"type": "k49.found"}, {"type": "mara.task", "task": "cut_k49"}]},
		{"ready": func(sim: Simulation) -> bool: return sim.world.is_flag("k49.open"),
			"intents": [{"type": "mara.task", "task": "lower_antenna"}]},
	] + drive
