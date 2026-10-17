extends Node
## The whole game played by itself in the real game, with the station on the screen (dev/autoplay.gd
## plays the same plan on the Simulation alone): every night is started as "Continue" starts it, its
## station built and shown, the plan's moves given as the player's own intents (Sim.intent), and the
## clock run on fast. It watches for what a player would call stuck: a frame that holds the screen
## (HITCH real seconds or more, outside the moves themselves), a night that never ends, a move the
## game refuses, an ending the plan does not play for. Pictures every SHOT_EVERY game minutes and of
## each ending card go to dev/out/autoplay/.
##
##   tools/godot_slot.sh $GODOT --path . res://dev/autoplay_game.tscn [-- --nights=m03,m04 --speed=60]
##
## Exit code 0 = the whole game played through; 1 = stuck (dev/out/autoplay/game_report.json).

const Nights := preload("res://dev/dead_time_nights.gd")
const Autoplay := preload("res://dev/autoplay.gd")
const STATION := "res://scenes/station/station.tscn"
const OUT := "res://dev/out/autoplay/"
const HITCH := 0.5          # real seconds one frame may hold the screen
const SHOT_EVERY := 20.0    # game minutes between pictures
const SETTLE := 3.0         # real seconds after a station is built before the night is driven
const OVERTIME := 1800.0

var _speed := 60.0          # game seconds the clock is pushed on per real second (on top of its own pace)
var _nights: Array = Nights.NIGHTS.duplicate()
var _report := {"nights": [], "ok": true}
var _i := -1
var _r: Dictionary
var _plan: Array
var _step := 0
var _settle := 0.0
var _last_us := 0
var _in_move := false
var _next_shot := 0.0
var _ended_for := 0.0
var _start_t := 0.0
var _ending_shot := false
var _planner := Autoplay.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (the ending card pauses the station)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nights="):
			_nights = Array(arg.trim_prefix("--nights=").split(","))
		elif arg.begins_with("--speed="):
			_speed = float(arg.trim_prefix("--speed="))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	SaveSystem.start_over()
	# Lives on the root, so the station's scene changes do not take it with them.
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	_next_night.call_deferred()


func _next_night() -> void:
	if _i >= 0:
		_report["nights"].append(_r)
		_report["ok"] = bool(_report["ok"]) and bool(_r["ok"])
		print("autoplay_game %s: %s · ending %s · worst frame %.2f s · %d hitches · %d refused%s" % [_r["night"],
			"OK" if _r["ok"] else "STUCK", _r["outcome"], _r["worst_frame"], (_r["hitches"] as Array).size(),
			(_r["refused"] as Array).size(), "" if _r["ok"] else " · " + str(_r["why"])])
	_i += 1
	if _i >= _nights.size():
		_finish()
		return
	var night := str(_nights[_i])
	_r = {"night": night, "ok": false, "outcome": "", "worst_frame": 0.0, "hitches": [], "refused": [], "why": "", "shots": []}
	get_tree().paused = false
	Sim.new_game(night)
	_plan = _planner._plan(night)
	_step = 0
	_settle = SETTLE
	_ended_for = 0.0
	_ending_shot = false
	_start_t = Sim.sim.clock.time_s
	_next_shot = _start_t
	_last_us = 0
	get_tree().change_scene_to_file(STATION)


func _process(delta: float) -> void:
	if _i < 0 or _i >= _nights.size() or Sim.sim == null:
		return
	var now := Time.get_ticks_usec()
	var frame := (now - _last_us) / 1e6 if _last_us > 0 else 0.0
	_last_us = now
	if _settle > 0.0:   # the station being built and its chapter card: not play yet
		_settle -= delta
		if _settle <= 0.0:
			_last_us = 0
		return
	if not _in_move:
		_r["worst_frame"] = maxf(float(_r["worst_frame"]), frame)
		if frame >= HITCH:
			(_r["hitches"] as Array).append({"at": MissionClock.format(Sim.sim.clock.time_s), "seconds": snappedf(frame, 0.01)})
	_in_move = false
	var sim: Simulation = Sim.sim
	if sim.ended:
		_ended_for += delta
		if _ended_for > 2.0 and not _ending_shot:   # the ending card up
			_ending_shot = true
			_shot("%s_ending" % _r["night"])
		if _ended_for > 3.0:
			_close_night(sim)
		return
	while _step < _plan.size() and Nights._ready(_plan[_step], sim):
		_in_move = true   # (a move that drives the robot runs the clock in one go: not a hitch)
		_planner._run_step(sim, _plan[_step], _r)
		_step += 1
	if sim.clock.time_s >= _next_shot:
		_shot("%s_%s" % [_r["night"], MissionClock.format(sim.clock.time_s).replace(":", "")])
		_next_shot = sim.clock.time_s + SHOT_EVERY * 60.0
	if sim.clock.time_s > _start_t + 4.0 * 3600.0 + OVERTIME:
		_r["why"] = "the night never ended (clock %s, plan step %d of %d)" % [MissionClock.format(sim.clock.time_s), _step, _plan.size()]
		_next_night()
		return
	sim.advance(delta * _speed)


func _close_night(sim: Simulation) -> void:
	_r["outcome"] = sim.outcome
	var expect: Array = Autoplay.EXPECT.get(_r["night"], [sim.outcome])
	if _step < _plan.size():
		_r["why"] = "the night ended before the plan's step %d of %d" % [_step, _plan.size()]
	elif not expect.has(sim.outcome):
		_r["why"] = "ending %s, not %s" % [sim.outcome, expect]
	elif not (_r["refused"] as Array).is_empty():
		_r["why"] = "the game refused a move the plan needed"
	elif not (_r["hitches"] as Array).is_empty():
		_r["why"] = "the screen held %d times" % (_r["hitches"] as Array).size()
	else:
		_r["ok"] = true
	SaveSystem.advance_after(str(_r["night"]))   # as the ending card's "continue" does (the station recorded the night)
	_next_night()


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	img.resize(960, 540)
	var path := OUT + name + ".png"
	img.save_png(path)
	(_r["shots"] as Array).append(path)


func _finish() -> void:
	var f := FileAccess.open(OUT + "game_report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_report, "\t"))
	f.close()
	print("autoplay_game: %s" % ("the whole game plays through" if _report["ok"] else "STUCK somewhere: dev/out/autoplay/game_report.json"))
	get_tree().quit(0 if _report["ok"] else 1)
