class_name ClockPacer
extends RefCounted
## The clock hurries by itself through dead time: stretches where the night has nothing left for
## the player to decide or find before its next beat (playtests 13-15/10: minutes of holding [T]
## after the choice was made). Pure logic, no nodes; the Sim autoload drives it every frame and the
## dead-time tests and dev/dead_time.gd drive it headless.
##
## When:   mission.json "idle_when" holds (data, like the objectives' rules: e.g. night 2 once line K
##         is isolated or cut and Teo is not on the air), nothing the player could still stop is
##         going wrong (Simulation.building_up: the air, the breaker), no moment is being played
##         live (mission.json "live_when") and no line is being said or read (`held`).
## How:    after GRACE real seconds of quiet it spins up (doubling every RAMP seconds, up to
##         MAX_PACE) and eases out on the next beat the clock can foresee (Simulation.next_beat_at),
##         which so lands at the clock's own pace: never jumped, never fast-forwarded.
## Stops:  at once on any beat (beat(): a line, an event, a new signal, a trip, the player acting).
##         Holding [T] (Sim.fast_forward) stays the manual way, on top of this.

## The most the hurry multiplies the clock by (on top of the mission's own time scale): two game
## hours in about twenty real seconds.
const MAX_PACE := 200.0
## Real seconds the hurry keeps in hand before the next beat: its pace is the distance over this,
## so it slows down exponentially and the beat comes at 1×.
const LEAD := 0.8
## Real seconds for the pace to double while it spins up (1× to 200× in ~1.9 s: the wall clocks'
## hands are seen to speed up, not jump).
const RAMP := 0.25
## Real seconds of quiet after a beat (and after a line is over) before it hurries again: time to
## react to what just happened.
const GRACE := 3.0
## From this pace on the hurry is on (the radio's ▶▶, the note).
const SHOWN := 2.0

var pace: float = 1.0
var _quiet: float = 0.0
var _beat_seen: bool = false


## Listens to the night for beats: whatever it says, emits or reveals, a trip, a load shed.
func watch(sim: Simulation) -> void:
	sim.line_requested.connect(func(_key: String, _heard: bool) -> void: beat())
	sim.emitted.connect(func(_event: String) -> void: beat())
	sim.signals.signal_discovered.connect(func(_id: String) -> void: beat())
	sim.signals.conflict_found.connect(func(_fact: String) -> void: beat())
	sim.power.breaker_tripped.connect(beat)
	sim.power.load_shed.connect(func(_id: String) -> void: beat())


## Runs the clock `game_dt` on. While hurrying, in steps no longer than the Simulation's own, and the
## rest of the frame is dropped at the first beat: what no clock foresaw (a condition coming true)
## is not run past either.
func advance(sim: Simulation, game_dt: float) -> void:
	if not hurrying():
		sim.advance(game_dt)
		return
	_beat_seen = false
	var left := game_dt
	while left > 0.0 and not sim.ended and not _beat_seen:
		var chunk := minf(left, Simulation.MAX_SUBSTEP)
		sim.advance(chunk)
		left -= chunk


## Something happened: back to the clock's own pace at once, and a moment of quiet before it may
## hurry again.
func beat() -> void:
	pace = 1.0
	_quiet = 0.0
	_beat_seen = true


func hurrying() -> bool:
	return pace >= SHOWN


## Nothing is left for the player before the next beat (see the header).
static func idle(sim: Simulation) -> bool:
	if sim == null or sim.ended or sim.eco_active:
		return false
	var when: Variant = sim.mission_data().get("idle_when")
	if not (when is Dictionary) or not Condition.evaluate(when, sim):
		return false
	var live: Variant = sim.mission_data().get("live_when")
	if live is Dictionary and Condition.evaluate(live, sim):
		return false
	return not sim.building_up()


## The pace that lands on the next foreseeable beat at 1×: the game seconds left over LEAD.
static func target_pace(sim: Simulation) -> float:
	var left := sim.next_beat_at() - sim.clock.time_s
	return clampf(left / (sim.clock.scale * LEAD), 1.0, MAX_PACE)


## One frame of `real_dt` seconds; `held` while a line is said or read. Returns true on the frame
## a hurry begins (for the cue).
func update(real_dt: float, sim: Simulation, held: bool) -> bool:
	var was := hurrying()
	if held or not idle(sim):
		beat()
		return false
	_quiet += real_dt
	if _quiet < GRACE:
		pace = 1.0
		return false
	var target := target_pace(sim)
	if target > pace:
		pace = minf(target, pace * pow(2.0, real_dt / RAMP))
	else:
		pace = target
	return hurrying() and not was
