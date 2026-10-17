extends GutTest
## Chapter 5 "Dead Air" (docs/CHAPTER_05.md): the ENSAIO that speaks with the operator's voice and
## knows the campaign, the five claims and the evidence that answers them, the three cuts of line K,
## the broadcast over the Eco, the hidden ending, and who is still there at the end.

var sim: Simulation
var lines: Array[String] = []

## A campaign where everything was kept (the hidden ending's five pieces, and more).
const FULL := {
	"m01": {"outcome": "travessia", "trust": 70, "recorder": true},
	"m02": {"outcome": "isolado", "trust": 70, "teo_heard": 3, "tape_k": true},
	"m03": {"outcome": "aurora", "trust": 72, "drawer_214": true, "montage": true},
	"m04": {"outcome": "fita", "trust": 75, "robot_lost": false, "hellem_left": false, "confessed": true, "video": false, "tape_home": true, "scar": true},
}


func before_each() -> void:
	sim = Simulation.create("m05")
	lines.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))


func _do(intent: Dictionary) -> Dictionary:
	var r := sim.apply(intent)
	assert_true(r.get("ok", false), "intent %s failed: %s" % [intent, r])
	return r


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func _campaign(results: Dictionary) -> void:
	sim.apply_carry(results.get("m04", {}))
	sim.apply_carry_all(results)


func _counter(claim: String, evidence: String) -> String:
	return str(_do({"type": "debate.counter", "claim": claim, "evidence": evidence})["result"])


func _hold() -> int:
	return int(sim.world.flag("ensaio.hold"))


## Tonight's own evidence, without any campaign: Teo live, the open drawer, the new K tape, Hellem.
func _gather_tonight() -> void:
	_until("03:01")
	_do({"type": "radio.tune", "station": "teo"})
	_do({"type": "group.answer"})
	_do({"type": "signal.observe", "id": "F2"})
	_do({"type": "power.switch", "load": "cam02", "on": false})   # the station is full: make room for the deck
	_do({"type": "power.switch", "load": "tape_deck", "on": true})


func test_it_knows_the_campaign() -> void:
	_campaign(FULL)
	_until("02:43")
	assert_true(lines.has("m05.ensaio.m01_travessia"))
	assert_true(lines.has("m05.ensaio.m02_isolado"))
	assert_true(lines.has("m05.ensaio.m03_aurora"))
	assert_true(lines.has("m05.ensaio.m04_fita"))
	for id in ["C1", "C2", "C3", "C4", "C5", "C6"]:
		assert_true(sim.signals.is_discovered(id), "kept from the campaign: %s" % id)


func test_without_a_campaign_it_speaks_in_general() -> void:
	_until("02:43")
	assert_true(lines.has("m05.ensaio.m01_none"))
	assert_true(lines.has("m05.ensaio.m04_none"))
	assert_true(sim.signals.is_discovered("F5"), "Hellem is here")
	assert_false(sim.signals.is_discovered("C1"))


func test_claims_open_on_time() -> void:
	_until("02:49")
	assert_eq(sim.open_claims(), [] as Array[String])
	_until("02:51")
	assert_eq(sim.open_claims(), ["E1"] as Array[String])
	assert_true(sim.signals.is_discovered("E1"))
	assert_eq(sim.signals.conflicts().size(), 1, "the city alive (Hellem here) against 'no one left'")
	_until("03:51")
	assert_eq(sim.open_claims().size(), 5)


func test_the_next_claim_comes_once_the_last_is_answered() -> void:
	_campaign(FULL)
	_until("02:51")
	assert_eq(_counter("E1", "C1"), "won")
	sim.advance(1.0)
	assert_eq(str(sim.world.flag("claim.E2")), "open", "the player's pace, not 03:05 (R3 review)")
	assert_true(lines.has("m05.ensaio.claim_E2"))
	assert_ne(str(sim.world.flag("claim.E3")), "open", "one at a time")


func test_the_right_evidence_wins_a_claim() -> void:
	_until("02:51")
	assert_eq(_hold(), 5)
	assert_eq(_counter("E1", "F5"), "won")
	assert_eq(_hold(), 4)
	assert_true(lines.has("m05.ensaio.lose_E1"))
	assert_false(sim.apply({"type": "debate.counter", "claim": "E1", "evidence": "F5"})["ok"], "already won")


func test_evidence_through_line_k_gets_burned() -> void:
	_until("03:51")
	assert_eq(_counter("E5", "TX"), "burned")
	assert_eq(_hold(), 5)
	assert_true(lines.has("m05.ensaio.burn"))
	assert_false(sim.apply({"type": "debate.counter", "claim": "E1", "evidence": "TX"})["ok"], "it rewrote that one")


func test_clean_but_wrong_evidence_is_dodged() -> void:
	_until("03:06")
	assert_eq(_counter("E2", "F5"), "dodged")
	assert_eq(_hold(), 5)


func test_tonight_alone_can_silence_it() -> void:
	_gather_tonight()
	_until("03:07")
	assert_true(sim.signals.is_discovered("F6"), "Hellem tells it herself (trust 60)")
	_do({"type": "tape.play", "tape": "k_loop_d7"})
	assert_true(sim.signals.is_discovered("F3"))
	_do({"type": "power.k_tie", "on": false})   # S-49: tonight's K tape came in through line K
	_until("03:51")
	for pair in [["E1", "F5"], ["E2", "F6"], ["E3", "F2"], ["E4", "F1"], ["E5", "F3"]]:
		assert_eq(_counter(pair[0], pair[1]), "won", "%s with %s" % pair)
	assert_eq(_hold(), 0)
	sim.advance(1.0)
	assert_true(lines.has("m05.ensaio.silent"))
	if sim.mara_condition() == "asleep":   # (the deck needed the ventilation's units: she sleeps, her words wait)
		assert_true(str(sim.world.flag("mara.held")).contains("m05.mara.quiet"))
	else:
		assert_true(lines.has("m05.mara.quiet"))


func test_silence_cuts_line_k_everywhere() -> void:
	_campaign(FULL)
	_until("03:06")
	assert_eq(_counter("E1", "C1"), "won")
	assert_eq(_counter("E2", "C5"), "won")   # (its hold down to 3: R3 review, the debate is not optional)
	_do({"type": "power.k_tie", "on": false})
	sim.advance(1.0)
	assert_true(sim.world.is_flag("k.cut.station"))
	assert_false(sim.power.breaker_ok, "it trips the station back through line K")
	_do({"type": "act", "id": "cut_riser"})
	assert_true(sim.world.is_flag("k.cut.riser"))
	_do({"type": "robot.interact", "target": "lab_breaker"})
	sim.advance(1.0)
	assert_true(lines.has("m05.ensaio.dying"))
	_until("04:12:30")
	assert_eq(sim.outcome, "", "decided after the Eco, not at it")
	_until("04:16")
	assert_eq(sim.outcome, "silencio_real")


func test_cuts_alone_do_not_silence_it() -> void:
	_campaign(FULL)
	_until("03:00")
	_do({"type": "power.k_tie", "on": false})
	sim.advance(1.0)
	_do({"type": "act", "id": "cut_riser"})
	_do({"type": "robot.interact", "target": "lab_breaker"})
	sim.advance(1.0)
	assert_true(lines.has("m05.ensaio.holds"), "it says it is not in the wires")
	assert_false(lines.has("m05.ensaio.dying"))
	_until("04:16")
	assert_eq(sim.outcome, "operador", "with its hold at 5 it comes back through every cut")
	assert_eq(EndingCard.report_variant("operador", sim), "held")


func test_the_riser_needs_door_k49_open() -> void:
	assert_false(sim.act_available("cut_riser"), "welded shut (no campaign)")
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(181.0)
	assert_true(sim.act_available("cut_riser"))
	assert_true(sim.world.is_flag("hellem.scar"))


func test_on_air_needs_the_amplifier_and_a_weak_ensaio() -> void:
	_gather_tonight()
	_until("03:07")
	_do({"type": "tape.play", "tape": "k_loop_d7"})
	_until("03:51")
	for pair in [["E1", "F5"], ["E2", "F6"], ["E3", "F2"]]:
		_counter(pair[0], pair[1])
	assert_eq(_hold(), 2)
	assert_false(sim.act_available("broadcast"), "no amplifier yet")
	for load in ["lights", "board", "recorder", "cam01", "cam03", "tape_deck", "robot_charger"]:
		_do({"type": "power.switch", "load": load, "on": false})
	_do({"type": "power.switch", "load": "amplifier", "on": true})
	assert_true(sim.power.breaker_ok, "3 + 2 + 6 on a 12 U generator")
	_do({"type": "act", "id": "broadcast"})
	_until("04:16")
	assert_eq(sim.outcome, "no_ar")


func test_a_strong_ensaio_cuts_the_broadcast_at_the_eco() -> void:
	_until("03:50")
	for load in ["lights", "board", "recorder", "cam01", "cam02", "cam03", "robot_charger"]:
		_do({"type": "power.switch", "load": load, "on": false})
	_do({"type": "power.switch", "load": "amplifier", "on": true})
	_do({"type": "act", "id": "broadcast"})
	_until("04:14")
	assert_true(lines.has("m05.ensaio.strike"))
	assert_false(sim.world.is_flag("broadcast.on"))
	_until("04:16")
	assert_eq(sim.outcome, "operador")


func test_before_the_silence() -> void:
	_campaign(FULL)
	_until("03:51")
	for pair in [["E1", "C1"], ["E2", "C5"], ["E3", "C3"], ["E4", "C6"], ["E5", "C2"]]:
		assert_eq(_counter(pair[0], pair[1]), "won")
	assert_false(sim.act_available("send_d1"), "only while the Eco holds the frame open")
	_until("04:12:30")
	assert_true(sim.eco_active)
	assert_true(sim.act_available("send_d1"))
	_do({"type": "act", "id": "send_d1"})
	assert_true(lines.has("m05.ensaio.d1"))
	_until("04:16")
	assert_eq(sim.outcome, "antes")


func test_the_hidden_frame_needs_every_piece_kept() -> void:
	var missing := FULL.duplicate(true)
	missing["m03"]["drawer_214"] = false
	_campaign(missing)
	_gather_tonight()
	_until("03:51")
	for pair in [["E1", "C1"], ["E2", "C5"], ["E3", "F2"], ["E4", "C6"], ["E5", "C2"]]:
		_counter(pair[0], pair[1])
	assert_eq(_hold(), 0)
	_until("04:12:30")
	assert_false(sim.act_available("send_d1"), "the drawer of night five was never opened")


func test_the_card_names_the_pieces_not_kept() -> void:
	var missing := FULL.duplicate(true)
	missing["m03"]["drawer_214"] = false
	_campaign(missing)
	assert_eq(EndingCard.missing_pieces(sim), [str(TranslationServer.translate("end.piece.drawer"))] as Array[String])
	sim = Simulation.create("m05")
	_campaign(FULL)
	assert_eq(EndingCard.missing_pieces(sim), [] as Array[String], "all kept")


func test_operator_is_what_happens_if_nothing_does() -> void:
	_until("04:16")
	assert_eq(sim.outcome, "operador")
	assert_true(sim.ended)


func test_hellem_gone_calls_from_teos_band() -> void:
	var results := FULL.duplicate(true)
	results["m04"]["hellem_left"] = true
	_campaign(results)
	assert_false(sim.world.is_flag("mara.in_station"))
	_do({"type": "radio.tune", "station": "teo"})
	_until("03:26")
	assert_true(lines.has("m05.hellem_radio.call"))
	assert_true(lines.has("m05.fake.call"))
	assert_false(lines.has("m05.mara.not_me"), "she is not here to say it")
	assert_false(sim.signals.is_discovered("F5"))


func test_hellem_here_denies_the_fake_call() -> void:
	_until("03:26")
	assert_true(lines.has("m05.mara.not_me"))


func test_no_robot_means_hellem_goes_down_or_no_one() -> void:
	var results := FULL.duplicate(true)
	results["m04"]["robot_lost"] = true
	_campaign(results)
	assert_true(sim.world.is_flag("robot.lost"))
	assert_eq(sim.robot.battery, 0.0)
	sim.world.trust = 65
	var r := _do({"type": "mara.task", "task": "descend_k"})
	assert_false(r["accepted"], "not for anyone she trusts this little")
	sim.world.trust = 80
	assert_true(_do({"type": "mara.task", "task": "descend_k"})["accepted"])
	sim.advance(1501.0)
	assert_true(sim.world.is_flag("k.cut.lab"))
	assert_true(lines.has("m05.mara.descend_back"))


func test_hellem_still_down_at_the_eco_stays_in_line_k() -> void:
	var results := FULL.duplicate(true)
	results["m04"]["robot_lost"] = true
	_campaign(results)
	sim.world.trust = 80
	_until("03:55")
	_do({"type": "mara.task", "task": "descend_k"})
	_until("04:13")
	assert_true(sim.world.is_flag("hellem.lost_k"))
	assert_false(sim.world.is_flag("mara.in_station"))


func test_it_says_what_you_do_before_you_do_it() -> void:
	_do({"type": "operator.focus", "console": "power"})
	assert_false(lines.has("m05.ensaio.focus_power"), "not yet: it is still telling the past")
	_until("02:45")
	_do({"type": "operator.focus", "console": "power"})
	assert_true(lines.has("m05.ensaio.focus_power"))
	lines.clear()
	_do({"type": "operator.focus", "console": "power"})
	assert_false(lines.has("m05.ensaio.focus_power"), "once")


func test_results_record_the_end() -> void:
	_campaign(FULL)
	_until("04:16")
	var r := sim.campaign_results()
	assert_eq(r["outcome"], "operador")
	assert_eq(int(r["hold"]), 5)
	assert_true(r["in_station"])


func test_a_wrong_answer_gives_it_ground() -> void:
	_until("03:06")
	assert_eq(_counter("E1", "F5"), "won")
	assert_eq(_hold(), 4)
	assert_eq(_counter("E2", "F5"), "dodged")
	assert_eq(_hold(), 5, "a dodge costs: the ENSAIO gains ground")
	assert_false(sim.apply({"type": "debate.counter", "claim": "E2", "evidence": "F5"})["ok"], "the same wrong answer is not taken twice")


func test_tonights_k_tape_is_burned_while_line_k_is_tied() -> void:
	_gather_tonight()
	_until("03:07")
	_do({"type": "tape.play", "tape": "k_loop_d7"})
	_until("03:51")
	assert_eq(_counter("E5", "F3"), "burned", "it came in through line K, still on the station")
	assert_true(lines.has("m05.ensaio.burn"))


func test_tonights_k_tape_counts_once_line_k_is_cut() -> void:
	_gather_tonight()
	_until("03:07")
	_do({"type": "tape.play", "tape": "k_loop_d7"})
	_do({"type": "power.k_tie", "on": false})
	_until("03:51")
	assert_eq(_counter("E5", "F3"), "won")
