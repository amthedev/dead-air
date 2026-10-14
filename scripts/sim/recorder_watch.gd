class_name RecorderWatch
extends RefCounted
## What watching the load recorder records (CHAPTER_02 §2.1), kept apart from its screen so a night
## can be played through, and tested, without one. The observation is the anomaly itself, not a
## stretch of time: K2 (a third feeder, pulsing) comes when the player, at the recorder with it
## powered and the phantom load on the paper, sees one of the third pen's jumps (every PULSE_PERIOD
## game seconds, with the CAM-03 refresh).
##  • A jump counts once it has been watched for SEE_JUMP real seconds (the pen is seen going up
##    before anything says so), or when it was watched from its start to its end (a hurried clock).
##  • When the next jump is late, FALLBACK real seconds of reading the paper (summed over visits)
##    stand in for it, but only once an earlier jump is drawn on it: the trace itself shows the pulse.
## Playtest 13/10: K2 used to need 60 game seconds (30 real) of unbroken staring with nothing on the
## screen to say so; the tester looked five times, for 5 to 17 seconds, and gave night 2 up.

const PULSE_PERIOD := 40.0   # game seconds on the recorder's own clock (PowerGrid.clock_time)
const PULSE_WIDTH := 2.0
const SIGNAL := "K2"
## Real seconds of reading the paper that stand in for a live jump.
const FALLBACK := 12.0
## Real seconds a jump is watched before it counts (it lasts ~1 s at the clock's own pace).
const SEE_JUMP := 0.5
## How the signal was seen (step()'s answer).
const BY_JUMP := "jump"
const BY_TRACE := "trace"

## Real seconds the paper has been watched for K2 so far (kept between visits).
var watched: float = 0.0
var _last_t: float = -1.0       # recorder clock at the last watched frame (-1: nobody watching)
var _jump_watched: float = 0.0  # real seconds of the jump on the paper now, watched
var _saw_start: bool = false    # that jump was watched from before it began


## True while the third pen is in one of its jumps.
static func pulsing(t: float) -> bool:
	return fmod(t, PULSE_PERIOD) < PULSE_WIDTH


## Game seconds until the next jump begins (0 during one).
static func to_next_jump(t: float) -> float:
	return 0.0 if pulsing(t) else PULSE_PERIOD - fmod(t, PULSE_PERIOD)


## True when K2 is there to be seen: tonight's chapter has it, the phantom load is on the paper and
## the recorder is powered (signals.json), and it is not in yet.
static func pending(sim: Simulation) -> bool:
	return sim.signals.is_defined(SIGNAL) and not sim.signals.is_discovered(SIGNAL) and sim.is_available(SIGNAL)


## True when a whole earlier jump of the third pen is drawn on the paper (the pen held a load at
## one of its pulse times, and that jump is over): from then on the trace itself shows the pulse.
static func jumps_on_paper(power: PowerGrid) -> bool:
	for row in power.history:
		if int(row.get("K", 0)) > 0:
			return ceilf(float(row["t"]) / PULSE_PERIOD) * PULSE_PERIOD + PULSE_WIDTH <= power.clock_time
	return false


## Real seconds left before K2 would be recorded by watching on (the next jump seen, or the
## fallback), at `speed` game seconds per real second.
func seconds_left(sim: Simulation, speed: float) -> float:
	var left := to_next_jump(sim.power.clock_time) / maxf(speed, 0.001) + SEE_JUMP - _jump_watched
	if jumps_on_paper(sim.power):
		left = minf(left, FALLBACK - watched)
	return maxf(left, 0.0)


## How far along the watch is, 0 to 1, filling up to the moment K2 will be recorded.
func progress(sim: Simulation, speed: float) -> float:
	var left := seconds_left(sim, speed)
	return clampf(watched / (watched + left), 0.0, 1.0) if watched + left > 0.0 else 1.0


## One frame. `watching`: the player is at the recorder in focus (the camera settled) and it is
## powered; `real_dt`: real seconds of this frame. Returns how K2 was seen now (BY_JUMP, BY_TRACE)
## or "" (the caller sends the intent). A recorder that goes dark keeps what was watched.
func step(sim: Simulation, watching: bool, real_dt: float) -> String:
	if not watching or not pending(sim):
		_last_t = -1.0
		_jump_watched = 0.0
		return ""
	var t := sim.power.clock_time
	watched += real_dt
	var seen := ""
	if pulsing(t):
		if _jump_watched <= 0.0:   # the first watched frame of this jump: was it watched from before?
			_saw_start = _last_t >= 0.0 and not pulsing(_last_t)
		_jump_watched += real_dt
		if _jump_watched >= SEE_JUMP:
			seen = BY_JUMP
	else:
		var whole := _jump_watched > 0.0 and _saw_start   # watched from its start to its end
		var stepped := _jump_watched <= 0.0 and _last_t >= 0.0 \
			and floorf(t / PULSE_PERIOD) > floorf(_last_t / PULSE_PERIOD)   # gone by between two frames
		if whole or stepped:
			seen = BY_JUMP
		_jump_watched = 0.0
	_last_t = t
	if seen == "" and watched >= FALLBACK and jumps_on_paper(sim.power):
		seen = BY_TRACE
	if seen != "":
		_jump_watched = 0.0
		watched = 0.0
	return seen
