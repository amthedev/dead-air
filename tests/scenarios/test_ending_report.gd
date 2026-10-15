extends GutTest
## The shift report on the ending card says what really decided the night. One outcome can be
## reached in opposite ways (13/10 playtest: a player who proved the bridge camera wrong and led
## Hellem through the yard read "she was not convinced in time"), so mission.json
## "report_variants" picks the lines by how the night went (EndingCard.report_variant).

var sim: Simulation


func _until(hhmm: String) -> void:
	sim.advance(maxf(0.0, sim.time_until(hhmm)))


func _do(intent: Dictionary) -> Dictionary:
	var result := sim.apply(intent)
	assert_true(result.get("ok", false), "intent %s failed: %s" % [intent, result])
	return result


func _run_to_end() -> void:
	sim.advance(3 * 3600.0)
	assert_true(sim.ended, "night ended")


func _report() -> String:
	return "\n".join(EndingCard.report(sim.outcome, sim))


## The text of a report line; the key must exist, or a missing line would pass as "absent".
func _line(key: String) -> String:
	var text := str(TranslationServer.translate(key))
	assert_ne(text, key, "%s is translated" % key)
	return text


func _assert_report(has: Array[String], lacks: Array[String]) -> void:
	var report := _report()
	for key in has:
		assert_string_contains(report, _line(key))
	for key in lacks:
		assert_false(report.contains(_line(key)), "the report should not say %s" % key)


# ---------------------------------------------------------------- night 1

func _m01() -> void:
	sim = Simulation.create("m01")
	_until("03:02:30")
	_do({"type": "radio.answer"})


## Sensor + the bulletin's dependency on CAM-01: she doubts the road.
func _doubt_deck() -> void:
	_do({"type": "signal.observe", "id": "S03"})
	_do({"type": "signal.observe", "id": "S01"})
	_do({"type": "signal.inspect", "id": "S01"})
	assert_true(_do({"type": "radio.contest", "evidence": "S03"})["accepted"], "she doubts the road")


func _ride_elevator() -> void:
	var guard := 0
	while not (sim.mara.current_segment().get("id", "") == "elevator_wait" and sim.mara.is_waiting()):
		sim.advance(10.0)
		guard += 1
		if guard >= 600:
			fail_test("Hellem never reached the elevator")
			return
	_do({"type": "power.switch", "load": "cam01", "on": false})
	assert_eq(_do({"type": "power.switch", "load": "elevator", "on": true})["result"], "ok")


func test_long_way_led_by_the_player() -> void:
	_m01()
	_doubt_deck()
	_do({"type": "signal.observe", "id": "S07"})
	assert_true(_do({"type": "radio.propose", "route": "long", "evidence": "S07"})["accepted"])
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
	_do({"type": "radio.tell_overpass"})
	_ride_elevator()
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_LONG)
	assert_eq(EndingCard.report_variant(sim.outcome, sim), "led")
	_assert_report(["end.rota_longa.decided.led", "end.rota_longa.other.led"],
		["end.rota_longa.decided", "end.rota_longa.other"])


func test_long_way_she_took_alone_keeps_the_old_lines() -> void:
	_m01()
	_do({"type": "signal.observe", "id": "S02"})
	for i in 4:   # arguments that prove nothing: 50 − 4×3 = 38, she leaves at 03:35
		_do({"type": "radio.contest", "evidence": "S02"})
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
	_do({"type": "radio.tell_overpass"})   # over the overpass she makes it before the Eco
	_until("03:36")
	assert_eq(sim.mara.route_id, "long", "she left on her own")
	_ride_elevator()
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_LONG)
	assert_eq(EndingCard.report_variant(sim.outcome, sim), "")
	_assert_report(["end.rota_longa.decided", "end.rota_longa.other"],
		["end.rota_longa.decided.led", "end.rota_longa.other.led"])


func test_long_way_alone_after_she_doubted_the_road() -> void:
	_m01()
	_doubt_deck()   # 55
	for i in 4:   # a walkway with nothing to show for it, four times: 55 − 4×5 = 35
		assert_false(_do({"type": "radio.propose", "route": "walkway"})["accepted"])
	_do({"type": "signal.observe", "id": "S07"})
	_do({"type": "signal.read", "id": "S07"})   # the chained gate read on the board
	_do({"type": "radio.tell_overpass"})
	_until("03:36")
	assert_eq(sim.mara.route_id, "long", "she left on her own")
	_ride_elevator()
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_LONG)
	_assert_report(["end.rota_longa.decided.doubted", "end.rota_longa.other.doubted"],
		["end.rota_longa.decided", "end.rota_longa.decided.led", "end.rota_longa.other"])


func test_crossing_by_the_walkway_offers_the_tunnel() -> void:
	_m01()
	_doubt_deck()
	_do({"type": "power.switch", "load": "sg_n2", "on": true})
	sim.advance(241.0)
	_do({"type": "signal.observe", "id": "S04"})
	_do({"type": "power.switch", "load": "sg_n2", "on": false})
	assert_true(_do({"type": "radio.propose", "route": "walkway", "evidence": "S04"})["accepted"])
	sim.advance(5.0)
	_do({"type": "power.switch", "load": "gate_walkway", "on": true})
	_ride_elevator()
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)
	# The variant has no "decided" line of its own: the plain one is used.
	_assert_report(["end.travessia.decided", "end.travessia.other.walkway"],
		["end.travessia.other", "end.travessia.other.tunnel"])


func test_crossing_by_the_tunnel_offers_the_walkway() -> void:
	_m01()
	_doubt_deck()
	_do({"type": "robot.state", "docked": false, "moving": true})
	_do({"type": "robot.interact", "target": "valve_v3"})
	_do({"type": "power.switch", "load": "cam03", "on": false})
	assert_eq(_do({"type": "power.switch", "load": "pump", "on": true})["result"], "ok")
	assert_true(_do({"type": "radio.propose", "route": "tunnel"})["accepted"])
	_run_to_end()
	assert_eq(sim.outcome, Simulation.OUTCOME_CROSSING)
	_assert_report(["end.travessia.decided", "end.travessia.other.tunnel"],
		["end.travessia.other", "end.travessia.other.walkway"])


func test_report_without_a_simulation_uses_the_plain_lines() -> void:
	var report := "\n".join(EndingCard.report(Simulation.OUTCOME_LONG, null))
	assert_string_contains(report, _line("end.rota_longa.decided"))


# ---------------------------------------------------------------- night 3

const OTHER := ["R2", "R3", "R4", "R5"]


func _m03() -> void:
	sim = Simulation.create("m03")
	_do({"type": "radio.tune", "station": "teo"})
	_until("02:27")
	_do({"type": "group.answer"})
	_until("02:45")
	for id in ["R2", "R3", "R4"]:
		_do({"type": "signal.observe", "id": id})
	var tonight: Array = []
	for id in sim.timeline.arrangement["aurora"]["tonight"]:
		if not OTHER.has(id):
			tonight.append(id)
	var other: Array = []
	for id in OTHER:
		if sim.signals.is_discovered(id):
			other.append(id)
	_do({"type": "timeline.arrange", "thread": "aurora", "tonight": tonight, "other": other})
	_do({"type": "timeline.check", "thread": "aurora"})


func test_lost_after_teo_waited_for_the_word() -> void:
	_m03()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_do({"type": "group.propose", "plan": "esperar"})
	_until("04:15")
	assert_eq(sim.outcome, "perdidos")
	_assert_report(["end.perdidos.decided.waited", "end.perdidos.other.waited"],
		["end.perdidos.decided", "end.perdidos.other"])


func test_lost_by_a_late_go_now_keeps_the_old_lines() -> void:
	_m03()
	_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})
	_do({"type": "group.propose", "plan": "esperar"})
	_until("03:48")
	# The operator's own word, too late: 25 minutes in the open with the yard gate shut.
	assert_true(_do({"type": "group.propose", "plan": "agora"})["accepted"])
	_until("04:15")
	assert_eq(sim.outcome, "perdidos")
	_assert_report(["end.perdidos.decided", "end.perdidos.other"], ["end.perdidos.decided.waited"])


func test_stayed_by_the_players_plan_keeps_the_old_lines() -> void:
	_m03()
	assert_true(_do({"type": "group.propose", "plan": "ficar", "evidence": "T1"})["accepted"])
	_until("04:15")
	assert_eq(sim.outcome, "ficaram")
	_assert_report(["end.ficaram.decided", "end.ficaram.other"], ["end.ficaram.decided.waited"])


func test_a_new_plan_after_half_three_sets_them_off() -> void:
	# (Allan, 14/10: past 03:30 a new plan no longer waits for "go now" — Teo goes on it at once.)
	_m03()
	_do({"type": "group.propose", "plan": "ficar", "evidence": "T1"})
	_until("03:31")
	assert_true(_do({"type": "group.propose", "plan": "viaduto", "evidence": "T1"})["accepted"])
	sim.advance(5.0)
	assert_eq(sim.group.route_id, "viaduto", "Teo leaves on the new plan without waiting for the word")
	_until("04:15")
	assert_ne(sim.outcome, "ficaram")
