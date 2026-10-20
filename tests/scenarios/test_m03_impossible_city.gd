extends GutTest
## Chapter 3 "The Impossible City" (docs/CHAPTER_03.md): Teo's call, CAM-04's two versions, the
## timeline montage, persuading Teo, the SE-07 relay and every ending.

var sim: Simulation
var lines: Array[String] = []

const OTHER := ["R2", "R3", "R4", "R5"]


func before_each() -> void:
	sim = Simulation.create("m03")
	lines.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func _do(intent: Dictionary) -> Dictionary:
	var r := sim.apply(intent)
	assert_true(r.get("ok", false), "intent %s failed: %s" % [intent, r])
	return r


## Tunes to Teo and answers his call (02:26).
func _contact() -> void:
	_do({"type": "radio.tune", "station": "teo"})
	_until("02:27")
	_do({"type": "group.answer"})


func _observe_all(ids: Array) -> void:
	for id in ids:
		_do({"type": "signal.observe", "id": id})


## The montage a careful player builds: tonight's clips by stamp, the other version by causality.
func _solve_montage() -> Dictionary:
	var tonight: Array = []
	for id in sim.timeline.arrangement["aurora"]["tonight"]:
		if not OTHER.has(id):
			tonight.append(id)
	var other: Array = []
	for id in OTHER:
		if sim.signals.is_discovered(id):
			other.append(id)
	_do({"type": "timeline.arrange", "thread": "aurora", "tonight": tonight, "other": other})
	return _do({"type": "timeline.check", "thread": "aurora"})


func test_starts_with_hellem_inside_and_teo_unknown() -> void:
	assert_true(sim.world.is_flag("mara.in_station"))
	assert_eq(sim.group.state, MaraAgent.IDLE)
	assert_false(sim.group.is_outdoor(), "the group waits in the hospital basement")
	assert_eq(sim.feed_frame("cam04"), "", "CAM-04 has no address until Teo says where he is")
	assert_eq(sim.power.demand(), 11)


func test_teo_heard_last_night_patches_cam04_from_the_start() -> void:
	sim.apply_carry({"outcome": "isolado", "trust": 60, "teo_heard": 3, "k_cut": false})
	sim.advance(1.0)
	assert_true(sim.world.is_flag("teo.located"))
	assert_ne(sim.feed_frame("cam04"), "")


func test_teo_is_heard_only_on_his_frequency() -> void:
	sim.line_requested.connect(func(key: String, heard: bool) -> void:
		if key == "m03.teo.call":
			assert_false(heard, "radio not tuned to 151.10"))
	_until("02:27")
	assert_true(sim.world.is_flag("teo.calling"))
	assert_false(sim.apply({"type": "group.answer"})["ok"], "cannot answer without tuning in")
	_do({"type": "radio.tune", "station": "teo"})
	_do({"type": "group.answer"})
	assert_true(sim.world.is_flag("teo.located"))
	assert_true(sim.signals.is_discovered("A3"))


func test_cam04_jumps_between_two_versions() -> void:
	_contact()
	var seen := {}
	for i in 16:
		seen[sim.feed_frame("cam04")] = true
		sim.advance(24.0)
	for id in ["R1", "R2", "R3", "R4", "R5"]:
		assert_true(seen.has(id), "CAM-04 showed %s" % id)


func test_se07_comes_back_on_by_itself() -> void:
	_until("02:43")
	assert_eq(sim.world.fact("tracao.aurora"), "desligada")
	_until("02:45")
	assert_eq(sim.world.fact("tracao.aurora"), "ligada")
	assert_true(sim.signals.is_discovered("A1"))


func test_clips_go_on_tonight_by_their_stamps() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R2", "R3", "R4", "R5"])
	var row: Array = sim.timeline.arrangement["aurora"]["tonight"]
	# Stamps: R1 ~02:45 (live), R5 02:41, A1 02:44, R3 02:58, R4 03:12, R2 03:33 (A3 at 02:27).
	assert_eq(row, ["A3", "R5", "A1", "R1", "R3", "R4", "R2"])
	assert_eq(sim.timeline.errors("aurora"), 4, "four frames of the other version on tonight's string")


func test_naive_montage_does_not_hold_and_costs_time() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R3", "R4"])
	var t := sim.clock.time_s
	var r := _do({"type": "timeline.check", "thread": "aurora"})
	assert_false(r["holds"])
	assert_eq(r["errors"], 2)
	assert_almost_eq(sim.clock.time_s - t, 120.0, 0.01, "checking costs two minutes")


func test_causal_order_against_the_stamps_proves_the_fire() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R2", "R3", "R4"])
	# Right strings but the clock's order on the other one (R3 02:58, R4 03:12, R2 03:33): no.
	_do({"type": "timeline.arrange", "thread": "aurora", "tonight": ["A3", "A1", "R1"], "other": ["R3", "R4", "R2"]})
	assert_false(_do({"type": "timeline.check", "thread": "aurora"})["holds"])
	var r := _solve_montage()
	assert_true(r["holds"])
	assert_eq(r["deductions"], ["T1"] as Array[String])
	assert_true(sim.signals.is_discovered("T1"))


func test_full_montage_proves_the_two_versions_and_the_other_hellem() -> void:
	_contact()
	_until("02:53")
	assert_true(sim.signals.is_discovered("A2"), "Teo, tuned in, saw the tram lights at 02:52")
	_observe_all(["R1", "R2", "R3", "R4", "R5"])
	var r := _solve_montage()
	assert_true(r["holds"])
	for id in ["T1", "T2", "T3"]:
		assert_true(sim.signals.is_discovered(id), id)


func test_the_board_points_to_the_timeline() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R4"])
	var r := _do({"type": "signal.analyze", "fact": "aurora.bonde"})
	assert_eq(r["inference"], "")
	assert_eq(r["hint"], "m03.hint.timeline")


func test_doing_nothing_repeats_the_rehearsal() -> void:
	_contact()
	_until("03:31")
	assert_eq(sim.group.route_id, "aurora", "they leave at 03:30 as planned")
	_until("03:34")
	assert_true(sim.world.is_flag("aurora.merged"), "the arc at the tram")
	assert_eq(sim.world.fact("aurora.bonde"), "em_chamas")
	assert_eq(sim.world.fact("aurora.grade"), "fechada")
	assert_eq(sim.feed_frame("cam04"), "R1", "one version now: the camera stops jumping")
	_until("04:15")
	assert_eq(sim.outcome, "incendio")


func test_teo_leaves_even_if_nobody_answers() -> void:
	_until("03:34")
	assert_eq(sim.group.route_id, "after_fire")
	_until("04:15")
	assert_eq(sim.outcome, "incendio")


func test_tripping_se07_too_early_does_not_hold() -> void:
	# The ENSAIO closes SE-07 again ten minutes after a trip (13/10 audit: one pulse at any time
	# after 02:44 won the night without understanding it).
	_contact()
	_until("03:00")
	_do({"type": "power.switch", "load": "recorder", "on": false})
	_do({"type": "power.switch", "load": "cam02", "on": false})
	_do({"type": "power.switch", "load": "relay_se07", "on": true})
	sim.advance(61.0)
	assert_eq(sim.world.fact("tracao.aurora"), "desligada")
	sim.advance(601.0)
	assert_eq(sim.world.fact("tracao.aurora"), "ligada", "closed itself again")
	assert_true(str(sim.world.fact("se07.reclosed_at")).begins_with("03:1"), "the field controls show when it closed again")
	_until("04:15")
	assert_eq(sim.outcome, "incendio")


func test_tripping_se07_lets_them_through_the_tram() -> void:
	_contact()
	_until("03:24")   # timed for when they reach the tram (Teo leaves 03:30; R2 03:33)
	_do({"type": "power.switch", "load": "recorder", "on": false})
	_do({"type": "power.switch", "load": "cam02", "on": false})
	_do({"type": "power.switch", "load": "relay_se07", "on": true})
	assert_true(sim.power.breaker_ok, "2 U pulse fits once two loads are shed")
	sim.advance(61.0)
	assert_eq(sim.world.fact("tracao.aurora"), "desligada")
	_until("03:45")
	assert_true(sim.world.is_flag("group.safe"))
	assert_true(sim.world.is_flag("aurora.diverged"))
	assert_true(lines.has("m03.teo.through"))
	_until("04:15")
	assert_eq(sim.outcome, "aurora")


func test_the_relay_pulse_trips_a_full_station() -> void:
	_until("03:00")
	_do({"type": "power.switch", "load": "relay_se07", "on": true})
	assert_false(sim.power.breaker_ok, "13 U on a 12 U generator")


func test_teo_needs_the_montage_to_change_the_route() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R2", "R3", "R4"])
	var r := _do({"type": "group.propose", "plan": "viaduto", "evidence": "R4"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m03.teo.one_frame")
	r = _do({"type": "group.propose", "plan": "viaduto", "evidence": "A1"})
	assert_eq(r["line"], "m03.teo.dont_touch")
	r = _do({"type": "group.propose", "plan": "viaduto", "evidence": "trust"})
	assert_eq(r["line"], "m03.teo.trust_no")
	_solve_montage()
	r = _do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	assert_true(r["accepted"])
	assert_eq(sim.world.flag("group.plan"), "viaduto")


func test_viaduct_with_the_gate_opened_from_the_station() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_until("03:10")
	_do({"type": "power.switch", "load": "gate_patio", "on": true})
	sim.advance(61.0)
	assert_eq(sim.world.fact("hospital.portao_patio"), "aberto")
	_until("03:31")
	assert_eq(sim.group.route_id, "viaduto")
	_until("03:50")
	assert_eq(sim.group.state, MaraAgent.ARRIVED)
	assert_true(lines.has("m03.teo.yard_open"))
	_until("04:15")
	assert_eq(sim.outcome, "viaduto")
	assert_eq(sim.world.fact("aurora.bonde"), "intacto", "nobody touched the tram")


func test_viaduct_forcing_the_gate_takes_longer() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_until("03:31")
	assert_true(lines.has("m03.teo.yard_shut"))
	_until("03:50")
	assert_ne(sim.group.state, MaraAgent.ARRIVED, "still breaking the lock / on the way")
	_until("03:58")
	assert_eq(sim.group.state, MaraAgent.ARRIVED)


func test_holding_too_long_sends_them_through_the_tram_anyway() -> void:
	_contact()
	_do({"type": "group.propose", "plan": "esperar"})
	_until("03:49")
	assert_eq(sim.group.state, MaraAgent.IDLE, "waiting for the operator's word")
	_until("03:51")
	assert_eq(sim.group.route_id, "aurora")
	assert_true(lines.has("m03.teo.leaving_late"))
	_until("04:15")
	assert_eq(sim.outcome, "incendio", "the line is still live")


func test_go_now_is_refused_before_three_twenty() -> void:
	_contact()
	_until("03:00")
	var r := _do({"type": "group.propose", "plan": "agora"})
	assert_false(r["accepted"])
	assert_eq(r["line"], "m03.teo.not_yet")
	assert_eq(sim.group.state, MaraAgent.IDLE)


func test_staying_in_the_basement() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	assert_true(_do({"type": "group.propose", "plan": "ficar", "evidence": "T1"})["accepted"])
	_until("04:15")
	assert_eq(sim.group.state, MaraAgent.IDLE)
	assert_eq(sim.outcome, "ficaram")


func test_leaving_too_late_is_caught_by_the_eco() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_do({"type": "group.propose", "plan": "esperar"})
	_until("03:49")
	assert_eq(sim.group.state, MaraAgent.IDLE, "holding for the operator's word")
	_until("03:51")
	assert_eq(sim.group.route_id, "viaduto", "Teo's patience ran out at 03:50")
	# The yard gate was never opened: breaking the lock and the viaduct take 25 minutes in the open.
	_until("04:15")
	assert_eq(sim.group.state, MaraAgent.LOST)
	assert_eq(sim.outcome, "perdidos")


func test_hellem_finds_the_cabinet_key() -> void:
	assert_true(sim.task_available("find_plan"))
	assert_false(sim.task_available("look_cam04"), "nothing to look at yet")
	assert_true(_do({"type": "mara.task", "task": "find_plan"})["accepted"])
	sim.advance(61.0)
	# She finds the key (cabinet_key.spotted), not the plans: the drawer waits for it to be unlocked.
	assert_true(sim.world.is_flag("cabinet_key.spotted"), "her light turned up the key")
	assert_false(sim.signals.is_discovered("A0"), "the plans are not read until the cabinet is unlocked")
	assert_true(lines.has("m03.mara.key_found"))
	assert_false(sim.task_available("find_plan"), "a one-off errand")


func test_hellem_recognises_herself() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R5"])
	sim.advance(1.0)
	assert_true(lines.has("m03.mara.saw_r5"))
	assert_true(sim.task_available("look_cam04"))
	var trust := sim.world.trust
	_do({"type": "mara.task", "task": "look_cam04"})
	sim.advance(31.0)
	assert_true(sim.world.is_flag("hellem.saw_double"))
	assert_eq(sim.world.trust, trust + 5)


func test_cam03_is_dead_if_k_was_cut() -> void:
	sim.apply_carry({"outcome": "corte", "trust": 50, "teo_heard": 0, "k_cut": true})
	assert_true(sim.world.is_flag("k.cut"))


func test_results_carry_the_drawer_and_the_montage() -> void:
	_contact()
	_do({"type": "mara.task", "task": "find_plan"})   # Hellem finds the cabinet key
	_until("02:53")
	# Picking the key up and unlocking the cabinet is what forces the jammed drawer (G214).
	sim.world.set_flag("found.cabinet_key", true)
	sim.signals.discover("A0", sim.clock.time_s)
	sim.signals.discover("G214", sim.clock.time_s)
	sim.world.set_flag("found.drawer214", true)
	_observe_all(["R1", "R2", "R3", "R4", "R5"])
	_solve_montage()
	_until("04:15")
	var results := sim.campaign_results()
	assert_true(results["drawer_214"])
	assert_true(results["montage"])
	assert_eq(results["outcome"], "incendio")


func test_save_and_load_keep_the_group_and_the_montage() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R3", "R4"])
	_do({"type": "timeline.move", "thread": "aurora", "clip": "R4", "step": 0, "swap": true})
	_do({"type": "group.propose", "plan": "esperar"})
	var copy := Simulation.create("m03")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_eq(copy.timeline.arrangement["aurora"]["other"], ["R4"])
	assert_eq(copy.timeline.arrangement["aurora"]["tonight"], sim.timeline.arrangement["aurora"]["tonight"])
	assert_true(copy.world.is_flag("group.hold"))
	assert_eq(copy.group.state, sim.group.state)


## The corner objective (data/hints/m03.json) for the present state: first matching rule.
func _objective() -> String:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints/m03.json"))
	for rule in data["objectives"]:
		if Condition.evaluate((rule as Dictionary).get("when", {}), sim):
			return str(rule["text"])
	return ""


## Playtest 03, night 3: once Teo took the yard way the corner still said "decide", and on the way it
## said to follow them on CAM-04, which only shows Rua Aurora (an empty street), with Teo saying
## "watch us on that camera".
func test_the_objective_and_teo_follow_the_viaduct_plan() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	assert_eq(_objective(), "obj.m03.decide")
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	assert_eq(_objective(), "obj.m03.plan_viaduto", "the gate is still shut")
	_until("03:10")
	_do({"type": "power.switch", "load": "gate_patio", "on": true})
	sim.advance(61.0)
	assert_eq(_objective(), "obj.m03.plan_viaduto_open")
	_until("03:31")
	assert_eq(_objective(), "obj.m03.follow_yard")
	assert_true(lines.has("m03.teo.leaving_yard"))
	assert_false(lines.has("m03.teo.leaving"), "not 'watch us on that camera': it cannot see the yard")
	_until("03:50")
	assert_eq(_objective(), "obj.m03.done")


func test_holding_on_the_viaduct_plan_leaves_by_the_yard() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_do({"type": "group.propose", "plan": "esperar"})
	_until("03:51")
	assert_eq(sim.group.route_id, "viaduto")
	assert_true(lines.has("m03.teo.leaving_late_yard"))
	assert_false(lines.has("m03.teo.leaving_late"), "it said 'we're going through the tram'")


func test_staying_in_the_basement_leaves_nothing_to_decide() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R2", "R3", "R4"])
	_solve_montage()
	_do({"type": "group.propose", "plan": "ficar", "evidence": "T1"})
	assert_eq(_objective(), "obj.m03.plan_ficar")
	_until("03:40")
	assert_eq(_objective(), "obj.m03.plan_ficar")


## Playtest 03, night 3: with only the first frame on the wall the corner already asked for the
## montage. It asks once the frames the montage needs (R2, R3, R4) are in.
func test_one_frame_does_not_ask_for_the_montage() -> void:
	_contact()
	_until("02:30")
	_observe_all(["R1", "R4"])
	assert_eq(_objective(), "obj.m03.watch", "one frame of the other version: nothing to put in order")
	_observe_all(["R5", "R3"])
	assert_eq(_objective(), "obj.m03.watch")
	_observe_all(["R2"])
	assert_eq(_objective(), "obj.m03.timeline")


## Playtest 03: A3 came in at place 2 of tonight's string while the player had begun arranging, every
## card after it shifted, and his next click moved the wrong one. Before the first move a new clip
## goes in by its stamp (the naive montage); after it, to the end of the string.
func test_a_clip_found_after_arranging_goes_to_the_end() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R3", "R4"])
	var before: Array = (sim.timeline.arrangement["aurora"]["tonight"] as Array).duplicate()
	_do({"type": "timeline.move", "thread": "aurora", "clip": "R4", "step": 0, "swap": true})
	_observe_all(["R5"])   # stamped 02:41: by its stamp it would go near the front
	var row: Array = sim.timeline.arrangement["aurora"]["tonight"]
	assert_eq(row.back(), "R5")
	before.erase("R4")
	assert_eq(row.slice(0, row.size() - 1), before, "nothing already pinned moved")
	var copy := Simulation.create("m03")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_true(copy.timeline.touched.has("aurora"), "a loaded night remembers it")


## Playtest 03: Teo called at 02:26 while CHECK ran its two minutes in a moment; only "[carrier]"
## showed. The call is still ringing after the check, and the check says so.
func test_a_call_during_the_check_is_told_and_still_rings() -> void:
	_until("02:25")
	var r := _do({"type": "timeline.check", "thread": "aurora"})
	assert_eq(r["call"], "teo")
	assert_true(sim.world.is_flag("teo.calling"))
	assert_false(sim.world.is_flag("teo.contacted"))
	assert_true(lines.has("m03.teo.call"))
	var again := _do({"type": "timeline.check", "thread": "aurora"})
	assert_eq(again["call"], "", "a call already ringing before the check is not news")
	_do({"type": "radio.tune", "station": "teo"})
	_do({"type": "group.answer"})


## Playtest 03: T1, the montage that convinces Teo, came last in the radio's argument list, under
## A3 and R1–R5. What the player worked out comes first, then the rest newest first.
func test_the_argument_list_puts_conclusions_first() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R2", "R3", "R4"])
	sim.advance(10.0)
	_observe_all(["R5"])
	_solve_montage()
	var order := RadioConsole.argument_order(sim)
	assert_true(order.size() > 3)
	assert_eq(order.slice(0, 2), ["T1", "T2"], "the montage's deductions on top")
	assert_lt(order.find("R5"), order.find("R1"), "then the newest first")
	assert_lt(order.find("R1"), order.find("R2"), "found together: in the mission's order")
	assert_lt(order.find("A1"), order.find("A3"), "Teo's first words (02:27) under the relay log (02:44)")
	var ids := sim.signals.discovered_ids()
	ids.sort()
	var sorted := order.duplicate()
	sorted.sort()
	assert_eq(sorted, ids, "every discovered signal, once")


## Two loads shed so the 2 U pulse fits, then the pulse.
func _trip_se07() -> void:
	_do({"type": "power.switch", "load": "recorder", "on": false})
	_do({"type": "power.switch", "load": "cam02", "on": false})
	_do({"type": "power.switch", "load": "relay_se07", "on": true})


## Advances until Teo says a line (at most `limit` seconds).
func _until_line(key: String, limit: float = 5400.0) -> void:
	var t := 0.0
	while not lines.has(key) and t < limit:
		sim.advance(5.0)
		t += 5.0
	assert_true(lines.has(key), "%s was said" % key)


## Allan, 15/10 (PLAYTEST 03, night 3, problem 2): tripping SE-07 when Teo says "At the tram" has to
## work. The arc now comes late in the tram stretch (hazard.at 0.8): a pulse sent on his word lands
## before it.
func test_tripping_se07_on_teos_word_at_the_tram_holds() -> void:
	_contact()
	_until_line("m03.teo.at_tram")
	sim.advance(20.0)   # a moment to react and reach the field controls
	_trip_se07()
	sim.advance(61.0)
	assert_eq(sim.world.fact("tracao.aurora"), "desligada")
	assert_false(sim.world.is_flag("aurora.merged"), "the pulse landed before the arc")
	_until("04:15")
	assert_eq(sim.outcome, "aurora")


## A pulse that lands after the arc is too late, and the report says when it came and when the arc did.
func test_a_late_trip_is_told_in_the_report() -> void:
	_contact()
	_until_line("m03.teo.at_tram")
	sim.advance(110.0)
	_trip_se07()
	sim.advance(61.0)
	assert_true(sim.world.is_flag("aurora.merged"), "the arc came first")
	assert_true(sim.world.is_flag("se07.late"))
	_until("04:15")
	assert_eq(sim.outcome, "incendio")
	var report := "\n".join(EndingCard.report("incendio", sim))
	var tripped := str(sim.world.fact("se07.tripped_at"))
	var arc := str(sim.world.fact("aurora.arc_at"))
	assert_true(tripped.begins_with("03:3"), tripped)
	assert_true(report.contains(tripped) and report.contains(arc), report)
	assert_false(report.contains("{fact:"), "every time filled in")


## Tripped too early, the report keeps the plain lines (SE-07 closed itself again before they came).
func test_an_early_trip_keeps_the_plain_report() -> void:
	_contact()
	_until("03:00")
	_trip_se07()
	_until("04:15")
	assert_eq(sim.outcome, "incendio")
	assert_false(sim.world.is_flag("se07.late"))
	assert_eq(EndingCard.report_variant("incendio", sim), "")


## A save made after reordering tonight's string only (no ↕, no check) still counts as arranged.
func test_a_reordered_string_is_still_arranged_after_loading() -> void:
	_contact()
	_until("02:45")
	_observe_all(["R1", "R3", "R4"])
	_do({"type": "timeline.move", "thread": "aurora", "clip": "R4", "step": -2, "swap": false})
	var copy := Simulation.create("m03")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_true(copy.timeline.touched.has("aurora"))
	var fresh := Simulation.create("m03")
	var untouched := Simulation.create("m03")
	fresh.from_dict(JSON.parse_string(JSON.stringify(untouched.to_dict())))
	assert_false(fresh.timeline.touched.has("aurora"), "a night not arranged yet keeps the stamp order")
