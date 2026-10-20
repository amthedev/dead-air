extends GutTest
## Night 2's load recorder as an observation of the anomaly, not of time (RecorderWatch). Playtest
## 13/10: K2 needed 30 real seconds of unbroken focus with nothing on screen; Allan looked five
## times (15, 17, 9, 6 and 5 s), never got it, so never K3, and left the night.

const FPS := 30.0

var sim: Simulation
var watch: RecorderWatch
var seen_by: String = ""


func before_each() -> void:
	sim = Simulation.create("m02")
	watch = RecorderWatch.new()
	seen_by = ""


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


## Moves the recorder's clock on to this point of the third pen's 40-second cycle.
func _to_phase(phase: float) -> void:
	var t := sim.power.clock_time
	sim.advance(fposmod(phase - fmod(t, RecorderWatch.PULSE_PERIOD), RecorderWatch.PULSE_PERIOD))


## Plays `seconds` of real time at 30 fps (`pace` × the clock's own scale), the player at the
## recorder while `focused`. Returns the real seconds it took K2 to be recorded (-1: it was not).
func _play(seconds: float, focused: bool, pace: float = 1.0) -> float:
	var dt := 1.0 / FPS
	for i in int(round(seconds * FPS)):
		var seen := watch.step(sim, focused and sim.power.is_powered("recorder"), dt)
		if seen != "":
			seen_by = seen
			assert_true(sim.apply({"type": "signal.observe", "id": RecorderWatch.SIGNAL})["ok"], "the recorder only offers what can be seen")
		if sim.signals.is_discovered("K2"):
			return i * dt
		sim.step(dt * pace)
	return -1.0


func test_k2_comes_with_the_first_jump_seen() -> void:
	_until("01:30:01")   # the phantom load is on the paper
	_to_phase(RecorderWatch.PULSE_PERIOD - 3.0)   # 3 game seconds (1.25 real at 2.4×) before a jump
	var took := _play(10.0, true)
	var before_jump := 3.0 / sim.clock.scale   # the game seconds to the jump, in real time
	assert_between(took, before_jump + RecorderWatch.SEE_JUMP - 0.05, before_jump + RecorderWatch.SEE_JUMP + 0.1,
		"recorded once the third pen has been seen going up, a beat after the jump begins")
	assert_eq(seen_by, RecorderWatch.BY_JUMP)


func test_k2_never_waits_more_than_one_jump() -> void:
	_until("01:30:42")   # the phantom load's first jump (01:30:40) is drawn on the paper
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)   # a jump just ended: the worst moment to arrive
	assert_true(RecorderWatch.jumps_on_paper(sim.power), "the 01:30:40 jump is drawn on the paper")
	var took := _play(30.0, true)
	assert_almost_eq(took, RecorderWatch.FALLBACK, 0.1, "the next jump is 19 s away: the drawn ones are read")
	assert_eq(seen_by, RecorderWatch.BY_TRACE, "and it says so: the trace, not a jump")


func test_no_reading_of_the_trace_before_a_jump_is_drawn() -> void:
	# From 01:30 the phantom load is on, but no jump of it is on the paper until 01:30:40: only a live
	# jump can show it (inspection 14/10: "JUMP RECORDED" came with no jump anywhere).
	_until("01:30:01")
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)   # 01:30:02: the load came on with a jump just gone
	assert_false(RecorderWatch.jumps_on_paper(sim.power))
	var took := _play(30.0, true)
	assert_eq(seen_by, RecorderWatch.BY_JUMP, "the first jump, live")
	assert_lte(took, 20.0, "within one period all the same")


func test_arriving_at_the_tail_of_a_jump_does_not_count() -> void:
	_until("01:30:42")
	_to_phase(RecorderWatch.PULSE_WIDTH - 0.2)   # 0.1 real s of the jump left
	assert_eq(_play(3.0, true), -1.0, "a glimpse of its end is not seeing it")
	_play(15.0, true)
	assert_true(sim.signals.is_discovered("K2"), "the drawn jumps, read, a few seconds later")
	assert_eq(seen_by, RecorderWatch.BY_TRACE)


func test_no_k2_without_looking() -> void:
	_until("01:30:01")
	assert_eq(_play(60.0, false), -1.0, "a minute in the room, never at the recorder")
	assert_false(sim.signals.is_discovered("K2"))
	assert_eq(watch.watched, 0.0)


func test_no_k2_before_the_phantom_load() -> void:
	assert_eq(_play(30.0, true), -1.0, "01:28: the third pen is flat, nothing to see")


func test_a_dark_recorder_shows_nothing() -> void:
	_until("01:30:01")
	sim.apply({"type": "power.switch", "load": "recorder", "on": false})
	assert_eq(_play(30.0, true), -1.0)


func test_a_hurried_clock_does_not_step_over_the_jump() -> void:
	# Holding "wait" at a console runs the clock at 12× (24 game seconds a real one): the 2 s jump is
	# on the paper for a frame or two, or between two frames.
	_until("01:30:01")
	_to_phase(RecorderWatch.PULSE_PERIOD - 10.0)
	var took := _play(2.0, true, 12.0)
	assert_between(took, 0.4, 0.6, "the jump 10 game seconds away, seen at 12×")
	assert_eq(seen_by, RecorderWatch.BY_JUMP)


func test_the_playtesters_five_looks_now_find_k2() -> void:
	_until("01:30:42")
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)
	var found := -1
	for i in 5:
		if _play([15.0, 17.0, 9.0, 6.0, 5.0][i], true) >= 0.0:
			found = i
			break
		_play(20.0, false)
	assert_eq(found, 0, "his first look (15 s) is enough")


func test_short_looks_add_up() -> void:
	_until("01:30:01")
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)
	assert_eq(_play(6.0, true), -1.0)
	_play(30.0, false)   # long enough for a jump to pass unseen
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)
	assert_false(sim.signals.is_discovered("K2"), "a jump nobody saw records nothing")
	var took := _play(10.0, true)
	assert_almost_eq(took, RecorderWatch.FALLBACK - 6.0, 0.1, "the first six seconds counted")


func test_the_ticks_fill_up_to_the_moment_k2_comes() -> void:
	_until("01:30:01")
	_to_phase(RecorderWatch.PULSE_PERIOD - 8.0)   # the jump 8 game s (3.33 real at 2.4×) away, before the fallback
	var before := watch.progress(sim, sim.clock.scale)
	_play(2.0, true)
	var half := watch.progress(sim, sim.clock.scale)
	var to_jump := 8.0 / sim.clock.scale   # real seconds to the jump
	assert_almost_eq(before, 0.0, 0.01)
	assert_almost_eq(half, 2.0 / (to_jump + RecorderWatch.SEE_JUMP), 0.05, "halfway to the jump seen, not to the fallback")


## The whole chain of night 2 to K3 with three short looks at the recorder, one across a jump.
func test_night_two_reaches_k3_with_short_looks() -> void:
	_until("01:30:01")
	assert_true(sim.apply({"type": "signal.observe", "id": "K1"})["ok"], "the ammeter (power room)")
	assert_true(sim.apply({"type": "signal.observe", "id": "K0"})["ok"], "the electrical plan (archive desk)")
	_to_phase(RecorderWatch.PULSE_PERIOD - 6.0)   # the first look takes in a jump 3 real seconds in
	var looks := 0
	for i in 3:
		looks += 1
		if _play(8.0, true) >= 0.0:
			break
		_play(8.0, false)
	assert_true(sim.signals.is_discovered("K2"), "K2 from the recorder")
	assert_eq(looks, 1, "the jump came in the first 8 s look")
	var r := sim.apply({"type": "signal.analyze", "fact": "estacao.alimentadores"})
	assert_eq(str(r.get("inference", "")), "K3", "ANALYZE on the board deduces the third feeder")
	assert_true(sim.signals.is_discovered("K3"))


func test_night_two_reaches_k3_with_looks_that_miss_every_jump() -> void:
	_until("01:30:01")
	for id in ["K1", "K0"]:
		sim.apply({"type": "signal.observe", "id": id})
	_to_phase(RecorderWatch.PULSE_WIDTH + 0.01)
	for i in 3:
		if _play(8.0, true) >= 0.0:
			break
		_play(14.0, false)
	assert_true(sim.signals.is_discovered("K2"), "8 + 4 s of reading the drawn jumps stand in for a live one")
	assert_eq(str(sim.apply({"type": "signal.analyze", "fact": "estacao.alimentadores"}).get("inference", "")), "K3")


func test_the_recorder_does_not_give_the_cameras_signal() -> void:
	# K8 says CAM-03 stays on the air with B open: only the cameras show that (inspection 14/10: the
	# recorder gave it without a camera in sight).
	_until("01:30:01")
	sim.apply({"type": "signal.observe", "id": "K2"})
	_b_open_through_a_pulse()
	assert_true(sim.is_available("K8"))
	assert_false(RecorderWatch.pending(sim))
	_play(30.0, true)
	assert_false(sim.signals.is_discovered("K8"))


func test_k8_from_the_cameras_does_not_need_the_recorder() -> void:
	# The phantom load makes the player shed loads, and the recorder is one: CAM-03 still on the air
	# with B open is the experiment, whatever the recorder is doing.
	_until("01:30:01")
	sim.apply({"type": "power.switch", "load": "recorder", "on": false})
	sim.signals.discover("K1", sim.clock.time_s)   # (the extra load read on the ammeter instead)
	_b_open_through_a_pulse()
	assert_true(sim.is_available("K8"))


## Hellem at B's lever, told "now" ten seconds before a K pulse: B is open through it.
func _b_open_through_a_pulse() -> void:
	sim.apply({"type": "mara.task", "task": "feeder_b_off"})
	sim.advance(41.0)
	sim.advance(maxf(0.0, RecorderWatch.to_next_jump(sim.power.clock_time) - 10.0))
	sim.apply({"type": "mara.task", "task": "b_now"})
	sim.advance(12.0)
