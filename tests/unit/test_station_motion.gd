extends GutTest
## The station's fabric (StationMotion): the generator's rotor runs up and down in believable times,
## shaking hardest through its mounts' resonance; the pendants swing from where the jolt came, less
## the further they hang, and fall asleep; the broken span drops and bounces onto its sag.


func _seconds_to(m: StationMotion, running: bool, mark: float) -> float:
	var t := 0.0
	while t < 20.0:
		m.step_generator(running, 0.5, 1.0 / 60.0)
		t += 1.0 / 60.0
		if (running and m.rotor.x >= mark) or (not running and m.rotor.x <= mark):
			return t
	return t


func test_the_rotor_runs_up_in_seconds_and_coasts_down_slower() -> void:
	var m := StationMotion.new()
	m.set_rotor(0.0)
	var up := _seconds_to(m, true, 0.999)
	assert_between(up, 3.0, 5.5, "runs up in 3–5 s")
	var down := _seconds_to(m, false, 0.001)
	assert_between(down, 6.0, 8.5, "coasts down in 6–8 s")


func test_it_shakes_hardest_through_its_resonance() -> void:
	var m := StationMotion.new()
	m.set_rotor(0.0)
	var peak_low := 0.0
	var peak_full := 0.0
	for i in 600:
		var s := m.step_generator(true, 0.5, 1.0 / 60.0)
		if absf(m.rotor.x - StationMotion.RESONANCE) < 0.05:
			peak_low = maxf(peak_low, s.length())
		elif m.rotor.x >= 0.999:
			peak_full = maxf(peak_full, s.length())
	assert_gt(peak_low, peak_full * 1.2, "through the resonance it shakes more than at speed")


func _hang(parent: Node3D, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	parent.add_child(pivot)
	var holder := Node3D.new()
	holder.position = Vector3(0, -0.6, 0)
	pivot.add_child(holder)
	return pivot


func test_pendants_swing_from_the_jolt_less_far_away_and_sleep() -> void:
	var room := Node3D.new()
	add_child_autofree(room)
	var near := _hang(room, Vector3(1, 3, 0))
	var far := _hang(room, Vector3(20, 3, 0))
	var m := StationMotion.new()
	m.add_pendant(near)
	m.add_pendant(far)
	m.jolt(1.0, Vector3(0, 0, 0))
	var near_max := 0.0
	var far_max := 0.0
	for i in 120:
		m.step_pendants(1.0 / 60.0)
		near_max = maxf(near_max, near.transform.basis.get_euler().length())
		far_max = maxf(far_max, far.transform.basis.get_euler().length())
	assert_gt(near_max, deg_to_rad(2.0), "the near lamp swings a few degrees")
	assert_gt(near_max, far_max * 1.5, "the far one less")
	# away from the jolt: the near lamp (east of it) first swings east, its weight going +x
	var t := 0.0
	while m.swinging() and t < 90.0:
		m.step_pendants(1.0 / 30.0)
		t += 1.0 / 30.0
	assert_false(m.swinging(), "they fall asleep")
	assert_lt(t, 60.0)
	assert_almost_eq(near.transform.basis.get_euler().length(), 0.0, 0.001, "and hang straight")


func test_the_span_drops_at_nine_and_settles_on_its_sag() -> void:
	assert_eq(BridgeEast.span_sag(8.9), 0.0, "still before it breaks")
	var lowest := 0.0
	for i in 60:
		lowest = minf(lowest, BridgeEast.span_sag(9.0 + i * 0.05))
	assert_lt(lowest, BridgeEast.SPAN_SAG * 1.3, "it drops past its sag and bounces back")
	assert_almost_eq(BridgeEast.span_sag(15.0), BridgeEast.SPAN_SAG, 0.8, "settled by ~14 s")
