extends GutTest
## RailYard.walk_state: the walker on CAM-02 (live and on the D3 tape) moves at an even pace along
## her lines, eases in and out of each walk, never jumps, stands still where she stops, and is gone
## only once her last line is walked.


func _beats() -> Array:
	return [["walk", RailYard.PATH], ["stand", 2.0, "Short_Breathe_and_Look_Around", RailYard.AT_GATE],
		["walk", RailYard.NORTH_PATH]]


func test_no_jumps_and_never_faster_than_the_pace() -> void:
	var speed := 1.3
	var dt := 1.0 / 30.0
	var last: Vector3 = RailYard.PATH[0]
	var t := 0.0
	var walked := 0
	while true:
		var s := RailYard.walk_state(_beats(), t, speed)
		if s.has("done"):
			break
		var p: Vector3 = s["pos"]
		assert_lt(p.distance_to(last), speed * dt * 1.05 + 0.001, "no jump at t=%.2f" % t)
		assert_lt(float(s["v"]), speed + 0.001)
		last = p
		walked += 1
		t += dt
	assert_gt(walked, 30 * 20, "the whole route takes its time (%d frames)" % walked)


func test_eases_in_and_stands_at_the_gate() -> void:
	var start := RailYard.walk_state(_beats(), 0.05, 1.3)
	assert_lt(float(start["v"]), 0.3, "she starts walking, not at full pace")
	var path_len := 0.0
	var p: Array = RailYard.PATH
	for i in p.size() - 1:
		path_len += (p[i] as Vector3).distance_to(p[i + 1])
	var at_gate := path_len / 1.3 + RailYard.RAMP_T + 1.0
	var s := RailYard.walk_state(_beats(), at_gate, 1.3)
	assert_false(s["moving"])
	assert_eq(s["clip"], "Short_Breathe_and_Look_Around")
	assert_almost_eq((s["pos"] as Vector3).distance_to(p[p.size() - 1]), 0.0, 0.001)


func test_level_crossings_lift_her_to_rail_height() -> void:
	# Somewhere on each crossing she walks at the panels' height (19 cm), on the ramps in between.
	var top := 0
	for k in 400:
		var s := RailYard.walk_state([["walk", RailYard.PATH]], k * 0.05, 1.3)
		if s.has("done"):
			break
		if absf((s["pos"] as Vector3).y - 0.19) < 0.001:
			top += 1
	assert_gt(top, 20)
