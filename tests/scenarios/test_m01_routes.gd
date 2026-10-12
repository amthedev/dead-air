extends GutTest
## Scripted playthroughs of Mission 1: every viable route, the trap and the ways to run out of
## time end in the outcome MISSION_01 §6/§10 promises.

var sim: Simulation
var lines: Array[String] = []


func before_each() -> void:
	sim = Simulation.create("m01")
	lines.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func _do(intent: Dictionary) -> Dictionary:
	var result := sim.apply(intent)
	assert_true(result.get("ok", false), "intent %s failed: %s" % [intent, result])
	return result


func _contact() -> void:
	_until("03:02:30")
	_do({"type": "radio.answer"})


func _run_to_end() -> void:
	sim.advance(3 * 3600.0)
	assert_true(sim.ended, "mission ended")


## Waits for Mara at the Linha Norte elevator, then frees power and runs it.
func _ride_elevator(shed: Array[String]) -> void:
	var guard := 0
	while not (sim.mara.current_segment().get("id", "") == "elevator_wait" and sim.mara.is_waiting()):
		sim.advance(10.0)
		guard += 1
		assert_lt(guard, 600, "Mara never reached the elevator")
		if guard >= 600:
			return
	for load in shed:
		_do({"type": "power.switch", "load": load, "on": false})
	assert_eq(_do({"type": "power.switch", "load": "elevator", "on": true})["result"], "ok")


# ---------------------------------------------------------------- viable routes

func test_walkway_with_works_log() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S11"})
	assert_true(_do({"type": "radio.propose", "route": "walkway", "evidence": "S11"})["accepted"])
	sim.advance(5.0)
	assert_true(lines.has("m01.mara.walkway_gate"), "she says she is waiting at the locked gate")
	_do({"type": "power.switch", "load": "gate_walkway", "on": true})
	sim.advance(61.0)
	assert_eq(sim.world.fact("ponte.portao_passarela"), "aberto")
	assert_true(lines.has("m01.mara.walkway_go"))
	_ride_elevator(["cam01"])
	assert_eq(lines.count("m01.mara.elevator_wait"), 1, "elevator line said once")
	sim.advance(181.0)
	assert_eq(sim.mara.state, MaraAgent.ARRIVED)
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)
	assert_true(sim.campaign_results()["recorder"], "trust 50 +5 evidence +10 arrival >= 60")
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)


func test_tunnel_with_robot_and_pump() -> void:
	_contact()
	_do({"type": "robot.state", "docked": false, "moving": true})
	_do({"type": "robot.interact", "target": "valve_v3"})
	_do({"type": "power.switch", "load": "cam03", "on": false})
	assert_eq(_do({"type": "power.switch", "load": "pump", "on": true})["result"], "ok")
	assert_true(_do({"type": "radio.propose", "route": "tunnel"})["accepted"], "she hears the pump")
	sim.advance(719.0)
	assert_eq(sim.world.fact("tunel.servico"), "alagado")
	sim.advance(2.0)
	assert_eq(sim.world.fact("tunel.servico"), "drenado")
	sim.advance(14 * 60.0 + 5.0)
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)


func test_pump_without_valve_never_drains() -> void:
	_do({"type": "power.switch", "load": "cam03", "on": false})
	_do({"type": "power.switch", "load": "pump", "on": true})
	sim.advance(1800.0)
	assert_eq(sim.world.fact("tunel.servico"), "alagado")


func test_drain_progress_decays_when_pump_stops() -> void:
	_do({"type": "robot.interact", "target": "valve_v3"})
	_do({"type": "power.switch", "load": "cam03", "on": false})
	_do({"type": "power.switch", "load": "pump", "on": true})
	sim.advance(600.0)
	_do({"type": "power.switch", "load": "pump", "on": false})
	sim.advance(200.0)
	assert_almost_eq(sim.accumulator_progress("tunnel_drain"), 500.0 / 720.0, 0.01)


func test_long_route_guided_over_the_overpass() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S07"})
	assert_true(_do({"type": "radio.propose", "route": "long", "evidence": "S07"})["accepted"])
	_do({"type": "radio.tell_overpass"})
	assert_almost_eq(sim.mara.minutes_left(sim), 33.0, 0.1, "30 min walk + 3 min elevator")
	_ride_elevator(["cam01"])
	sim.advance(181.0)
	assert_eq(sim.outcome, Simulation.OUTCOME_LONG)
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_LONG)


# ---------------------------------------------------------------- the trap and failures

func test_opening_the_deck_gate_is_the_trap() -> void:
	_contact()
	_do({"type": "power.switch", "load": "gate_deck", "on": true})
	sim.advance(61.0)
	assert_eq(sim.mara.route_id, "deck", "she goes as soon as the gate opens")
	sim.advance(3 * 60.0 + 5.0)
	assert_true(sim.mara.injured)
	assert_true(lines.has("m01.mara.collapse"))
	assert_eq(sim.mara.route_id, "after_collapse")
	_ride_elevator(["cam01"])
	sim.advance(181.0)
	assert_eq(sim.outcome, Simulation.OUTCOME_INJURED)
	assert_false(sim.campaign_results()["recorder"], "the recorder is lost in the canal")


func test_trap_without_elevator_ends_in_silence() -> void:
	_contact()
	_do({"type": "power.switch", "load": "gate_deck", "on": true})
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_SILENCE)


func test_doing_nothing_mara_leaves_and_the_eco_catches_her() -> void:
	_contact()
	_until("03:41")
	assert_true(lines.has("m01.mara.extend"), "trust 50 buys ten more minutes")
	assert_eq(sim.mara.state, MaraAgent.IDLE)
	_until("03:51")
	assert_eq(sim.mara.route_id, "long")
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_SILENCE)


func test_low_trust_mara_leaves_at_0340() -> void:
	_contact()
	var refused := _do({"type": "radio.propose", "route": "walkway", "evidence": "trust"})
	assert_false(refused["accepted"])
	assert_eq(sim.world.trust, 45)
	_until("03:41")
	assert_true(lines.has("m01.mara.leaves"))
	assert_eq(sim.mara.route_id, "long")


func test_long_route_unguided_takes_ten_minutes_more() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "radio.propose", "route": "long", "evidence": "S07"})
	assert_almost_eq(sim.mara.minutes_left(sim), 43.0, 0.1)


func test_never_answering_ends_in_silence() -> void:
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_SILENCE)


# ---------------------------------------------------------------- persuasion rules

func test_walkway_needs_evidence_or_high_trust() -> void:
	_contact()
	var no_arg := _do({"type": "radio.propose", "route": "walkway"})
	assert_false(no_arg["accepted"])
	assert_eq(no_arg["line"], "m01.mara.map_says")
	assert_eq(sim.apply({"type": "radio.propose", "route": "walkway", "evidence": "S04"})["reason"],
		"evidence_unknown", "evidence must be discovered first")


func test_bulletin_convinces_her_too() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S01"})
	assert_true(_do({"type": "radio.propose", "route": "deck", "evidence": "S01"})["accepted"],
		"weak evidence also works: that is what makes the trap convincing")
	assert_true(sim.mara.is_waiting(), "she still waits for the gate")


func test_cannot_talk_without_radio_power() -> void:
	_until("03:02:30")
	_do({"type": "power.switch", "load": "radio", "on": false})
	assert_eq(sim.apply({"type": "radio.answer"})["reason"], "radio_off")


# ---------------------------------------------------------------- save, load and replay

func test_save_load_mid_route_reaches_same_outcome() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S11"})
	_do({"type": "radio.propose", "route": "walkway", "evidence": "S11"})
	_do({"type": "power.switch", "load": "gate_walkway", "on": true})
	sim.advance(400.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict()))
	var loaded := Simulation.create("m01")
	loaded.from_dict(saved)
	assert_eq(JSON.stringify(loaded.to_dict()), JSON.stringify(sim.to_dict()), "round trip is lossless")
	for s in [sim, loaded]:
		var other: Simulation = s
		other.advance(8 * 60.0)
		other.apply({"type": "power.switch", "load": "cam01", "on": false})
		other.apply({"type": "power.switch", "load": "elevator", "on": true})
		other.advance(3 * 3600.0)
	assert_eq(loaded.outcome, sim.outcome)
	assert_eq(loaded.outcome, Simulation.OUTCOME_CROSSING)


func test_intent_log_replays_to_same_state() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "radio.propose", "route": "long", "evidence": "S07"})
	sim.advance(500.0)
	_do({"type": "radio.tell_overpass"})
	sim.advance(300.0)
	var replay := Simulation.create("m01")
	for entry in sim.intent_log:
		replay.advance(float(entry["t"]) - replay.clock.time_s)
		replay.apply(entry["intent"])
	replay.advance(sim.clock.time_s - replay.clock.time_s)
	var a := sim.to_dict()
	var b := replay.to_dict()
	a.erase("intent_log")
	b.erase("intent_log")
	assert_eq(JSON.stringify(b), JSON.stringify(a))
