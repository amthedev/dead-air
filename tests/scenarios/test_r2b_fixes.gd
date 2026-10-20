extends GutTest
## The second store-readiness review's grave findings (docs/revisao/R2b_mecanicas.md), each the way
## the reviewer reproduced it: the night-five "wait for the Echo" that ran past open claims, Hellem
## speaking (and confessing) in her sleep, Hellem "asleep" down line K from the control room's air,
## her letting go of B or the recloser heating the panel, and the portable radio after she left.

const FULL := {
	"m01": {"outcome": "travessia", "trust": 70, "recorder": true},
	"m02": {"outcome": "isolado", "trust": 70, "teo_heard": 3, "tape_k": true},
	"m03": {"outcome": "aurora", "trust": 72, "drawer_214": true, "montage": true},
	"m04": {"outcome": "fita", "trust": 75, "robot_lost": false, "hellem_left": false, "confessed": true, "video": false, "tape_home": true, "scar": true},
}


func _until(s: Simulation, hhmm: String) -> void:
	s.advance(maxf(0.0, s.time_until(hhmm)))


func test_g1_the_night_is_not_settled_while_claims_are_still_to_come() -> void:
	var s := Simulation.create("m05")
	s.apply_carry(FULL["m04"])
	s.apply_carry_all(FULL)
	_until(s, "02:51")
	s.apply({"type": "debate.counter", "claim": "E1", "evidence": "C1"})
	s.advance(1.0)
	s.apply({"type": "debate.counter", "claim": "E2", "evidence": "C5"})
	s.advance(1.0)
	s.apply({"type": "power.k_tie", "on": false})
	s.advance(1.0)
	s.apply({"type": "act", "id": "cut_riser"})
	s.apply({"type": "robot.interact", "target": "lab_breaker"})
	s.advance(40.0)
	assert_false(s.open_claims().is_empty(), "E3 came at once")
	assert_false(s.night_settled(), "no 'wait for the Echo' with a claim open or still to come")


func test_g1_the_broadcast_alone_does_not_settle_a_strong_ensaio() -> void:
	var s := Simulation.create("m05")
	s.world.set_flag("broadcast.on", true)
	_until(s, "03:51")
	assert_eq(int(s.world.flag("ensaio.hold")), 5)
	assert_false(s.night_settled(), "it would cut the broadcast at the Echo: there is still a debate to win")


func test_g2_hellem_asleep_says_nothing_until_she_wakes() -> void:
	var s := Simulation.create("m05")
	var said: Array[String] = []
	s.line_requested.connect(func(k: String, _h: bool) -> void:
		if k.begins_with("m05.mara."):
			said.append("%s:%s" % [k, s.mara_condition()]))
	s.apply({"type": "power.switch", "load": "ventilation", "on": false})
	_until(s, "03:30")
	assert_eq(s.mara_condition(), "asleep")
	for line in said:
		assert_false(line.ends_with(":asleep"), "spoke in her sleep: %s" % line)
	assert_false(s.signals.is_discovered("F6"), "no confession in her sleep")
	s.apply({"type": "power.switch", "load": "ventilation", "on": true})
	_until(s, "04:05")
	assert_ne(s.mara_condition(), "asleep")
	assert_true(said.any(func(l: String) -> bool: return l.begins_with("m05.mara.confess")), "she tells it once awake")


func test_g3_down_line_k_the_control_rooms_air_is_not_hers() -> void:
	var s := Simulation.create("m05")
	s.world.set_flag("k49.open", true)
	s.world.set_flag("robot.lost", true)
	s.world.trust = 80
	_until(s, "02:45")
	assert_true(s.apply({"type": "mara.task", "task": "descend_k"}).get("accepted", false))
	s.apply({"type": "power.switch", "load": "ventilation", "on": false})
	_until(s, "04:12:10")
	assert_true(s.world.is_flag("k.cut.lab"), "she reached the lab")
	assert_false(s.world.is_flag("hellem.lost_k"))


func test_g4_hellem_letting_go_of_b_does_not_heat_the_panel() -> void:
	var s := Simulation.create("m02")
	s.world.set_flag("mara.at_lever", true)
	s.run_effects([{"feeder_hold": {"B": 20}}])
	s.apply({"type": "power.switch", "load": "tape_deck", "on": true})
	s.apply({"type": "power.switch", "load": "robot_charger", "on": true})
	s.advance(21.0)
	assert_false(s.power.breaker_ok, "her letting go tripped it")
	assert_eq(s.fire.heat, 0.0, "but it was not the player's overload")


func test_g4_the_recloser_does_not_heat_the_panel() -> void:
	var s := Simulation.create("m02")
	s.apply({"type": "power.feeder", "feeder": "B", "on": false})
	s.apply({"type": "power.switch", "load": "tape_deck", "on": true})
	s.apply({"type": "power.switch", "load": "robot_charger", "on": true})
	s.advance(10.0)
	assert_eq(s.fire.heat, 0.0)


func test_r3_b1_her_sleep_holds_her_words_not_the_night() -> void:
	var s := Simulation.create("m04")
	var said: Array[String] = []
	s.line_requested.connect(func(k: String, _h: bool) -> void:
		if k.begins_with("m04.mara."):
			said.append("%s:%s" % [k, s.mara_condition()]))
	s.apply({"type": "power.switch", "load": "ventilation", "on": false})
	_until(s, "03:40")
	assert_eq(s.mara_condition(), "asleep")
	s.world.set_flag("robot.has_tape", true)
	s.robot.docked = true
	s.advance(5.0)
	assert_true(s.world.is_flag("lab.tape_home"), "the robot's tape is home though she sleeps (R3: the whole event waited)")
	for line in said:
		assert_false(line.ends_with(":asleep"), "spoke in her sleep: %s" % line)
	s.apply({"type": "power.switch", "load": "ventilation", "on": true})
	_until(s, "04:20")
	assert_ne(s.outcome, "fora_de_alcance")


func test_r4_a1_evidence_still_to_find_holds_the_clock() -> void:
	var s := Simulation.create("m05")
	_until(s, "03:21")
	assert_eq(str(s.world.flag("claim.E3")), "open")
	assert_false(s.signals.is_discovered("F2"), "drawer 214 not opened yet")
	assert_true(s.answerable_claims().has("E3"), "the drawer is still there to open: E3 holds the clock")


func test_r5_a_confession_that_never_comes_does_not_hold_night_five() -> void:
	var s := Simulation.create("m05")
	s.world.trust = 45   # (under 60: at 03:06 she does not confess, F6 never comes)
	_until(s, "03:10")
	assert_eq(str(s.world.flag("claim.E2")), "open")
	assert_false(s.signals.is_discovered("F6"))
	assert_false(s.answerable_claims().has("E2"), "nothing tonight can still answer E2")


func test_r5_the_generator_trap_asleep_costs_no_trust_she_never_felt() -> void:
	var s := Simulation.create("m02")
	s.apply({"type": "power.switch", "load": "ventilation", "on": false})
	_until(s, "02:30")
	if s.mara_condition() != "asleep":
		s.meters["co2"] = 2400.0
		s.advance(1.0)
	var before := s.world.trust
	s.apply({"type": "power.generator", "on": false})
	s.advance(1.0)
	assert_eq(s.world.trust, before, "held with her words while she sleeps")
