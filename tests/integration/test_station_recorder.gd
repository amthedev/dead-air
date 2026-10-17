extends GutTest
## Night 2's recorder and objective in the real station (playtest 13/10: K2 never came, nothing on
## the screen said why, and the objective did not say what was already done).

var station: Station


var _hints_was: Variant


func before_each() -> void:
	_hints_was = Settings._cfg.get_value("game", "hints", null)
	Settings._cfg.set_value("game", "hints", 2)   # (these tests are about the full hints)
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	if _hints_was == null:
		if Settings._cfg.has_section_key("game", "hints"):
			Settings._cfg.erase_section_key("game", "hints")
	else:
		Settings._cfg.set_value("game", "hints", _hints_was)
	get_tree().paused = false
	Sim.fast_forward = false


## The recorder's clock on to this point of the third pen's 40-second cycle.
func _to_phase(phase: float) -> void:
	var t := Sim.sim.power.clock_time
	Sim.sim.advance(fposmod(phase - fmod(t, RecorderWatch.PULSE_PERIOD), RecorderWatch.PULSE_PERIOD))


## Real seconds at the recorder, a frame at a time as the game runs them (the night's clock and the
## console). Returns when K2 was recorded (-1: not within `seconds`).
func _frames(recorder: RecorderConsole, seconds: float, dt: float = 0.1) -> float:
	for i in int(round(seconds / dt)):
		Sim.sim.step(dt)
		recorder._refresh(dt)
		if Sim.sim.signals.is_discovered("K2"):
			return (i + 1) * dt
	return -1.0


func test_the_paper_says_what_it_is_waiting_for() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	recorder.focused = true
	recorder._refresh(0.1)
	assert_eq(recorder._chart.k_label, "", "01:28: no phantom load, no question (its plain label)")
	assert_eq(recorder._chart.row, "", "nothing to watch for yet")
	Sim.sim.advance(Sim.sim.time_until("01:30:42"))   # the load's first jump is drawn by now
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)
	assert_eq(_frames(recorder, 2.0), -1.0)
	assert_eq(recorder._chart.k_label, tr("recorder.lane_k_unknown"), "the third lane asks")
	assert_eq(recorder._chart.row, "watch", "and says it is being watched")
	assert_gt(recorder._chart.progress, 0.0, "ticks filling")
	# real seconds to the next jump = the game seconds left in the 40 s cycle, over the clock scale
	assert_between(recorder._chart.next_jump_s, 12, 15, "the seconds to the next jump (2.4× clock)")
	var took := _frames(recorder, 20.0)
	assert_gt(took, 0.0, "K2 recorded")
	assert_lte(took + 2.0, 20.0, "within the third pen's first jump at the latest")
	assert_almost_eq(recorder._chart.progress, 1.0, 0.001, "the ticks full as it comes")
	recorder._refresh(0.1)
	assert_eq(recorder._chart.k_label, tr("recorder.lane_k_known"), "the lane now says what was seen")
	assert_eq(recorder._chart.row, "seen")
	assert_eq(recorder._chart.seen, RecorderWatch.BY_TRACE, "TRACE RECORDED: the drawn jumps were read, no live one")
	for i in int((RecorderConsole.SEEN_NOTE + RecorderConsole.StripChart.SWAP_BLANK) / 0.1) + 2:
		recorder._refresh(0.1)
	assert_eq(recorder._chart.row, "", "nothing left to watch for with B closed")


func test_the_jump_itself_records_k2() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	Sim.sim.advance(Sim.sim.time_until("01:30:01"))
	_to_phase(RecorderWatch.PULSE_PERIOD - 4.0)
	recorder._refresh(0.0)
	var rest := recorder._chart.nib_y("K")
	recorder.focused = true
	var up := rest   # the highest the pen's tip rose (lowest y) over the record window
	var took := -1.0
	for i in int(round(10.0 / 0.1)):
		Sim.sim.step(0.1)
		recorder._refresh(0.1)
		up = minf(up, recorder._chart.nib_y("K"))
		if Sim.sim.signals.is_discovered("K2"):
			took = (i + 1) * 0.1
			break
	var to_jump := 4.0 / Sim.sim.clock.scale   # the third pen jumps 4 game s (1.67 real at 2.4×) in
	var shown := RecorderConsole.FULL_TICKS + RecorderConsole.StripChart.SWAP_BLANK
	assert_between(took, to_jump + RecorderWatch.SEE_JUMP + shown - 0.1, to_jump + RecorderWatch.SEE_JUMP + shown + 0.25,
		"the third pen jumps in; seen half a second later; the ticks fill, the line says it, then the note")
	assert_eq(recorder._chart.seen, RecorderWatch.BY_JUMP, "JUMP RECORDED")
	assert_lt(up, rest - 20.0, "its tip rose while it was recorded")


func test_looking_from_across_the_room_records_nothing() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	Sim.sim.advance(Sim.sim.time_until("01:30:01"))
	recorder.focused = false
	assert_eq(_frames(recorder, 45.0), -1.0, "two jumps on the paper, nobody at the recorder")
	assert_eq(recorder._chart.row, "")
	assert_eq(recorder._chart.k_label, tr("recorder.lane_k_unknown"), "the question is on the paper all the same")


func test_the_camera_settles_before_the_watch_begins() -> void:
	# Inspection 14/10: arriving at the end of a jump recorded K2 on the first frame, the camera still
	# gliding in from across the room.
	var recorder := station.consoles["recorder"] as RecorderConsole
	Sim.sim.advance(Sim.sim.time_until("01:30:01"))
	_to_phase(RecorderWatch.PULSE_WIDTH - 0.6)   # 0.3 real s of a jump left as the player sits down
	recorder.focused = true
	assert_eq(_frames(recorder, 1.2), -1.0, "the end of a jump while the camera glides in is not seen")
	assert_eq(recorder._chart.row, "watch", "the watch has begun by now")


func test_the_pen_tip_springs_up_and_settles() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	Sim.sim.advance(Sim.sim.time_until("01:30:01"))
	Sim.intent({"type": "signal.observe", "id": "K2"})
	_to_phase(RecorderWatch.PULSE_PERIOD - 1.0)   # half a real second before a jump
	for i in 24:   # settled on its level
		Sim.sim.step(1.0 / 60.0)
		recorder._refresh(1.0 / 60.0)
	var rest := recorder._chart.nib_y("K")
	var path: Array[float] = []
	for i in 40:   # 0.67 real s at 60 fps, the jump lasting ~1 s
		Sim.sim.step(1.0 / 60.0)
		recorder._refresh(1.0 / 60.0)
		path.append(recorder._chart.nib_y("K"))
	var chart := recorder._chart
	var target := chart._nib_target("K")
	var top := path.min() as float
	assert_almost_eq(rest - target, chart._y("K", 1.0) - chart._y("K", 1.0 + RecorderConsole.StripChart.JUMP_UNITS), 0.5,
		"the jump is JUMP_UNITS on the paper's scale")
	assert_gt(rest - target, 25.0, "a jump the eye catches")
	var first_up := path.filter(func(y: float) -> bool: return y < rest - 0.5)
	assert_gt(first_up[0] as float, target + 5.0, "not there in one frame: it has some mass")
	assert_lt(top, target, "a little past the mark")
	assert_gt(top, target - 0.25 * (rest - target), "but not much")
	assert_almost_eq(path.back() as float, target, 1.0, "and it settles on it")


func test_the_objective_ticks_its_steps() -> void:
	var hint := station.hint
	Sim.sim.advance(Sim.sim.time_until("01:30:01"))
	Sim.intent({"type": "signal.observe", "id": "K1"})
	var lines := hint.current().split("\n")
	assert_eq(lines.size(), 4, "the question and its three steps")
	assert_eq(lines[0], "▸ " + ObjectiveHint.line("obj.m02.feeders"))
	for i in 3:
		assert_string_contains(lines[i + 1], ObjectiveHint.STEP_TODO, "nothing done yet")
	assert_string_contains(lines[1], ObjectiveHint.line("obj.m02.step.recorder"))
	Sim.intent({"type": "signal.observe", "id": "K0"})
	lines = hint.current().split("\n")
	assert_string_contains(lines[1], ObjectiveHint.STEP_TODO + "  " + ObjectiveHint.line("obj.m02.step.recorder"))
	assert_string_contains(lines[2], ObjectiveHint.STEP_DONE + "  " + ObjectiveHint.line("obj.m02.step.plan"), "the plan, read")
	Sim.intent({"type": "signal.observe", "id": "K2"})
	lines = hint.current().split("\n")
	assert_string_contains(lines[1], ObjectiveHint.STEP_DONE + "  " + ObjectiveHint.line("obj.m02.step.recorder"), "the jump, seen")
	assert_string_contains(lines[3], ObjectiveHint.STEP_TODO + "  " + ObjectiveHint.line("obj.m02.step.analyze"), "the analysis is next")
	Sim.intent({"type": "signal.analyze", "fact": "estacao.alimentadores"})
	lines = hint.current().split("\n")
	assert_eq(lines[0], "▸ " + ObjectiveHint.line("obj.m02.feeders"), "the finished list stays a moment")
	assert_string_contains(lines[3], ObjectiveHint.STEP_DONE + "  " + ObjectiveHint.line("obj.m02.step.analyze"), "its last box ticked")
	hint._held_until_ms = 0   # three seconds later
	assert_true(hint.current().begins_with("▸ " + ObjectiveHint.line("obj.m02.experiment")), "on to the experiment")


## Every step of every chapter has its text in both languages, and each fits on one line of the
## objective's band (it wraps at the band's width; a step that wrapped would push the notes below it
## further down).
func test_steps_have_text_and_fit_one_line() -> void:
	var font := UiTheme.sans()
	var band := station.hint._line.custom_minimum_size.x
	for mission in ["m01", "m02", "m03", "m04", "m05"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints/%s.json" % mission))
		var sim := Simulation.create(mission)
		for rule in data["objectives"]:
			for step in (rule as Dictionary).get("steps", []):
				assert_true((step as Dictionary).has("done"), "%s: a step says when it is done" % step["text"])
				Condition.evaluate(step["done"], sim)
				for locale in ["en", "pt_BR"]:
					TranslationServer.set_locale(locale)
					var text := tr(str(step["text"]))
					assert_ne(text, str(step["text"]), "%s missing in %s" % [step["text"], locale])
					var line := "      %s  %s" % [ObjectiveHint.STEP_DONE, text]
					assert_lt(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, band,
						"%s (%s) fits one line" % [step["text"], locale])
	Settings.apply_all()


## The watch line (text, ticks, countdown) and the third lane's labels fit the paper in both languages.
func test_the_watch_line_fits_the_paper() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	var width := recorder._chart.size.x
	var font := UiTheme.mono()
	var big := RecorderConsole.StripChart.WATCH_SIZE
	for locale in ["en", "pt_BR"]:
		TranslationServer.set_locale(locale)
		var pen_x := width - RecorderConsole.StripChart.PEN_MARGIN
		var line := font.get_string_size(tr("recorder.watching"), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 6.0 + 20.0 + 8 * 12.0 + 12.0 \
			+ font.get_string_size(tr("recorder.next_jump") % 20, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
		assert_lt(6.0 + line, pen_x, "the watch line (%s) stops short of the pens" % locale)
		for key in ["recorder.lane_k_unknown", "recorder.lane_k_known", "recorder.seen", "recorder.seen_trace", "recorder.b_open"]:
			assert_lt(6.0 + font.get_string_size(tr(key), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x, pen_x, "%s (%s)" % [key, locale])
	Settings.apply_all()


## Inspection 14/10: the watch line's backing cut the third pen's spikes once the load reached 3-4 U,
## and the hh:mm marks' backing hid its 1 U line. The third lane keeps its key band above the highest
## spike, and the marks have a strip of their own under the lanes.
func test_no_text_over_the_third_pens_trace() -> void:
	var recorder := station.consoles["recorder"] as RecorderConsole
	var chart := recorder._chart
	var band := chart.lane_band(2)
	var font := UiTheme.mono()
	var watch_bottom := band.x + 52.0 + font.get_descent(RecorderConsole.StripChart.WATCH_SIZE) + 1.0
	assert_lt(watch_bottom, chart._y("K", 4.0 + RecorderConsole.StripChart.JUMP_UNITS), "the line is above a jump at 4 U")
	assert_lt(chart._y("K", 0.0), chart.size.y - RecorderConsole.StripChart.HOURS_BAND, "0 U is above the hours' strip")
	assert_almost_eq(band.x + band.y, chart.size.y - RecorderConsole.StripChart.HOURS_BAND, 0.01)
