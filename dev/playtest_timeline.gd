extends SceneTree
## Dev-only pacing probe: plays Mission 1 the way a curious first-timer would, charging real
## seconds for walking (2.1 m/s), reading and fiddling, and prints the mission clock and the real
## time elapsed at every step. Run: $GODOT --headless --path . -s dev/playtest_timeline.gd

const WALK := 2.1

var sim: Simulation
var real := 0.0
var lines: Array[String] = []


func _init() -> void:
	sim = Simulation.create("m01")
	sim.line_requested.connect(func(k: String, _h: bool) -> void: lines.append(k))
	print("=== first-timer, walkway route (playtest-1 rules: contest, field controls, travel x4) ===")
	step("start: look around the radio room", 8.0)
	step("read shift notes (clock paused while reading)", 0.0, {}, 25.0)
	step("tune 144.10 → 147.30 (six presses + fine)", 12.0)
	wait_until("03:02:10", "wait for the call")
	act("answer Mara", {"type": "radio.answer"}, 4.0)
	step("listen to her first lines", 10.0)
	walk(4.0, "to the camera bank")
	act("watch the feeds", {"type": "signal.observe", "id": "S02"}, 6.0)
	act("", {"type": "signal.observe", "id": "S07"}, 4.0)
	walk(7.0, "to the signal board")
	step("read the board: conflict appears? (S02 only so far)", 8.0)
	walk(3.0, "to the sensors")
	act("read VS-N1", {"type": "signal.observe", "id": "S03"}, 6.0)
	walk(3.0, "back to the board")
	act("open metadata of S01? (not discovered: needs radio 152.40)", {}, 4.0)
	walk(6.0, "to the radio")
	step("tune to 152.40 for the bulletin", 10.0)
	act("bulletin recorded", {"type": "signal.observe", "id": "S01"}, 3.0)
	walk(6.0, "to the board")
	act("inspect S01 → depends on CAM-01", {"type": "signal.inspect", "id": "S01"}, 8.0)
	walk(2.0, "to the map table")
	act("read the official map", {"type": "signal.observe", "id": "S05"}, 12.0)
	walk(8.0, "to the radio")
	act("propose walkway without proof", {"type": "radio.propose", "route": "walkway"}, 6.0)
	act("contest the road with the sensor alone", {"type": "radio.contest", "evidence": "S03"}, 6.0)
	report("  (she counters: two against one — needs the bulletin's dependency or the frozen camera)")
	act("contest again now that S01 was inspected", {"type": "radio.contest", "evidence": "S03"}, 6.0)
	walk(14.0, "radio room → archive")
	act("read the works log (clock paused)", {"type": "signal.observe", "id": "S11"}, 0.0, 20.0)
	walk(8.0, "archive → radio")
	act("propose walkway with S11", {"type": "radio.propose", "route": "walkway", "evidence": "S11"}, 8.0)
	report("  (she counters: a 2048 paper vs the sign — prove it holds today)")
	walk(4.0, "radio → field controls")
	act("switch on the strain gauge SG-N2 (2 U)", {"type": "power.switch", "load": "sg_n2", "on": true}, 4.0)
	walk(6.0, "to the sensors, wait for warm-up (4 game min)")
	while not sim.power.is_ready("sg_n2"):
		advance_real(1.0)
	act("read SG-N2: walkway at 12%", {"type": "signal.observe", "id": "S04"}, 6.0)
	walk(4.0, "to the field controls")
	act("switch SG-N2 off (budget)", {"type": "power.switch", "load": "sg_n2", "on": false}, 3.0)
	walk(4.0, "to the radio")
	act("propose walkway with S04", {"type": "radio.propose", "route": "walkway", "evidence": "S04"}, 8.0)
	walk(4.0, "radio → field controls")
	act("pulse the walkway gate", {"type": "power.switch", "load": "gate_walkway", "on": true}, 4.0)
	report("Mara walking (walkway 8 min + 6 min to the metro)")
	var t0 := real
	while sim.mara.current_segment().get("id", "") != "elevator_wait":
		real += 1.0
		sim.step(4.0)   # Sim.TRAVEL_SPEEDUP while she walks
	print("  … %.0f real seconds while she walks (time runs 4x; she talks on the way)" % (real - t0))
	walk(15.0, "radio → energy to shed a load")
	act("cut CAM-01 (free 3 U)", {"type": "power.switch", "load": "cam01", "on": false}, 2.0)
	walk(15.0, "energy → radio field controls")
	act("power the elevator", {"type": "power.switch", "load": "elevator", "on": true}, 2.0)
	t0 = real
	while sim.mara.state != MaraAgent.ARRIVED:
		real += 1.0
		sim.step(4.0)
	report("Mara arrived (elevator %.0f real s)" % (real - t0))
	print("  then the station skips to the Eco (≈%.0f real s at 45×)" % (sim.time_until("04:12") / 90.0))
	print("TOTAL real minutes to the decision-free tail: %.1f" % (real / 60.0))
	print("outcome so far: %s, trust %d" % [sim.outcome, sim.world.trust])
	print("Mara lines heard: %d (%s)" % [lines.size(), ", ".join(lines.slice(-8))])
	quit()


func advance_real(seconds: float) -> void:
	real += seconds
	sim.step(seconds)


func step(label: String, seconds: float, _x: Dictionary = {}, paused_seconds: float = 0.0) -> void:
	advance_real(seconds)
	real += paused_seconds
	if label != "":
		report(label)


func act(label: String, intent: Dictionary, seconds: float, paused_seconds: float = 0.0) -> void:
	var result := {}
	if not intent.is_empty():
		result = sim.apply(intent)
	step(label + ("" if result.is_empty() else "  → %s" % str(result)), seconds, {}, paused_seconds)


func walk(meters: float, label: String) -> void:
	step("walk %s (%.0f m)" % [label, meters], meters / WALK)


func wait_until(hhmm: String, label: String) -> void:
	while sim.clock.time_s < MissionClock.parse(hhmm):
		advance_real(1.0)
	report(label)


func report(label: String) -> void:
	print("%5.1f min real | %s | %-62s | signals %d" % [real / 60.0, MissionClock.format(sim.clock.time_s, true), label, sim.signals.discovered_ids().size()])
