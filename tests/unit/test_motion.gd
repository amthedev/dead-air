extends GutTest
## Motion (scripts/motion/motion.gd): the machines' shared motion, checked without a screen.

const DT := 1.0 / 60.0


## Steps a drive until it is exactly on its target and still; the time that took.
func _run_to(d: Motion.Drive, dt: float = DT, limit: float = 10.0) -> float:
	var t := 0.0
	while t < limit and not (d.x == d.target and d.v == 0.0):
		d.step(dt)
		t += dt
	return t


# ---------------------------------------------------------------- Drive

func test_drive_sets_off_without_a_jump() -> void:
	var d := Motion.Drive.new(90.0, 240.0)
	d.set_target(60.0)
	d.step(DT)
	assert_gt(d.v, 0.0)
	assert_true(absf(d.v) <= 240.0 / 60.0 + 1e-9, "after one frame it has only amax/60 of speed")
	assert_true(d.x < 0.1, "and has hardly moved")


func test_drive_never_exceeds_vmax_and_lands_without_overshoot() -> void:
	for to in [120.0, -75.0]:
		var d := Motion.Drive.new(90.0, 240.0)
		d.set_target(to)
		var top := 0.0
		var furthest := 0.0
		for _i in 240:
			d.step(DT)
			top = maxf(top, absf(d.v))
			furthest = maxf(furthest, d.x * signf(to))
		assert_true(top <= 90.0 + 1e-9, "top speed %f" % top)
		assert_almost_eq(top, 90.0, 0.01, "it does reach its cruise")
		assert_eq(d.x, to)
		assert_eq(d.v, 0.0)
		assert_true(furthest <= absf(to), "no overshoot")


func test_drive_move_time_matches_its_prediction() -> void:
	# long (cruises), short (never reaches vmax), backwards, and a harder brake than its pull
	var cases := [[90.0, 240.0, 240.0, 120.0], [90.0, 240.0, 240.0, 10.0], [70.0, 200.0, 200.0, -45.0], [90.0, 240.0, 480.0, 80.0]]
	for c: Array in cases:
		var d := Motion.Drive.new(c[0], c[1], c[2])
		var to: float = c[3]
		var predicted := d.time_to(to)
		var returned := d.set_target(to)
		assert_almost_eq(returned, predicted, 1e-9)
		var t := _run_to(d)
		assert_almost_eq(t, predicted, DT, "measured move %s" % [c])
	# the formulas themselves
	assert_almost_eq(Motion.Drive.new(90.0, 240.0).time_to(120.0), 120.0 / 90.0 + 90.0 / 240.0, 1e-9)
	assert_almost_eq(Motion.Drive.new(90.0, 240.0).time_to(10.0), 2.0 * sqrt(10.0 / 240.0), 1e-9)


func test_drive_retargeted_while_moving_stops_on_the_new_mark() -> void:
	var d := Motion.Drive.new(90.0, 240.0)
	d.set_target(90.0)
	for _i in 15:   # 0.25 s: going 60 deg/s at 7.5 deg
		d.step(DT)
	d.set_target(20.0)   # nearer: it can still stop there (7.5 deg of braking for 12.5 of room)
	var furthest := d.x
	var prev_v := d.v
	var worst_dv := 0.0
	for _i in 120:
		d.step(DT)
		furthest = maxf(furthest, d.x)
		worst_dv = maxf(worst_dv, absf(d.v - prev_v))
		prev_v = d.v
	assert_eq(d.x, 20.0)
	assert_true(furthest <= 20.0, "no overshoot past the new mark")
	assert_true(worst_dv <= 240.0 * DT + 1e-6, "never stopped dead")
	# sent back while going forward: it brakes, comes back and stops on the mark
	d.set_target(90.0)
	for _i in 30:
		d.step(DT)
	d.set_target(-10.0)
	prev_v = d.v
	worst_dv = 0.0
	var lowest := d.x
	for _i in 240:
		d.step(DT)
		lowest = minf(lowest, d.x)
		worst_dv = maxf(worst_dv, absf(d.v - prev_v))
		prev_v = d.v
	assert_eq(d.x, -10.0)
	assert_true(lowest >= -10.0, "no overshoot going back")
	assert_true(worst_dv <= 240.0 * DT + 1e-6)


func test_drive_brakes_before_its_hard_stops() -> void:
	var d := Motion.Drive.new(90.0, 240.0, 240.0, -10.0, 50.0)
	var prev_v := 0.0
	var worst := 0.0
	var beyond := false
	for _i in 120:
		d.drive_velocity(90.0, DT)
		worst = maxf(worst, absf(d.v - prev_v) / DT)
		prev_v = d.v
		beyond = beyond or d.x > 50.0
	assert_false(beyond)
	assert_almost_eq(d.x, 50.0, 1e-6)
	assert_eq(d.v, 0.0)
	assert_true(worst <= 240.0 + 1e-6, "slowed in time, not stopped dead by the stop (%f)" % worst)
	# following something past the stop: the same
	var f := Motion.Drive.new(90.0, 240.0, 240.0, -10.0, 50.0)
	prev_v = 0.0
	worst = 0.0
	for i in 180:
		f.follow(minf(80.0, (i + 1) * DT * 60.0), DT)
		worst = maxf(worst, absf(f.v - prev_v) / DT)
		prev_v = f.v
	assert_almost_eq(f.x, 50.0, 1e-6)
	assert_true(worst <= 240.0 * 1.5 + 1e-6)


func test_drive_sync_arrives_together() -> void:
	var a := Motion.Drive.new(90.0, 240.0)
	var b := Motion.Drive.new(70.0, 200.0)
	var c := Motion.Drive.new(160.0, 400.0)
	var drives := [a, b, c]
	var t := Motion.Drive.sync(drives, [80.0, -25.0, 7.0])
	assert_almost_eq(t, a.time_to(80.0), 1e-9, "the slowest sets the time")
	var arrived := [-1, -1, -1]
	for frame in 120:
		for i in 3:
			var d: Motion.Drive = drives[i]
			d.step(DT)
			if arrived[i] < 0 and d.x == d.target and d.v == 0.0:
				arrived[i] = frame + 1
	assert_eq(arrived[0], arrived[1])
	assert_eq(arrived[0], arrived[2])
	assert_almost_eq(arrived[0] * DT, t, DT)


func test_drive_moves_the_same_at_any_frame_rate() -> void:
	var mids := []
	var ends := []
	for dt: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]:
		var d := Motion.Drive.new(90.0, 240.0)
		d.set_target(100.0)
		for _i in roundi(0.5 / dt):
			d.step(dt)
		mids.append([d.x, d.v])
		for _i in roundi(1.0 / dt):
			d.step(dt)
		ends.append([d.x, d.v])
	for i in [1, 2]:
		assert_almost_eq(float(mids[i][0]), float(mids[0][0]), 0.01)
		assert_almost_eq(float(mids[i][1]), float(mids[0][1]), 0.05)
		assert_eq(float(ends[i][0]), 100.0)
		assert_eq(float(ends[i][1]), 0.0)
	assert_almost_eq(float(mids[0][0]), 0.5 * 240.0 * 0.375 * 0.375 + 90.0 * 0.125, 0.01)


func test_drive_follow_tracks_a_moving_target() -> void:
	var d := Motion.Drive.new(90.0, 240.0)
	var worst := 0.0
	for i in 240:
		var t := (i + 1) * DT
		var goal := 30.0 * sin(TAU * 0.4 * t)   # up to 75 deg/s and 190 deg/s²
		d.follow(goal, DT)
		if t > 0.5:
			worst = maxf(worst, absf(d.x - goal))
	assert_lt(worst, 0.25, "caught up from rest within 0.5 s, then on it")
	# let go of it: it settles on where it was last sent
	var last := d.target
	_run_to(d)
	assert_eq(d.x, last)


func test_drive_velocity_mode_spins_up_and_down() -> void:
	var d := Motion.Drive.new(360.0, 90.0, 180.0)
	for _i in 60:
		d.drive_velocity(360.0, DT)
	assert_almost_eq(d.v, 90.0, 0.01, "1 s at 90 deg/s²")
	assert_gt(d.effort(), 0.25)
	for _i in 180:
		d.drive_velocity(360.0, DT)
	assert_almost_eq(d.v, 360.0, 0.01, "full speed after 4 s")
	assert_almost_eq(d.effort(), 1.0, 0.01)
	for _i in 60:
		d.drive_velocity(0.0, DT)
	assert_almost_eq(d.v, 180.0, 0.01, "braking at 180 deg/s²")
	for _i in 60:
		d.drive_velocity(0.0, DT)
	assert_eq(d.v, 0.0)
	assert_gt(d.effort(), 0.5, "the frame it stops in it is still braking hard")
	d.drive_velocity(0.0, DT)
	assert_almost_eq(d.effort(), 0.0, 1e-9, "stopped, it does no work")


func test_drive_is_knocked_and_comes_back() -> void:
	var d := Motion.Drive.new(90.0, 240.0)
	d.set_target(30.0)
	_run_to(d)
	d.kick(40.0)
	d.step(DT)
	assert_gt(d.x, 30.0)
	_run_to(d)
	assert_eq(d.x, 30.0)


# ---------------------------------------------------------------- Spring

func test_spring_settles_to_its_goal() -> void:
	var s := Motion.Spring.new(3.0, 0.7)
	s.goal = 1.0
	for _i in 180:
		s.step(DT)
	assert_almost_eq(s.x, 1.0, 1e-4)
	assert_almost_eq(s.v, 0.0, 1e-3)


func test_spring_overshoot_matches_zeta() -> void:
	var s := Motion.Spring.new(2.0, 0.58)
	s.goal = 1.0
	var peak := 0.0
	for _i in 120:
		s.step(DT)
		peak = maxf(peak, s.x)
	assert_almost_eq(peak - 1.0, exp(-PI * 0.58 / sqrt(1.0 - 0.58 * 0.58)), 0.003)
	assert_almost_eq(peak - 1.0, 0.10, 0.01, "about 10 %")


func test_spring_hits_its_stop_once_at_the_right_speed() -> void:
	var s := Motion.Spring.new(2.0, 0.0, -INF, 0.8, 0.0)
	s.goal = 1.0
	var hits := []
	s.hit_stop.connect(func(speed: float, side: int) -> void: hits.append([speed, side]))
	for _i in 120:
		s.step(DT)
	assert_eq(hits.size(), 1)
	var expected := TAU * 2.0 * sqrt(1.0 - 0.2 * 0.2)   # undamped from rest at 0 to 0.8 (goal 1)
	assert_almost_eq(float(hits[0][0]), expected, expected * 0.01)
	assert_eq(int(hits[0][1]), 1)
	assert_eq(s.x, 0.8)
	assert_eq(s.v, 0.0)


func test_spring_resting_on_a_stop_does_not_chatter() -> void:
	var s := Motion.Spring.new(4.0, 0.3, -INF, 1.0)
	s.goal = 1.6
	var hits := []
	var t := [0.0]
	s.hit_stop.connect(func(speed: float, _side: int) -> void: hits.append([t[0], speed]))
	for _i in 300:
		t[0] += DT
		s.step(DT)
	assert_between(hits.size(), 1, 4, "a few bounces, then it rests")
	assert_lt(float(hits[hits.size() - 1][0]), 1.0, "nothing after it has come to rest")
	for i in range(1, hits.size()):
		assert_lt(float(hits[i][1]), float(hits[i - 1][1]), "each bounce softer")
	assert_eq(s.x, 1.0)
	assert_eq(s.v, 0.0)
	s.goal = 0.5   # and it leaves the stop when the goal does
	s.step(DT)
	assert_lt(s.x, 1.0)


func test_spring_is_stable_at_a_long_step() -> void:
	var a := Motion.Spring.new(8.0, 0.4)
	var b := Motion.Spring.new(8.0, 0.4)
	a.goal = 1.0
	b.goal = 1.0
	for _i in 10:
		a.step(0.1)
	for _i in 60:
		b.step(1.0 / 60.0)
	assert_almost_eq(a.x, b.x, 1e-6)
	assert_almost_eq(a.x, 1.0, 1e-3)
	var c := Motion.Spring.new(40.0, 0.1)
	c.goal = 1.0
	c.step(1.0)
	assert_true(absf(c.x) < 2.0, "a whole second in one step does not blow up")


func test_spring3_settles_and_hits_its_box() -> void:
	var s := Motion.Spring3.new(3.0, 1.0, Vector3(-1, -1, -1), Vector3(1, 0.5, 1), 0.0)
	var sides := []
	s.hit_stop.connect(func(_speed: float, side: int) -> void: sides.append(side))
	s.goal = Vector3(0.3, 0.9, -0.4)
	s.kick(Vector3(0, 0, 0))
	for _i in 180:
		s.step(DT)
	assert_almost_eq(s.x.x, 0.3, 1e-4)
	assert_almost_eq(s.x.z, -0.4, 1e-4)
	assert_eq(s.x.y, 0.5)
	assert_eq(sides, [2], "the y stop, once")


# ---------------------------------------------------------------- Pendulum

func test_pendulum_period_matches_its_length() -> void:
	var p := Motion.Pendulum.new(1.0)
	p.push(Vector3(1, 0, 0), 0.3)
	var crossings := []
	var prev := 0.0
	var t := 0.0
	for _i in 720:
		var a := p.step(DT).x
		t += DT
		if prev != 0.0 and signf(a) != signf(prev):
			crossings.append(t - DT * a / (a - prev))
		prev = a
	assert_gt(crossings.size(), 8)
	var period := 2.0 * (float(crossings[crossings.size() - 1]) - float(crossings[0])) / (crossings.size() - 1)
	var expected := TAU * sqrt(1.0 / Motion.GRAVITY)
	assert_almost_eq(period, expected, expected * 0.02)


func test_pendulum_swing_dies_away_and_it_sleeps() -> void:
	var p := Motion.Pendulum.new(0.5, 10.0)
	p.push(Vector3(0, 0, 1), 0.05)
	var early := 0.0
	var later := 0.0
	for i in 600:
		var a := p.step(DT)
		if i < 60:
			early = maxf(early, a.length())
		elif i >= 540:
			later = maxf(later, a.length())
	assert_gt(early, 0.0)
	assert_lt(later, early * 0.5, "it decays")
	for _i in 1800:
		p.step(DT)
	assert_true(p.asleep())
	assert_eq(p.step(DT), Vector2.ZERO)
	assert_eq(p.basis(), Basis.IDENTITY)
	p.push(Vector3(1, 0, 0), 0.05)   # a knock wakes it
	assert_false(p.asleep())


func test_pendulum_push_tilts_it_the_way_it_is_pushed() -> void:
	var p := Motion.Pendulum.new(1.0)
	p.push(Vector3(1, 0, 1), 0.2)
	for _i in 6:   # 0.1 s, well inside a quarter swing
		p.step(DT)
	var a := p.angle
	assert_gt(a.x, 0.0)
	assert_almost_eq(a.x, a.y, 1e-6)
	var bob := p.basis() * Vector3.DOWN
	assert_gt(bob.x, 0.0)
	assert_gt(bob.z, 0.0)
	assert_almost_eq(bob.x, bob.z, 1e-5)
	assert_lt(bob.y, 0.0)


func test_pendulum_is_driven_by_its_pivot() -> void:
	var p := Motion.Pendulum.new(1.0)
	for _i in 18:   # the pivot speeds up along +x for 0.3 s
		p.step(DT, Vector3(2.0, 0.0, 0.0))
	assert_false(p.asleep())
	assert_lt(p.angle.x, -0.05, "what hangs is left behind")
	assert_almost_eq(p.angle.y, 0.0, 1e-9)


# ---------------------------------------------------------------- Breakaway

func test_breakaway_strains_then_gives_with_a_jolt() -> void:
	var b := Motion.Breakaway.new(0.6, 12.0, 0.15)
	var gave := []
	var t := [0.0]
	b.gave.connect(func() -> void: gave.append(t[0]))
	b.start()
	var strain_before := 0.0
	var trembled := 0.0
	var results := {}
	for i in 60:
		t[0] += DT
		var r := b.step(DT)
		results[i] = r
		if gave.is_empty():
			assert_eq(float(r["k"]), 0.0, "nothing moves while it holds")
			strain_before = float(r["strain"])
			trembled = maxf(trembled, absf(float(r["tremble"])))
	assert_eq(gave.size(), 1)
	assert_almost_eq(float(gave[0]), 0.6, DT)
	assert_almost_eq(strain_before, 1.0, 1e-9, "straining hard up to the moment it gives")
	assert_gt(trembled, 0.3)
	var after: Dictionary = results[int(round((0.6 + 0.1) / DT)) - 1]
	assert_eq(float(after["strain"]), 0.0, "the strain lets go as it gives")
	var caught: Dictionary = results[int(round((0.6 + 0.15) / DT))]
	assert_eq(float(caught["k"]), 1.0)
	assert_eq(float(caught["offset"]), 12.0)
	assert_true(b.done())


# ---------------------------------------------------------------- Detent

func test_detent_clicks_once_per_notch_crossed() -> void:
	var d := Motion.Drive.new(90.0, 360.0)
	var det := Motion.Detent.new(d, 15.0)
	var clicks := []
	det.clicked.connect(func(i: int) -> void: clicks.append(i))
	d.set_target(60.0)
	for _i in 120:
		det.step(DT)
	assert_eq(d.x, 60.0)
	assert_eq(clicks, [1, 2, 3, 4])
	clicks.clear()
	d.set_target(0.0)
	for _i in 120:
		det.step(DT)
	assert_eq(d.x, 0.0)
	assert_eq(clicks, [3, 2, 1, 0])


func test_detent_released_knob_settles_into_a_notch() -> void:
	var d := Motion.Drive.new(90.0, 360.0)
	var det := Motion.Detent.new(d, 15.0)
	var clicks := []
	det.clicked.connect(func(i: int) -> void: clicks.append(i))
	d.set_target(40.0)   # past the hump between 30 and 45
	for _i in 120:
		det.step(DT)
	assert_eq(d.x, 40.0, "held, the motor beats the notch")
	det.release()
	for _i in 180:
		det.step(DT)
	assert_eq(d.x, 45.0)
	assert_eq(d.v, 0.0)
	assert_eq(clicks, [1, 2, 3])


func test_detent_toggle_snaps_over_centre() -> void:
	var d := Motion.Drive.new(200.0, 2000.0, 2000.0, -30.0, 30.0)
	d.x = -30.0
	d.target = -30.0
	var det := Motion.Detent.new(d, 0.0, 0.5, [-30.0, 30.0])
	var clicks := []
	det.clicked.connect(func(i: int) -> void: clicks.append(i))
	d.set_target(-5.0)   # pushed, but not past the centre
	for _i in 60:
		det.step(DT)
	assert_eq(d.x, -5.0)
	det.release()
	for _i in 60:
		det.step(DT)
	assert_eq(d.x, -30.0, "let go before the centre it falls back")
	clicks.clear()
	d.set_target(5.0)   # just past the centre
	for _i in 60:
		det.step(DT)
	assert_eq(d.x, 5.0)
	assert_eq(clicks, [])
	det.release()
	var t := 0.0
	while d.x != 30.0 and t < 1.0:
		det.step(DT)
		t += DT
	assert_eq(d.x, 30.0, "let go past the centre it snaps to the far side")
	assert_eq(clicks, [1])
	assert_gt(det.last_speed, 50.0, "and arrives with a snap")
	assert_lt(t, 0.5)


func test_detent_turned_by_hand_clicks_and_settles() -> void:
	for dt: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]:
		var d := Motion.Drive.new(120.0, 600.0)
		var det := Motion.Detent.new(d, 15.0)
		var clicks := []
		det.clicked.connect(func(i: int) -> void: clicks.append(i))
		var t := 0.0
		while t < 1.0:   # a hand turns it 50 deg over a second
			t += dt
			d.follow(50.0 * Motion.ease_cos(t), dt)
			det.step(dt)
		assert_eq(clicks, [1, 2, 3], "at %f" % dt)
		assert_almost_eq(d.x, 50.0, 1.0, "the notch only ripples the turn")
		det.release()
		for _i in roundi(1.0 / dt):
			det.step(dt)
		assert_eq(d.x, 45.0, "let go, it falls into the nearest notch")
		assert_eq(d.v, 0.0)
		assert_eq(clicks, [1, 2, 3], "without clicking 3 again")


# ---------------------------------------------------------------- state

func test_state_round_trips_for_each_kind() -> void:
	var a := Motion.Drive.new(90.0, 240.0, 300.0, -50.0, 120.0)
	a.set_target(100.0, 3.0)
	for _i in 20:
		a.step(DT)
	a.set_target(10.0)
	var b := Motion.Drive.new(90.0, 240.0, 300.0, -50.0, 120.0)
	b.set_state(a.get_state().duplicate(true))
	assert_eq(b.step(DT), a.step(DT))
	assert_eq(b.v, a.v)

	var f := Motion.Drive.new(90.0, 240.0)
	f.follow(5.0, DT)
	f.follow(7.0, DT)
	var g := Motion.Drive.new(90.0, 240.0)
	g.set_state(f.get_state().duplicate(true))
	assert_eq(g.follow(9.0, DT), f.follow(9.0, DT))

	var s := Motion.Spring.new(4.0, 0.3, -INF, 1.0)
	s.goal = 1.6
	for _i in 9:
		s.step(DT)
	var s2 := Motion.Spring.new(4.0, 0.3, -INF, 1.0)
	s2.set_state(s.get_state().duplicate(true))
	assert_eq(s2.step(DT), s.step(DT))
	assert_eq(s2.v, s.v)

	var v := Motion.Spring3.new(3.0, 0.5)
	v.goal = Vector3(1, 2, 3)
	for _i in 7:
		v.step(DT)
	var v2 := Motion.Spring3.new(3.0, 0.5)
	v2.set_state(v.get_state().duplicate(true))
	assert_eq(v2.step(DT), v.step(DT))

	var p := Motion.Pendulum.new(0.8)
	p.push(Vector3(1, 0, -0.5), 0.2)
	for _i in 13:
		p.step(DT)
	var p2 := Motion.Pendulum.new(0.8)
	p2.set_state(p.get_state().duplicate(true))
	assert_eq(p2.step(DT, Vector3(0.3, 0, 0)), p.step(DT, Vector3(0.3, 0, 0)))

	var k := Motion.Breakaway.new(0.5, 10.0, 0.2)
	k.start()
	for _i in 25:
		k.step(DT)
	var k2 := Motion.Breakaway.new(0.5, 10.0, 0.2)
	k2.set_state(k.get_state().duplicate(true))
	assert_eq(k2.step(DT), k.step(DT))

	var dd := Motion.Drive.new(90.0, 360.0)
	var det := Motion.Detent.new(dd, 15.0)
	dd.set_target(40.0)
	for _i in 60:
		det.step(DT)
	det.release()
	for _i in 5:
		det.step(DT)
	var dd2 := Motion.Drive.new(90.0, 360.0)
	var det2 := Motion.Detent.new(dd2, 15.0)
	det2.set_state(det.get_state().duplicate(true))
	assert_eq(det2.step(DT), det.step(DT))
	assert_eq(dd2.v, dd.v)
	# and a state is plain JSON
	for state: Dictionary in [a.get_state(), s.get_state(), v.get_state(), p.get_state(), k.get_state(), det.get_state()]:
		var text := JSON.stringify(state)
		assert_false(text.contains("inf") or text.contains("nan"), text)


# ---------------------------------------------------------------- helpers

func test_helpers() -> void:
	assert_eq(Motion.ease_cos(0.0), 0.0)
	assert_almost_eq(Motion.ease_cos(0.5), 0.5, 1e-12)
	assert_eq(Motion.ease_cos(1.0), 1.0)
	assert_almost_eq(Motion.thud_db(0.5), -2.0, 1e-9)
	assert_almost_eq(Motion.thud_db(0.22), linear_to_db(0.22 / 0.5) - 2.0, 1e-9)
	assert_eq(Motion.thud_db(0.0), -24.0)
	assert_true(Motion.crossed(0.9, 1.0, 1.0))
	assert_true(Motion.crossed(1.2, 0.8, 1.0))
	assert_false(Motion.crossed(1.0, 1.2, 1.0), "leaving the mark is no contact")
	assert_false(Motion.crossed(0.2, 0.8, 1.0))
