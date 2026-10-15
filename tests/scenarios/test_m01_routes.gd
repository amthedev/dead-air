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


## The short honest path to "the road is unsafe": sensor + the bulletin's dependency on CAM-01.
func _doubt_deck() -> void:
	_do({"type": "signal.observe", "id": "S03"})
	_do({"type": "signal.observe", "id": "S01"})
	_do({"type": "signal.inspect", "id": "S01"})
	assert_true(_do({"type": "radio.contest", "evidence": "S03"})["accepted"], "Mara doubts the road")


## The walkway holds today: the strain gauge (2 U, 4 min warm-up), read and switched off again
## so the gate pulse fits in the budget.
func _prove_walkway() -> void:
	_do({"type": "power.switch", "load": "sg_n2", "on": true})
	sim.advance(241.0)
	_do({"type": "signal.observe", "id": "S04"})
	_do({"type": "power.switch", "load": "sg_n2", "on": false})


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

func test_walkway_with_strain_gauge() -> void:
	_contact()
	_doubt_deck()
	_prove_walkway()
	assert_true(_do({"type": "radio.propose", "route": "walkway", "evidence": "S04"})["accepted"])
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
	_doubt_deck()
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
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	assert_true(_do({"type": "radio.propose", "route": "long", "evidence": "S07"})["accepted"])
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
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
	_until("03:36")
	assert_true(lines.has("m01.mara.extend"), "trust 50 buys ten more minutes")
	assert_eq(sim.mara.state, MaraAgent.IDLE)
	_until("03:46")
	assert_eq(sim.mara.route_id, "long")
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_SILENCE)


func test_one_weak_argument_is_forgiven() -> void:
	# (13/10 audit: patience at trust 50 = the starting trust, so one weak argument lost the night.)
	_contact()
	_do({"type": "signal.observe", "id": "S02"})
	var refused := _do({"type": "radio.contest", "evidence": "S02"})
	assert_false(refused["accepted"])
	assert_eq(refused["line"], "m01.mara.not_proof")
	assert_eq(sim.world.trust, 47)
	_until("03:36")
	assert_true(lines.has("m01.mara.extend"), "she gives you until 03:45")
	assert_false(lines.has("m01.mara.leaves"))


func test_low_trust_mara_leaves_at_0335() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S02"})
	for i in 4:   # four arguments that prove nothing: 50 − 4×3 = 38
		_do({"type": "radio.contest", "evidence": "S02"})
	assert_lt(sim.world.trust, 40)
	_until("03:36")
	assert_true(lines.has("m01.mara.leaves"))
	assert_eq(sim.mara.route_id, "long")


func test_tried_evidence_is_remembered() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S02"})
	_do({"type": "radio.contest", "evidence": "S02"})
	assert_eq(str(sim.world.flags.get("tried.contest.S02", "")), "no")


func test_long_route_unguided_takes_ten_minutes_more() -> void:
	_contact()
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "radio.propose", "route": "long", "evidence": "S07"})
	assert_almost_eq(sim.mara.minutes_left(sim), 43.0, 0.1)


func test_never_answering_ends_in_silence() -> void:
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_SILENCE)


# ---------------------------------------------------------------- persuasion rules

func test_walkway_needs_evidence_or_high_trust() -> void:
	_contact()
	_doubt_deck()
	var no_arg := _do({"type": "radio.propose", "route": "walkway"})
	assert_false(no_arg["accepted"])
	assert_eq(no_arg["line"], "m01.mara.map_says")
	_do({"type": "signal.observe", "id": "S11"})
	var paper := _do({"type": "radio.propose", "route": "walkway", "evidence": "S11"})
	assert_false(paper["accepted"], "a 2048 paper does not beat the sign in front of her")
	assert_eq(paper["line"], "m01.mara.paper_vs_sign")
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


# ---------------------------------------------------------------- review fixes (re-routing, timing)

func test_mara_can_be_rerouted_while_blocked_at_a_gate() -> void:
	_contact()
	assert_true(_do({"type": "radio.propose", "route": "deck"})["accepted"], "she always takes her own idea")
	sim.advance(5.0)
	assert_true(sim.mara.is_at_start(), "blocked at the locked road gate")
	_doubt_deck()
	assert_eq(sim.mara.state, MaraAgent.IDLE, "talked out of the road, she steps back")
	_do({"type": "signal.observe", "id": "S07"})
	assert_true(_do({"type": "radio.propose", "route": "long", "evidence": "S07"})["accepted"])
	assert_eq(sim.mara.route_id, "long")


func test_patience_still_runs_while_she_waits_at_a_gate() -> void:
	_contact()
	_do({"type": "radio.propose", "route": "deck"})
	_until("03:36")
	assert_true(lines.has("m01.mara.extend"))
	_until("03:46")
	assert_eq(sim.mara.route_id, "long", "after 03:45 she leaves on her own")


func test_tunnel_without_valve_does_not_trap_her() -> void:
	_contact()
	_doubt_deck()
	_do({"type": "power.switch", "load": "cam03", "on": false})
	_do({"type": "power.switch", "load": "pump", "on": true})
	assert_true(_do({"type": "radio.propose", "route": "tunnel"})["accepted"])
	_until("03:46")
	assert_eq(sim.mara.route_id, "long", "stuck at the flooded stairs she eventually leaves")


func test_overpass_warning_mid_yard_gives_no_free_time() -> void:
	_contact()
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "radio.propose", "route": "long", "evidence": "S07"})
	sim.advance(12 * 60.0 + 15 * 60.0)   # yard street, then 15 min into the 18-min yard crossing
	assert_eq(sim.mara.current_segment()["id"], "yard_cross")
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
	_do({"type": "radio.tell_overpass"})
	sim.advance(1.0)
	assert_almost_eq(sim.mara.minutes_left(sim), 13.0, 0.1, "6 rail bridge + 4 to metro + 3 elevator")


func test_ask_gate_is_said_once() -> void:
	_contact()
	_until("03:10")
	assert_eq(lines.count("m01.mara.ask_gate"), 1)


func test_breaker_stays_dark_for_30_seconds() -> void:
	_do({"type": "power.switch", "load": "pump", "on": true})
	assert_false(sim.power.breaker_ok)
	_do({"type": "power.switch", "load": "pump", "on": false})
	assert_false(sim.apply({"type": "power.reset_breaker"})["ok"], "relays still locked out")
	sim.advance(30.0)
	assert_true(sim.apply({"type": "power.reset_breaker"})["ok"])


func test_cam03_anomaly_can_be_reviewed_later_on_the_board() -> void:
	_do({"type": "power.switch", "load": "tape_deck", "on": true})
	_until("03:20")
	_do({"type": "tape.play", "tape": "cam01_d1"})   # 6-minute skip right across 03:24
	assert_false(sim.world.is_flag("cam03.anomaly"), "the live window is gone")
	assert_true(sim.is_available("S13"), "but relay R5 logged it")


func test_energy_is_reported_for_the_campaign() -> void:
	sim.advance(600.0)
	assert_almost_eq(float(sim.campaign_results()["energy_unit_minutes"]), 100.0, 1.0, "10 U for 10 min")


# ---------------------------------------------------------------- the deduction loop (playtest 1)

func test_other_routes_need_her_to_doubt_the_road_first() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S11"})
	var r := _do({"type": "radio.propose", "route": "walkway", "evidence": "S11"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m01.mara.why_not_deck")
	assert_eq(sim.world.trust, 50, "not a failure: she just wants a reason first")


func test_lone_sensor_loses_two_against_one() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S03"})
	var r := _do({"type": "radio.contest", "evidence": "S03"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m01.mara.two_vs_one")
	_do({"type": "signal.observe", "id": "S01"})
	_do({"type": "signal.inspect", "id": "S01"})
	assert_true(_do({"type": "radio.contest", "evidence": "S03"})["accepted"], "bulletin only repeats the camera")


func test_analyzing_the_lamps_proves_cam01_is_frozen() -> void:
	_do({"type": "signal.observe", "id": "S02"})
	_do({"type": "signal.observe", "id": "S14"})
	assert_eq(_do({"type": "signal.analyze", "fact": "ponte.postes"})["inference"], "I1")
	assert_true(sim.signals.is_discovered("I1"))
	_do({"type": "signal.observe", "id": "S03"})
	assert_eq(_do({"type": "signal.analyze", "fact": "ponte.pista"})["inference"], "", "sources disagree, nothing decides")
	_contact()
	assert_true(_do({"type": "radio.contest", "evidence": "I1"})["accepted"], "frozen camera + sensor")


func test_rain_versus_dry_asphalt_is_another_way_in() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S02"})
	assert_eq(_do({"type": "signal.analyze", "fact": "clima"})["inference"], "I2", "Mara says it rains; CAM-01 is dry")


func test_frozen_camera_alone_is_not_enough() -> void:
	_contact()
	_do({"type": "signal.observe", "id": "S02"})
	_do({"type": "signal.analyze", "fact": "clima"})
	var r := _do({"type": "radio.contest", "evidence": "I2"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m01.mara.camera_old_but")


func test_trap_no_longer_springs_once_she_doubts_the_road() -> void:
	_contact()
	_doubt_deck()
	_do({"type": "power.switch", "load": "gate_deck", "on": true})
	sim.advance(120.0)
	assert_eq(sim.mara.state, MaraAgent.IDLE)


func test_mara_talks_while_she_walks() -> void:
	_contact()
	_doubt_deck()
	_prove_walkway()
	_do({"type": "radio.propose", "route": "walkway", "evidence": "S04"})
	_do({"type": "power.switch", "load": "gate_walkway", "on": true})
	sim.advance(61.0 + 4.0 * 60.0 + 5.0)
	assert_true(lines.has("m01.mara.walkway_mid"))


func test_robot_inspection_also_proves_the_walkway() -> void:
	_contact()
	_do({"type": "robot.interact", "target": "inspection_port"})
	assert_true(_do({"type": "radio.contest", "evidence": "S10"})["accepted"], "she saw the cracked pier")
	assert_true(_do({"type": "radio.propose", "route": "walkway", "evidence": "S10"})["accepted"])


func test_cam02_tape_shows_a_second_figure() -> void:
	_do({"type": "power.switch", "load": "tape_deck", "on": true})
	var before := sim.clock.time_s
	_do({"type": "tape.play", "tape": "cam02_d3"})
	assert_almost_eq(sim.clock.time_s - before, 180.0, 0.01)
	assert_true(sim.signals.is_discovered("S15"))
	assert_eq(sim.signals.claims_for("patio.segunda_figura").keys(), ["presente"])


# ---------------------------------------------------------------- save, load and replay

func test_save_load_mid_route_reaches_same_outcome() -> void:
	_contact()
	_doubt_deck()
	_prove_walkway()
	_do({"type": "radio.propose", "route": "walkway", "evidence": "S04"})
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
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "radio.propose", "route": "long", "evidence": "S07"})
	sim.advance(500.0)
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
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


func test_the_tx_reel_alone_does_not_prove_the_walkway() -> void:
	# 13/10 audit: the 4-minute reel solved both steps; a voice on a tape is not tonight's walkway.
	_contact()
	_doubt_deck()
	sim.signals.discover("S12", sim.clock.time_s)
	var r := _do({"type": "radio.propose", "route": "walkway", "evidence": "S12"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m01.mara.voice_not_walkway")


## Playtest 02 (item 4): right after asking for the gate, Hellem says which way she means to go.
func test_hellem_states_her_plan_with_the_gate_request() -> void:
	_contact()
	_until("03:06:05")
	var ask := lines.find("m01.mara.ask_gate")
	assert_gt(ask, -1, "she asks for the road gate")
	assert_eq(lines.find("m01.mara.plan"), ask + 1, "and says her plan right after: the road, then the elevator")


## Playtest 02 (item 5): the long way back through the yard is argued with evidence. The official
## map (the west gate "open") counts, CAM-02 counts; "trust me" needs trust, and a refusal says what
## she wants to see.
func test_long_route_wants_evidence_and_trust_me_needs_trust() -> void:
	_contact()
	_doubt_deck()
	assert_lt(sim.world.trust, 60, "an honest start leaves trust under the bar")
	var r := _do({"type": "radio.propose", "route": "long", "evidence": "trust"})
	assert_false(r["accepted"], "'trust me' alone is not enough for half an hour in the rain")
	assert_eq(r["line"], "m01.mara.long_trust_no", "and she says what she would need")
	r = _do({"type": "radio.propose", "route": "long"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m01.mara.long_how", "no argument: she asks for the camera or the map")
	_do({"type": "signal.observe", "id": "S05"})
	r = _do({"type": "radio.propose", "route": "long", "evidence": "S05"})
	assert_true(r["accepted"], "the official map says the yard gate is open")
	assert_eq(r["line"], "m01.mara.accept_long_map")
	assert_eq(sim.mara.route_id, "long")


func test_long_route_trust_me_works_with_enough_trust() -> void:
	_contact()
	_doubt_deck()
	sim.world.trust = 65
	assert_true(_do({"type": "radio.propose", "route": "long", "evidence": "trust"})["accepted"])
	assert_eq(sim.world.trust, 55, "and it costs trust")


## Playtest 02 (item 7): CAM-02 cannot show the chain (the gate is behind the tipped car), so the
## warning waits until a card that says it was read on the board.
func test_overpass_warning_waits_until_the_chain_was_read() -> void:
	_contact()
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	assert_false(sim.overpass_known(), "S07 on file is not yet S07 read")
	assert_false(sim.apply({"type": "radio.tell_overpass"})["ok"])
	assert_false(sim.apply({"type": "signal.read", "id": "S15"})["ok"], "a card not found cannot be read")
	_do({"type": "signal.read", "id": "S07"})
	assert_true(sim.overpass_known())
	_do({"type": "radio.tell_overpass"})
	assert_true(sim.world.is_flag("mara.knows_overpass"))
