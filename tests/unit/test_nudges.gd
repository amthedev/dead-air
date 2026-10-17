extends GutTest
## Hellem's nudges (scripts/sim/nudges.gd, data/nudges/<mission>.json): a hint in her voice for a
## player stuck on the same step for real minutes, a clearer one later, never twice, never over
## another line or a pending call, nothing for a player who is getting somewhere.

const MISSIONS := ["m01", "m02", "m03", "m04", "m05"]

var sim: Simulation
var nudges: Nudges
var lines: Array[String] = []


var _hints_was: Variant


func before_each() -> void:
	_hints_was = Settings._cfg.get_value("game", "hints", null)
	Settings._cfg.set_value("game", "hints", 2)   # (these tests are about the full hints)
	lines.clear()


func after_each() -> void:
	if _hints_was == null:
		if Settings._cfg.has_section_key("game", "hints"):
			Settings._cfg.erase_section_key("game", "hints")
	else:
		Settings._cfg.set_value("game", "hints", _hints_was)
	Sim.stop()


func _start(id: String) -> void:
	sim = Simulation.create(id)
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))
	nudges = Nudges.create(sim)


## Night 1 just after the first contact: Hellem on the bridge, trusting the road (step "doubt").
func _night_1_contact() -> void:
	_start("m01")
	sim.advance(sim.time_until("03:02:30"))
	assert_true(sim.apply({"type": "radio.answer"})["ok"])
	lines.clear()


## Real seconds of a quiet station, one frame a second; the nudges said meanwhile.
func _idle(seconds: float, quiet: bool = true) -> Array[String]:
	var said: Array[String] = []
	for i in int(seconds):
		var line := nudges.update(1.0, quiet)
		if line != "":
			said.append(line)
	return said


func _after_min(id: String, step_id: String, index: int) -> float:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Nudges.path_for(id)))
	for step in data["steps"]:
		if step["id"] == step_id:
			return float(step["nudges"][index]["after_min"])
	return -1.0


func test_a_nudge_comes_after_its_idle_minutes_not_before() -> void:
	_night_1_contact()
	var first := _after_min("m01", "doubt", 0) * 60.0
	assert_eq(_idle(first - 2.0), [] as Array[String], "not before its minutes")
	assert_eq(_idle(3.0), ["m01.mara.nudge_doubt_1"] as Array[String], "once they have passed")
	assert_eq(lines, ["m01.mara.nudge_doubt_1"] as Array[String], "said as a line, through the normal line path")


func test_progress_starts_the_minutes_again() -> void:
	_night_1_contact()
	var first := _after_min("m01", "doubt", 0) * 60.0
	_idle(first - 30.0)
	assert_true(sim.apply({"type": "signal.observe", "id": "S03"})["new"], "a new signal on the Board")
	nudges.update(0.0, true)
	assert_eq(nudges.idle_seconds(), 0.0)
	assert_eq(_idle(60.0), [] as Array[String], "the clock started again at the discovery")
	assert_eq(_idle(first - 60.0 + 2.0), ["m01.mara.nudge_doubt_1"] as Array[String])


func test_the_second_is_later_and_comes_only_after_the_first() -> void:
	_night_1_contact()
	var first := _after_min("m01", "doubt", 0) * 60.0
	var second := _after_min("m01", "doubt", 1) * 60.0
	assert_gt(second, first)
	assert_eq(_idle(first + 1.0), ["m01.mara.nudge_doubt_1"] as Array[String])
	assert_eq(_idle(second - first - 3.0), [] as Array[String], "not before its own minutes")
	assert_eq(_idle(4.0), ["m01.mara.nudge_doubt_2"] as Array[String])
	# Clearer: it names what the first only hinted at (the rain against the camera, the sensor).
	assert_gt(tr("m01.mara.nudge_doubt_2").length(), tr("m01.mara.nudge_doubt_1").length())


func test_never_twice_not_even_after_a_load() -> void:
	_night_1_contact()
	var said := _idle(30 * 60.0)
	assert_eq(said, ["m01.mara.nudge_doubt_1", "m01.mara.nudge_doubt_2"] as Array[String], "each once, then quiet")
	var saved := sim.to_dict()
	var again := Simulation.create("m01")
	again.from_dict(saved)
	sim = again
	nudges = Nudges.create(again)
	assert_eq(_idle(30 * 60.0), [] as Array[String], "remembered in the save")


func test_not_over_another_line() -> void:
	_night_1_contact()
	assert_eq(_idle(20 * 60.0, false), [] as Array[String], "a line is playing the whole time")
	assert_eq(_idle(Nudges.QUIET_HOLD_S - 1.0), [] as Array[String], "not on the heels of the line")
	assert_eq(_idle(2.0), ["m01.mara.nudge_doubt_1"] as Array[String], "once the station has been quiet a moment")


func test_not_while_a_call_is_pending() -> void:
	_night_1_contact()
	sim.world.set_flag("teo.calling", true)
	assert_true(nudges.call_pending())
	assert_eq(_idle(20 * 60.0), [] as Array[String], "the call lamp speaks first")
	sim.world.set_flag("teo.contacted", true)
	assert_eq(_idle(Nudges.QUIET_HOLD_S + 1.0), ["m01.mara.nudge_doubt_1"] as Array[String])


func test_nothing_for_a_player_who_keeps_getting_somewhere() -> void:
	_night_1_contact()
	var first := _after_min("m01", "doubt", 0) * 60.0
	for id in ["S03", "S01", "S05", "S11", "S14"]:
		_idle(first * 0.8)
		sim.apply({"type": "signal.observe", "id": id})
	assert_eq(lines, [] as Array[String])


func test_the_step_follows_the_night() -> void:
	_night_1_contact()
	assert_eq(str(nudges.current_step().get("id")), "doubt")
	sim.apply({"type": "signal.observe", "id": "S03"})
	sim.apply({"type": "signal.observe", "id": "S01"})
	sim.apply({"type": "signal.inspect", "id": "S01"})
	assert_true(sim.apply({"type": "radio.contest", "evidence": "S03"})["accepted"])
	assert_eq(str(nudges.current_step().get("id")), "route", "she doubts the road: now where to go")


func test_night_2_waits_on_the_recorder_s_pen() -> void:
	_start("m02")
	sim.advance(sim.time_until("01:31"))
	sim.apply({"type": "signal.observe", "id": "K1"})
	assert_eq(str(nudges.current_step().get("id")), "recorder", "the objective's first unticked step")
	var said := _idle(_after_min("m02", "recorder", 0) * 60.0 + 4.0)
	assert_eq(said, ["m02.mara.nudge_recorder_1"] as Array[String], "on the intercom: she is in the station")


func test_not_from_a_hellem_who_cannot_speak() -> void:
	_start("m02")
	sim.advance(sim.time_until("01:31"))
	sim.meters["co2"] = 5000.0   # asleep in bad air
	assert_false(nudges.hellem_can_speak())
	assert_eq(_idle(20 * 60.0), [] as Array[String], "asleep")
	_start("m05")
	sim.world.set_flag("hellem.left", true)
	sim.world.set_flag("mara.in_station", false)
	sim.advance(sim.time_until("03:25"))
	assert_false(nudges.hellem_can_speak())
	assert_eq(_idle(30 * 60.0), [] as Array[String], "she is gone")


func test_the_station_only_counts_while_its_subtitles_are_free() -> void:
	var subtitles := Subtitles.new()
	add_child_autofree(subtitles)
	Sim.new_game("m02")
	Sim.sim.advance(Sim.sim.time_until("01:31"))
	Sim.sim.apply({"type": "signal.observe", "id": "K1"})
	var heard: Array[String] = []
	Sim.line.connect(func(key: String, _h: bool) -> void: heard.append(key))
	subtitles.on_radio_line("m02.mara.on_it", true)
	assert_true(subtitles.busy())
	for i in 200:
		Sim._update_nudges(1.0)
	assert_eq(heard, [] as Array[String], "a line waits on the subtitles the whole time")
	subtitles._queue.clear()
	subtitles._time_left = 0.0
	for i in 30:
		Sim._update_nudges(1.0)
	assert_eq(heard, ["m02.mara.nudge_recorder_1"] as Array[String])


# ---------------------------------------------------------------- data

func test_every_mission_s_nudges_validate() -> void:
	for id in MISSIONS:
		assert_true(FileAccess.file_exists(Nudges.path_for(id)), "%s has a nudge file" % id)
		assert_eq(Nudges.validate(id), [] as Array[String], id)


func test_every_condition_evaluates_on_its_night() -> void:
	for id in MISSIONS:
		var s := Simulation.create(id)
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Nudges.path_for(id)))
		for step in data["steps"]:
			if step.has("when"):
				Condition.evaluate(step["when"], s)   # an unknown operator fails loudly
	assert_true(true)


func test_every_line_is_in_both_languages() -> void:
	var rows := {}
	for id in MISSIONS:
		var f := FileAccess.open("res://data/i18n/%s.csv" % id, FileAccess.READ)
		var header := f.get_csv_line()
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() >= header.size() and row[0] != "":
				rows[row[0]] = {"en": row[header.find("en")], "pt_BR": row[header.find("pt_BR")]}
	var count := 0
	for id in MISSIONS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Nudges.path_for(id)))
		for step in data["steps"]:
			for nudge in step["nudges"]:
				var key := str(nudge["line"])
				count += 1
				assert_true(key.contains(".mara."), "%s: Hellem's line (the radio and subtitles name her)" % key)
				assert_true(rows.has(key), "%s is in data/i18n/%s.csv" % [key, id])
				if rows.has(key):
					assert_ne(str(rows[key]["en"]).strip_edges(), "", "%s EN" % key)
					assert_ne(str(rows[key]["pt_BR"]).strip_edges(), "", "%s PT" % key)
	assert_gt(count, 0)


func test_every_line_is_in_the_dubbing_script() -> void:
	var script := FileAccess.get_file_as_string("res://docs/dublagem/hellem.csv")
	for id in MISSIONS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Nudges.path_for(id)))
		for step in data["steps"]:
			for nudge in step["nudges"]:
				assert_true(script.contains(",%s.wav," % nudge["line"]), "%s in docs/dublagem/hellem.csv" % nudge["line"])
