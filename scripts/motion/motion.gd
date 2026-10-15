class_name Motion
extends RefCounted
## How the machines move, one implementation for all of them (docs/ACABAMENTO.md: nothing starts or
## stops dead, what is seized strains and then gives with a jolt, the sound comes in the frame of
## contact). Pure maths: no nodes and no randomness, so the same steps give the same motion and a
## capture or a loaded save replays it exactly. Every `step(dt)` sub-steps at no more than SUB_DT:
## a long frame stays stable and the motion is the same at any frame rate.
##   Drive      a motor: speeds up, cruises and brakes onto a mark (arm joints, levers, reels, doors)
##   Spring     a damped spring with end stops (a needle, a pen, a lever's return); Spring3 in 3-D
##   Pendulum   something hanging that swings (a pendant lamp, a cable, a held load)
##   Breakaway  something seized: it strains, then gives with a jolt (a valve, a stiff breaker)
##   Detent     notches or an over-centre snap on a Drive (a knob's clicks, a toggle)
## A state (get_state) holds only numbers, bools and arrays of them: it goes into a save's JSON.

const SUB_DT := 1.0 / 240.0
const GRAVITY := 9.81


## The robot's default ease (u 0..1 -> 0..1): sets off and arrives with no speed.
static func ease_cos(u: float) -> float:
	return 0.5 - 0.5 * cos(PI * clampf(u, 0.0, 1.0))


## A knock's level from how fast it hit (the shutter's thud on its stop): `ref` is -2 dB, and it is
## never quieter than `floor_db`.
static func thud_db(speed: float, ref: float = 0.5, floor_db: float = -24.0) -> float:
	return maxf(linear_to_db(absf(speed) / ref) - 2.0, floor_db)


## The contact gate: going from `prev` to `now` reached or passed `mark`, from either side (leaving
## it does not count).
static func crossed(prev: float, now: float, mark: float) -> bool:
	return (prev < mark and now >= mark) or (prev > mark and now <= mark)


## The robot's strain tremble at `t` seconds (about -1..1): fixed sines, so it replays the same.
static func tremble(t: float) -> float:
	return (sin(t * TAU * 11.3) + 0.6 * sin(t * TAU * 17.1 + 1.3) + 0.35 * sin(t * TAU * 6.7 + 0.4)) / 1.95


static func _substeps(dt: float) -> int:
	return maxi(1, ceili(dt / SUB_DT - 1e-6))


## The fastest something going `v` towards a mark `room` away may be going at the end of a sub-step
## of `h` and still stop on the mark braking at `b` (exact for a sub-step's constant acceleration:
## braking along it, it stops on the mark to the float).
static func _stop_speed(room: float, v: float, b: float, h: float) -> float:
	if is_inf(room) or b <= 0.0:
		return INF
	var s := b * b * h * h + 8.0 * b * maxf(room - v * h * 0.5, 0.0)
	return maxf((sqrt(s) - b * h) * 0.5, 0.0)


## A speed `v` brought towards `want` over `h`: speeding up at `a`; slowing, or reversing (through a
## stop first), at `b`.
static func _approach(v: float, want: float, a: float, b: float, h: float) -> float:
	if v * want < 0.0:
		return move_toward(v, 0.0, b * h)
	if absf(want) > absf(v):
		return move_toward(v, want, a * h)
	return move_toward(v, want, b * h)


## How long a trapezoidal move takes over `e` starting at speed `v0` (top speed `vl`, accelerating
## at `a`, braking at `b`; going the wrong way, or too fast to stop on the mark, it brakes at
## `b_full`). From rest with a == b: e/vl + vl/a, or 2·√(e/a) for a short move.
static func _profile_time(e: float, v0: float, vl: float, a: float, b: float, b_full: float) -> float:
	if e < 0.0:
		e = -e
		v0 = -v0
	var t := 0.0
	if v0 < 0.0:   # going the wrong way: it stops first
		if b_full <= 0.0:
			return INF
		t = -v0 / b_full
		e += v0 * v0 / (2.0 * b_full)
		v0 = 0.0
	if e <= 0.0 and v0 <= 0.0:
		return t
	if v0 * v0 > 2.0 * b_full * e:   # too fast to stop on it: past it, stopped, and back
		if b_full <= 0.0:
			return INF
		return t + v0 / b_full + _profile_time(v0 * v0 / (2.0 * b_full) - e, 0.0, vl, a, b, b_full)
	if v0 > 0.0:
		b = maxf(b, v0 * v0 / (2.0 * e))
	if vl <= 0.0 or a <= 0.0 or b <= 0.0:
		return INF
	if v0 > vl:   # slows to its top speed, cruises, brakes
		return t + (v0 - vl) / b + (e - v0 * v0 / (2.0 * b)) / vl + vl / b
	var vp := minf(vl, sqrt((2.0 * a * b * e + b * v0 * v0) / (a + b)))
	var cruise := maxf(e - (vp * vp - v0 * v0) / (2.0 * a) - vp * vp / (2.0 * b), 0.0)
	return t + (vp - v0) / a + cruise / vp + vp / b


## The exact damped spring over `h` (angular frequency `w`, damping ratio `zeta`), as the matrix that
## takes (offset from the goal, speed) to the same `h` later: stable at any step.
static func _spring_matrix(w: float, zeta: float, h: float) -> PackedFloat64Array:
	if w <= 0.0:
		return PackedFloat64Array([1.0, h, 0.0, 1.0])
	if absf(zeta - 1.0) < 1e-4:
		var e := exp(-w * h)
		return PackedFloat64Array([e * (1.0 + w * h), e * h, -e * w * w * h, e * (1.0 - w * h)])
	if zeta < 1.0:
		var wd := w * sqrt(1.0 - zeta * zeta)
		var e := exp(-zeta * w * h)
		var c := cos(wd * h)
		var s := sin(wd * h)
		return PackedFloat64Array([e * (c + zeta * w * s / wd), e * s / wd, -e * w * w * s / wd, e * (c - zeta * w * s / wd)])
	var r := sqrt(zeta * zeta - 1.0)
	var r1 := -w * (zeta - r)
	var r2 := -w * (zeta + r)
	var e1 := exp(r1 * h)
	var e2 := exp(r2 * h)
	var d := r2 - r1
	return PackedFloat64Array([(r2 * e1 - r1 * e2) / d, (e2 - e1) / d, r1 * r2 * (e1 - e2) / d, (r2 * e2 - r1 * e1) / d])


## One sub-step of one spring axis between its stops: [x, v, resting side, speed it hit a stop at
## (-1: none heard), side hit]. On a stop it bounces back with `restitution`; a bounce the spring
## would cancel at once, or one slower than `rest_speed`, rests on the stop instead (no chatter), and
## it stays there while the spring presses it in.
static func _spring_axis(x: float, v: float, goal: float, lo: float, hi: float, resting: int,
		m: PackedFloat64Array, w2: float, restitution: float, rest_speed: float) -> PackedFloat64Array:
	if resting != 0:
		var on := hi if resting > 0 else lo
		if (goal - on) * resting >= 0.0 and v * resting >= 0.0:
			return PackedFloat64Array([on, 0.0, resting, -1.0, 0.0])
	var y := x - goal
	var nx := goal + m[0] * y + m[1] * v
	var nv := m[2] * y + m[3] * v
	var side := 1 if nx > hi else (-1 if nx < lo else 0)
	if side == 0:
		return PackedFloat64Array([nx, nv, 0.0, -1.0, 0.0])
	var stop := hi if side > 0 else lo
	var f := clampf((stop - x) / (nx - x), 0.0, 1.0) if nx != x else 1.0
	var speed := absf(lerpf(v, nv, f))
	var heard := speed if speed > rest_speed else -1.0
	var bounce := restitution * speed
	var push := maxf(w2 * (goal - stop) * side, 0.0)
	if bounce <= maxf(rest_speed, 2.0 * push * SUB_DT):
		return PackedFloat64Array([stop, 0.0, side, heard, side])
	return PackedFloat64Array([stop, -side * bounce, 0.0, heard, side])


## A motor on one axis (degrees, metres, radians: any unit): it speeds up at `amax`, cruises at
## `vmax` and brakes at `brake` onto `target`, never into its stops `lo`/`hi`. Call one of step,
## follow or drive_velocity each frame.
class Drive extends RefCounted:
	enum { MOVE, FOLLOW, VELOCITY, FREE }
	## A move stretched to arrive with others never scales its limits below this.
	const K_MIN := 0.001
	## How much speeding up or braking adds to effort (its share of amax).
	const EFFORT_STRAIN := 0.4
	## Following: the share of its brake it may use to close on the goal.
	const FOLLOW_CATCH := 0.5

	var vmax: float
	var amax: float
	var brake: float
	var lo: float
	var hi: float
	var x: float = 0.0
	var v: float = 0.0
	var target: float = 0.0
	var _vlim: float
	var _alim: float
	var _blim: float
	var _mode: int = MOVE
	var _goal_was: float = 0.0     # following: last frame's goal
	var _accel: float = 0.0        # the last step's acceleration (effort)

	func _init(p_vmax: float, p_amax: float, p_brake: float = p_amax, p_lo: float = -INF, p_hi: float = INF) -> void:
		vmax = p_vmax
		amax = p_amax
		brake = p_brake
		lo = p_lo
		hi = p_hi
		x = clampf(0.0, lo, hi)
		target = x
		_full()

	## Sends it to `to` (inside its stops); the move's time. With `arrive_in` it takes that long:
	## vmax scaled by k and amax and brake by k², so several drives set off and arrive together. One
	## already moving keeps enough brake to stop on the new mark (past it only when it cannot).
	func set_target(to: float, arrive_in: float = -1.0) -> float:
		target = clampf(to, lo, hi)
		_mode = MOVE
		var k := 1.0
		var natural := _time_with(1.0)
		if arrive_in > natural and natural > 0.0:
			if v == 0.0:
				k = maxf(natural / arrive_in, K_MIN)
			else:   # (moving, its time does not scale simply with k)
				var slow := K_MIN
				var fast := 1.0
				for _i in 40:
					var mid := (slow + fast) * 0.5
					if _time_with(mid) > arrive_in:
						slow = mid
					else:
						fast = mid
				k = fast
		var l := _limits(k)
		_vlim = l[0]
		_alim = l[1]
		_blim = l[2]
		return _time_with(k)

	## How long getting to `to` takes from here at the full limits: d/vmax + vmax/amax from rest, or
	## 2·√(d/amax) for a short move (when brake == amax).
	func time_to(to: float) -> float:
		return Motion._profile_time(clampf(to, lo, hi) - x, v, vmax, amax, brake, brake)

	## Speeds up, cruises and brakes onto the target (or coasts, released); where it is.
	func step(dt: float) -> float:
		if dt <= 0.0:
			return x
		if _mode == FOLLOW or _mode == VELOCITY:
			_mode = MOVE   # (it settles on where it was last sent, at its full limits)
		var n := Motion._substeps(dt)
		var h := dt / n
		var v0 := v
		for _i in n:
			_advance(h)
		_accel = (v - v0) / dt
		return x

	## Tracks a target that moves every frame (the jaws on a rim, a hand on a lever): the target's
	## own speed plus `k`·error, within vmax·boost and amax·boost (and brake·boost).
	func follow(to: float, dt: float, k: float = 10.0, boost: float = 1.5) -> float:
		if dt <= 0.0:
			return x
		to = clampf(to, lo, hi)
		var from := _goal_was if _mode == FOLLOW else to
		var speed := (to - from) / dt
		var n := Motion._substeps(dt)
		var h := dt / n
		var v0 := v
		var vm := vmax * boost
		var b := brake * boost
		for i in n:
			var e := lerpf(from, to, float(i) / n) - x   # (the goal now: against the end's, it led by a sub-step)
			# Catching up no faster than it can brake onto the goal with half its brake (the other half
			# is left for the goal's own changes of speed): no overshoot after a jump.
			var toward := (v - speed) * signf(e)
			var catch := signf(e) * minf(k * absf(e), Motion._stop_speed(absf(e), toward, b * FOLLOW_CATCH, h))
			var want := _room(clampf(speed + catch, -vm, vm), b, h)
			_move_at(Motion._approach(v, want, amax * boost, b, h), h)
		_goal_was = to
		target = to
		_mode = FOLLOW
		_full()
		_accel = (v - v0) / dt
		return x

	## Runs at a speed (a reel, the chassis, a beacon): towards `want` at amax, slowing at brake,
	## and braking in time for its stops. Its target becomes where it would stop.
	func drive_velocity(want: float, dt: float) -> float:
		if dt <= 0.0:
			return x
		var speed := clampf(want, -vmax, vmax)
		var n := Motion._substeps(dt)
		var h := dt / n
		var v0 := v
		for _i in n:
			_move_at(Motion._approach(v, _room(speed, brake, h), amax, brake, h), h)
		_mode = VELOCITY
		_full()
		target = clampf(x + v * absf(v) / (2.0 * brake), lo, hi) if brake > 0.0 else x
		_accel = (v - v0) / dt
		return x

	## A knock from outside (`dv` in its units per second): the motor catches it and comes back.
	func kick(dv: float) -> void:
		v += dv

	## The motor lets go: it coasts to a stop on its own friction (brake), or a Detent takes it.
	func release() -> void:
		_mode = FREE

	## How hard the motor works, 0..1: its speed against vmax, plus the strain of speeding up or
	## braking (the robot's motor_level was the speed alone). Released, nothing.
	func effort() -> float:
		if _mode == FREE or vmax <= 0.0 or amax <= 0.0:
			return 0.0
		return clampf(absf(v) / vmax + EFFORT_STRAIN * absf(_accel) / amax, 0.0, 1.0)

	## On its target and nearly still (the robot's _arrived).
	func settled(eps: float = 0.3, veps: float = 3.0) -> bool:
		return absf(target - x) <= eps and absf(v) <= veps

	## Sends each drive to its target so that all arrive at once; the time.
	static func sync(drives: Array, targets: Array) -> float:
		var longest := 0.0
		for i in drives.size():
			longest = maxf(longest, (drives[i] as Drive).time_to(float(targets[i])))
		for i in drives.size():
			(drives[i] as Drive).set_target(float(targets[i]), longest)
		return longest

	func get_state() -> Dictionary:
		return {"x": x, "v": v, "target": target, "vlim": _vlim, "alim": _alim, "blim": _blim,
			"mode": _mode, "goal_was": _goal_was, "accel": _accel}

	func set_state(d: Dictionary) -> void:
		x = float(d.get("x", x))
		v = float(d.get("v", 0.0))
		target = float(d.get("target", x))
		_vlim = float(d.get("vlim", vmax))
		_alim = float(d.get("alim", amax))
		_blim = float(d.get("blim", brake))
		_mode = int(d.get("mode", MOVE))
		_goal_was = float(d.get("goal_was", target))
		_accel = float(d.get("accel", 0.0))

	func _full() -> void:
		_vlim = vmax
		_alim = amax
		_blim = brake

	## The limits of a move scaled by `k` (top speed, acceleration, brake): moving towards the mark,
	## at least enough brake to stop on it.
	func _limits(k: float) -> PackedFloat64Array:
		var b := brake * k * k
		var e := target - x
		if v * e > 0.0:
			b = clampf(v * v / (2.0 * absf(e)), b, brake)
		return PackedFloat64Array([vmax * k, amax * k * k, b])

	func _time_with(k: float) -> float:
		var l := _limits(k)
		return Motion._profile_time(target - x, v, l[0], l[1], l[2], brake)

	## One sub-step: onto the target (or coasting, released).
	func _advance(h: float) -> void:
		if _mode == FREE:
			_move_at(move_toward(v, 0.0, brake * h), h)
			return
		var e := target - x
		if e == 0.0 and v == 0.0:
			return
		var dir := signf(e) if e != 0.0 else -signf(v)
		var gap := absf(e)
		var vd := v * dir   # its speed towards the mark
		var nv: float
		if vd < 0.0:   # going the wrong way (knocked, or sent back): it brakes at once
			nv = vd + brake * h
			if nv > 0.0:   # stopped inside this sub-step: the rest of it sets back off towards the mark
				var left_h := nv / brake
				nv = minf(_alim * left_h, minf(_vlim, Motion._stop_speed(gap, 0.0, _blim, left_h)))
		else:
			var b := _blim
			if vd > 0.0:   # enough brake to stop on the mark from where it is (past it only beyond brake)
				b = clampf(vd * vd / (2.0 * gap), _blim, brake)
			var want := minf(_vlim, Motion._stop_speed(gap, vd, b, h))
			nv = minf(vd + _alim * h, want) if want >= vd else maxf(vd - b * h, want)
		var nx := x + (vd + nv) * 0.5 * h * dir
		var left := (target - nx) * dir
		if nv <= brake * h * 1.5 and (left <= 0.0 or left <= 1e-9 * (1.0 + absf(target))):
			x = target   # on the mark in this sub-step, slowly: it is there
			v = 0.0
			return
		x = nx
		v = nv * dir
		_stops()

	## `want` slowed so that it can still stop before the stop it heads for, braking at `b`.
	func _room(want: float, b: float, h: float) -> float:
		if want > 0.0:
			return minf(want, Motion._stop_speed(hi - x, v, b, h))
		if want < 0.0:
			return maxf(want, -Motion._stop_speed(x - lo, -v, b, h))
		return want

	func _move_at(nv: float, h: float) -> void:
		x += (v + nv) * 0.5 * h
		v = nv
		_stops()

	func _stops() -> void:
		if x > hi:
			x = hi
			v = minf(v, 0.0)
		elif x < lo:
			x = lo
			v = maxf(v, 0.0)


## A damped spring towards `goal` (`freq_hz` its natural frequency, `zeta` its damping ratio: 1 just
## does not overshoot, 0.58 overshoots about 10 %) between end stops `lo`/`hi`. Solved exactly at
## each sub-step, so it is stable at any dt.
class Spring extends RefCounted:
	## Emitted on the sub-step it reaches a stop (side -1 the low one, 1 the high one), with how fast
	## it hit: the knock, in that frame.
	signal hit_stop(speed: float, side: int)

	var freq_hz: float
	var zeta: float
	var lo: float
	var hi: float
	var restitution: float
	## Slower than this it meets a stop without a sound and rests on it (by default 0.5 % of its
	## natural speed over its travel, or over 1 unit when it has not two stops).
	var rest_speed: float
	var x: float = 0.0
	var v: float = 0.0
	var goal: float = 0.0
	var _resting: int = 0
	var _m := PackedFloat64Array()
	var _mh: float = -1.0
	var _mw: float = -1.0
	var _mz: float = -1.0

	func _init(p_freq_hz: float, p_zeta: float, p_lo: float = -INF, p_hi: float = INF, p_restitution: float = 0.3) -> void:
		freq_hz = p_freq_hz
		zeta = p_zeta
		lo = p_lo
		hi = p_hi
		restitution = p_restitution
		var span := hi - lo
		rest_speed = 0.005 * TAU * freq_hz * (span if is_finite(span) else 1.0)
		x = clampf(0.0, lo, hi)
		goal = x

	func step(dt: float) -> float:
		if dt <= 0.0:
			return x
		var n := Motion._substeps(dt)
		var w := TAU * freq_hz
		var m := _matrix(w, dt / n)
		for _i in n:
			var r := Motion._spring_axis(x, v, goal, lo, hi, _resting, m, w * w, restitution, rest_speed)
			x = r[0]
			v = r[1]
			_resting = int(r[2])
			if r[3] >= 0.0:
				hit_stop.emit(r[3], int(r[4]))
		return x

	func kick(dv: float) -> void:
		v += dv

	## Puts it at `to`, still, with its goal there.
	func snap_to(to: float) -> void:
		x = clampf(to, lo, hi)
		goal = x
		v = 0.0
		_resting = 0

	func get_state() -> Dictionary:
		return {"x": x, "v": v, "goal": goal, "resting": _resting}

	func set_state(d: Dictionary) -> void:
		x = float(d.get("x", x))
		v = float(d.get("v", 0.0))
		goal = float(d.get("goal", x))
		_resting = int(d.get("resting", 0))

	func _matrix(w: float, h: float) -> PackedFloat64Array:
		if h != _mh or w != _mw or zeta != _mz:
			_m = Motion._spring_matrix(w, maxf(zeta, 0.0), h)
			_mh = h
			_mw = w
			_mz = zeta
		return _m


## Spring in 3-D: each axis a Spring of its own (the same frequency and damping) inside the box
## `lo`..`hi`. hit_stop's side is ±1, ±2, ±3 for the x, y, z stops.
class Spring3 extends RefCounted:
	signal hit_stop(speed: float, side: int)

	var freq_hz: float
	var zeta: float
	var lo: Vector3
	var hi: Vector3
	var restitution: float
	var rest_speed: float
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var goal := Vector3.ZERO
	var _resting := Vector3i.ZERO
	var _m := PackedFloat64Array()
	var _mh: float = -1.0
	var _mw: float = -1.0
	var _mz: float = -1.0

	func _init(p_freq_hz: float, p_zeta: float, p_lo: Vector3 = Vector3(-INF, -INF, -INF),
			p_hi: Vector3 = Vector3(INF, INF, INF), p_restitution: float = 0.3) -> void:
		freq_hz = p_freq_hz
		zeta = p_zeta
		lo = p_lo
		hi = p_hi
		restitution = p_restitution
		var span := INF
		for a in 3:
			if is_finite(hi[a] - lo[a]):
				span = minf(span, hi[a] - lo[a])
		rest_speed = 0.005 * TAU * freq_hz * (span if is_finite(span) else 1.0)
		x = Vector3.ZERO.clamp(lo, hi)
		goal = x

	func step(dt: float) -> Vector3:
		if dt <= 0.0:
			return x
		var n := Motion._substeps(dt)
		var w := TAU * freq_hz
		var h := dt / n
		if h != _mh or w != _mw or zeta != _mz:
			_m = Motion._spring_matrix(w, maxf(zeta, 0.0), h)
			_mh = h
			_mw = w
			_mz = zeta
		for _i in n:
			for a in 3:
				var r := Motion._spring_axis(x[a], v[a], goal[a], lo[a], hi[a], _resting[a], _m, w * w, restitution, rest_speed)
				x[a] = r[0]
				v[a] = r[1]
				_resting[a] = int(r[2])
				if r[3] >= 0.0:
					hit_stop.emit(r[3], int(r[4]) * (a + 1))
		return x

	func kick(dv: Vector3) -> void:
		v += dv

	func snap_to(to: Vector3) -> void:
		x = to.clamp(lo, hi)
		goal = x
		v = Vector3.ZERO
		_resting = Vector3i.ZERO

	func get_state() -> Dictionary:
		return {"x": [x.x, x.y, x.z], "v": [v.x, v.y, v.z], "goal": [goal.x, goal.y, goal.z],
			"resting": [_resting.x, _resting.y, _resting.z]}

	func set_state(d: Dictionary) -> void:
		x = Motion._vec3(d.get("x", []), x)
		v = Motion._vec3(d.get("v", []), Vector3.ZERO)
		goal = Motion._vec3(d.get("goal", []), x)
		var r: Array = d.get("resting", [0, 0, 0])
		_resting = Vector3i(int(r[0]), int(r[1]), int(r[2])) if r.size() == 3 else Vector3i.ZERO


static func _vec3(a: Variant, fallback: Vector3) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


## Something hanging `length` metres under a pivot, swinging on two axes (small angles; `q` its
## quality factor: it loses 1/e of its swing in q/π swings; never more than `max_angle` radians out).
## angle.x tips it towards +x, angle.y towards +z (in the pivot's parent space, y up). Below about
## 0.05° and nearly still it sleeps and stops integrating (so its shadow stops redrawing).
class Pendulum extends RefCounted:
	const SLEEP := 0.05 * PI / 180.0

	var length: float
	var q: float
	var max_angle: float
	## Its tilt now (radians, towards +x and +z).
	var angle: Vector2:
		get:
			return Vector2(_ax, _az)
		set(value):
			_ax = value.x
			_az = value.y
			_asleep = false
	var _ax: float = 0.0
	var _az: float = 0.0
	var _wx: float = 0.0
	var _wz: float = 0.0
	var _asleep: bool = true
	var _m := PackedFloat64Array()
	var _mh: float = -1.0
	var _mw: float = -1.0

	func _init(p_length: float, p_q: float = 30.0, p_max_angle: float = 0.6) -> void:
		length = maxf(p_length, 0.001)
		q = p_q
		max_angle = p_max_angle

	## Swings on for `dt`; `pivot_accel` (m/s², the pivot's parent space) drives it: a pivot
	## speeding up leaves the weight behind, one going up makes it stiffer. Its tilt.
	func step(dt: float, pivot_accel: Vector3 = Vector3.ZERO) -> Vector2:
		if dt <= 0.0:
			return angle
		var g := Motion.GRAVITY + pivot_accel.y
		var lean_x := 0.0
		var lean_z := 0.0
		if g > 0.0:   # where it would hang, still, under that acceleration
			lean_x = -pivot_accel.x / g
			lean_z = -pivot_accel.z / g
		var leaning := lean_x * lean_x + lean_z * lean_z > SLEEP * SLEEP
		if _asleep and not leaning:
			return Vector2.ZERO
		_asleep = false
		var w := sqrt(maxf(g, 0.0) / length)
		var n := Motion._substeps(dt)
		var h := dt / n
		if h != _mh or w != _mw:
			_m = Motion._spring_matrix(w, 0.5 / maxf(q, 0.01), h)
			_mh = h
			_mw = w
		for _i in n:
			var y := _ax - lean_x
			_ax = lean_x + _m[0] * y + _m[1] * _wx
			_wx = _m[2] * y + _m[3] * _wx
			y = _az - lean_z
			_az = lean_z + _m[0] * y + _m[1] * _wz
			_wz = _m[2] * y + _m[3] * _wz
			_limit()
		var swing := _ax * _ax + _az * _az + (_wx * _wx + _wz * _wz) / maxf(w * w, 1e-9)
		if not leaning and swing < SLEEP * SLEEP:
			_ax = 0.0
			_az = 0.0
			_wx = 0.0
			_wz = 0.0
			_asleep = true
		return angle

	## A jolt from `dir` (its horizontal part): the weight set moving at `dv` m/s that way.
	func push(dir: Vector3, dv: float) -> void:
		var d := Vector2(dir.x, dir.z)
		if d.length_squared() <= 0.0:
			return
		d = d.normalized() * (dv / length)
		_wx += d.x
		_wz += d.y
		_asleep = false

	## The tilt to apply under the pivot (what hangs points down -y).
	func basis() -> Basis:
		var r := sqrt(_ax * _ax + _az * _az)
		if r < 1e-9:
			return Basis.IDENTITY
		return Basis(Vector3(-_az / r, 0.0, _ax / r), r)

	func asleep() -> bool:
		return _asleep

	func get_state() -> Dictionary:
		return {"angle": [_ax, _az], "rate": [_wx, _wz], "asleep": _asleep}

	func set_state(d: Dictionary) -> void:
		var a: Array = d.get("angle", [0.0, 0.0])
		var r: Array = d.get("rate", [0.0, 0.0])
		_ax = float(a[0])
		_az = float(a[1])
		_wx = float(r[0])
		_wz = float(r[1])
		_asleep = bool(d.get("asleep", false))

	func _limit() -> void:
		var r := sqrt(_ax * _ax + _az * _az)
		if r <= max_angle or r <= 0.0:
			return
		_ax *= max_angle / r
		_az *= max_angle / r
		var out := (_wx * _ax + _wz * _az) / max_angle   # (no further out: what it hangs from holds it)
		if out > 0.0:
			_wx -= out * _ax / max_angle
			_wz -= out * _az / max_angle


## Something seized: pushed, it strains for `hold_s` (the strain ramping in over RAMP_IN, trembling
## by about `tremble_deg`), then gives all at once: the jolt (`jolt` in the caller's units) runs out
## over `catch_s`, fastest at first, and the strain lets go over RAMP_OUT.
class Breakaway extends RefCounted:
	## Emitted on the step it gives (the clank, in that frame).
	signal gave()

	const RAMP_IN := 0.25
	const RAMP_OUT := 0.05

	var hold_s: float
	var jolt: float
	var catch_s: float
	var tremble_deg: float
	var _t: float = 0.0
	var _running: bool = false
	var _gave: bool = false

	func _init(p_hold_s: float, p_jolt: float, p_catch_s: float, p_tremble_deg: float = 1.0) -> void:
		hold_s = p_hold_s
		jolt = p_jolt
		catch_s = p_catch_s
		tremble_deg = p_tremble_deg

	func start() -> void:
		_t = 0.0
		_running = true
		_gave = false

	## {"k": 0..1 how far the jolt has run, "offset": k·jolt, "strain": 0..1 (the motor working
	## against it), "tremble": degrees to shake by}.
	func step(dt: float) -> Dictionary:
		if not _running:
			var k0 := 1.0 if _gave else 0.0
			return {"k": k0, "offset": k0 * jolt, "strain": 0.0, "tremble": 0.0}
		_t += maxf(dt, 0.0)
		var k := 0.0
		var strain := 0.0
		if _t < hold_s - 1e-9:
			strain = clampf(_t / RAMP_IN, 0.0, 1.0)
		else:
			if not _gave:
				_gave = true
				gave.emit()
			var after := maxf(_t - hold_s, 0.0)
			k = sin(PI * 0.5 * clampf(after / catch_s, 0.0, 1.0)) if catch_s > 0.0 else 1.0
			strain = clampf(minf(hold_s / RAMP_IN, 1.0) * (1.0 - after / RAMP_OUT), 0.0, 1.0)
			if after >= maxf(catch_s, RAMP_OUT):
				_running = false
		return {"k": k, "offset": k * jolt, "strain": strain, "tremble": strain * tremble_deg * Motion.tremble(_t)}

	## It has given and the jolt has run out.
	func done() -> bool:
		return _gave and not _running

	func get_state() -> Dictionary:
		return {"t": _t, "running": _running, "gave": _gave}

	func set_state(d: Dictionary) -> void:
		_t = float(d.get("t", 0.0))
		_running = bool(d.get("running", false))
		_gave = bool(d.get("gave", false))


## Notches, or set positions with an over-centre snap, on a Drive. Without `positions` a notch every
## `notch` units pulls it into the nearest (-pull·amax·sin(2πx/notch)); with them (a toggle's two
## ends, a selector's stops) it is pushed towards the nearer position past the centre between two,
## and released it snaps there and stops. `pull` is the detent's strength as a share of the drive's
## amax. Call step instead of the drive's step (after its follow or drive_velocity, if it uses them);
## released (release()) the detent alone moves it until it rests in a notch or on a position.
class Detent extends RefCounted:
	## Emitted on the sub-step a notch or position is crossed or reached (`index`: the notch's number,
	## x / notch, or the position's place in `positions`); last_speed says how fast it went over.
	signal clicked(index: int)

	## Released, a knob settles into its notch this damped (its ball rides on friction: it falls in
	## with no wobble to speak of); a toggle snaps with less, and is caught on its end.
	const NOTCH_ZETA := 0.9
	const SNAP_ZETA := 0.15

	var drive: Drive
	var notch: float
	var pull: float
	var positions: Array[float] = []
	var last_speed: float = 0.0
	var _at: int = 0         # the notch or position it last clicked into
	var _in: bool = false    # and is still in it (it clicks again only once it has left it)
	var _was: float = NAN    # where the drive was at the end of the last step

	func _init(p_drive: Drive, p_notch: float, p_pull: float = 0.3, p_positions: Array = []) -> void:
		drive = p_drive
		notch = p_notch
		pull = p_pull
		for p in p_positions:
			positions.append(float(p))
		positions.sort()

	## The hand lets go: the detent takes it into a notch, or snaps it onto a position.
	func release() -> void:
		drive.release()

	func step(dt: float) -> float:
		var d := drive
		if dt <= 0.0:
			return d.x
		if is_nan(_was):
			_begin()
		if d._mode == Drive.FOLLOW or d._mode == Drive.VELOCITY:   # (its own call moved it this frame)
			var n0 := Motion._substeps(dt)
			var h0 := dt / n0
			var dx := 0.0   # the notch's push alone, sub-stepped over the frame the motor already ran
			var dv := 0.0
			for _i in n0:
				var f := force(d.x + dx)
				dx += (dv + 0.5 * f * h0) * h0
				dv += f * h0
			d.x += dx
			d.v += dv
			d._stops()
			_crossings(_was, d.x, absf(d.v))
			_was = d.x
			return d.x
		var n := Motion._substeps(dt)
		var h := dt / n
		for _i in n:
			var from := d.x
			var speed := absf(d.v)
			if d._mode == Drive.FREE:
				_free(h)
			else:
				d._advance(h)
				if d.x != d.target or d.v != 0.0:   # (held still on its mark, the motor beats the notch)
					var f := force(d.x)
					d.x += 0.5 * f * h * h
					d.v += f * h
					d._stops()
					# Within a sub-step's reach of its mark and slow, the motor's hold takes up the
					# rest (its braking onto the mark alone would balance the notch a hair off it).
					var reach := (absf(f) + d.brake) * h
					if absf(d.target - d.x) <= reach * h and absf(d.v) <= reach * 1.5:
						d.x = d.target
						d.v = 0.0
			_crossings(from, d.x, maxf(speed, absf(d.v)))
		_was = d.x
		return d.x

	## The detent's push at `at` (the drive's units per second²).
	func force(at: float) -> float:
		var a := pull * drive.amax
		if positions.is_empty():
			return -a * sin(TAU * at / notch) if notch > 0.0 else 0.0
		if positions.size() == 1 or at < positions[0] or at > positions[positions.size() - 1]:
			var nearest := positions[0] if absf(at - positions[0]) < absf(at - positions[positions.size() - 1]) else positions[positions.size() - 1]
			return a * signf(nearest - at)
		for i in positions.size() - 1:
			var p0 := positions[i]
			var p1 := positions[i + 1]
			if at >= p0 and at <= p1 and p1 > p0:
				if at == p0 or at == p1:
					return 0.0
				return a * sin(PI * ((at - p0) / (p1 - p0) - 0.5))
		return 0.0

	func get_state() -> Dictionary:
		if is_nan(_was):
			_begin()
		return {"drive": drive.get_state(), "at": _at, "in": _in, "was": _was, "last_speed": last_speed}

	func set_state(d: Dictionary) -> void:
		drive.set_state(d.get("drive", {}))
		_at = int(d.get("at", 0))
		_in = bool(d.get("in", false))
		_was = float(d.get("was", drive.x))
		last_speed = float(d.get("last_speed", 0.0))

	func _begin() -> void:
		var x := drive.x
		_was = x
		_in = false
		if positions.is_empty():
			if notch > 0.0 and absf(x / notch - roundf(x / notch)) < 1e-6:
				_at = roundi(x / notch)
				_in = true
			return
		for i in positions.size():
			if absf(x - positions[i]) < 1e-6 * (1.0 + absf(positions[i])):
				_at = i
				_in = true

	## The spacing that sets the detent's natural speed (a notch, or the closest two positions).
	func _span() -> float:
		if positions.size() < 2:
			return notch / TAU if notch > 0.0 else 1.0
		var gap := INF
		for i in positions.size() - 1:
			gap = minf(gap, positions[i + 1] - positions[i])
		return gap / PI

	## Released: the detent's push against a little damping; caught on a position it reaches, or at
	## rest in a notch.
	func _free(h: float) -> void:
		var d := drive
		var w := sqrt(pull * d.amax / maxf(_span(), 1e-9))
		var zeta := NOTCH_ZETA if positions.is_empty() else SNAP_ZETA
		var hair := _span() * 0.01
		if not positions.is_empty():
			for p in positions:
				if absf(d.x - p) <= hair and absf(d.v) <= w * hair:
					_latch(p)   # (let go on it)
					return
		var nv := d.v + (force(d.x) - 2.0 * zeta * w * d.v) * h
		var nx := d.x + nv * h
		for p in positions:
			if Motion.crossed(d.x, nx, p):
				_latch(p)
				return
		d.x = nx
		d.v = nv
		d._stops()
		if positions.is_empty() and notch > 0.0:
			var mark := roundf(d.x / notch) * notch
			if pow(d.x - mark, 2.0) + pow(d.v / maxf(w, 1e-9), 2.0) < pow(notch * 0.002, 2.0):
				_latch(mark)

	func _latch(at: float) -> void:
		drive.x = at
		drive.v = 0.0
		drive.set_target(at)

	## Clicks for each notch or position passed or reached going `from` -> `to`, in order.
	func _crossings(from: float, to: float, speed: float) -> void:
		if positions.is_empty():
			if notch <= 0.0:
				return
			var a := from / notch
			var b := to / notch
			if b > a:
				for i in range(floori(a + 1e-9) + 1, floori(b + 1e-9) + 1):
					_click(i, speed)
			elif b < a:
				for i in range(ceili(a - 1e-9) - 1, ceili(b - 1e-9) - 1, -1):
					_click(i, speed)
			if _in and absf(b - _at) > 0.5:
				_in = false
			return
		var order := range(positions.size())
		if to < from:
			order.reverse()
		for i: int in order:
			if Motion.crossed(from, to, positions[i]):
				_click(i, speed)
		if _in and absf(to - positions[_at]) > _span() * PI * 0.25:
			_in = false

	func _click(index: int, speed: float) -> void:
		if _in and _at == index:
			return
		_at = index
		_in = true
		last_speed = speed
		clicked.emit(index)
