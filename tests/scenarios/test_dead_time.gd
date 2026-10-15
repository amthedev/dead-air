extends GutTest
## Dead time, measured (dev/dead_time.gd): nights played with their winning intents at 60 frames a
## second, the clock hurrying by itself (ClockPacer). Before it, night 2 after the choice was ~6 real
## minutes holding [T] (~75 without); the bounds here keep each night near a minute, every timed event
## comes at the clock's own pace and the night still ends as it did.

const Nights := preload("res://dev/dead_time_nights.gd")


func _check(night: String, outcome: String, most_dead: float) -> void:
	var r: Dictionary = Nights.run(night, Nights.AFTER)
	assert_eq(r["outcome"], outcome, "%s ends as the scenario says" % night)
	assert_lt(float(r["dead"]), most_dead, "%s: real seconds with nothing to do" % night)
	assert_lt(float(r["longest"]), 40.0, "%s: no stretch of nothing longer than this" % night)
	assert_eq(int(r["hurried_beats"]), 0, "%s: no timed event comes hurried (%s)" % [night, r["hurried_ids"]])
	assert_eq(int(r["jumped"]), 0, "%s: none is run past" % night)


func test_night_2_after_the_choice() -> void:
	_check("m02", "isolado", 120.0)


func test_night_4_after_the_tape_is_home() -> void:
	_check("m04", "fita", 60.0)


func test_night_5_between_the_claims() -> void:
	_check("m05", "silencio_real", 150.0)
