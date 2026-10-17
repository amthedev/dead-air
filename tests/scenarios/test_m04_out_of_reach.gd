extends GutTest
## Chapter 4 "Out of Reach" (docs/CHAPTER_04.md): the Line K gallery, the repeater chain, the
## battery, the wrong plan, the lab 49/K, Hellem's scar and her choice, and every ending.

var sim: Simulation
var lines: Array[String] = []

const SPEED := 1.4   # the robot's metres per real second (RobotBody.SPEED); 2 game s per real s
const REVEAL_S := 23.0   # game seconds: the lab video's reveal is read before Hellem answers it


func before_each() -> void:
	sim = Simulation.create("m04")
	# door K-49 found behind the archive shelf on an earlier night (it is never found for you: Allan 17/10)
	sim.world.set_flag("k49.found", true)
	lines.clear()
	sim.line_requested.connect(func(key: String, _heard: bool) -> void: lines.append(key))


func _do(intent: Dictionary) -> Dictionary:
	var r := sim.apply(intent)
	assert_true(r.get("ok", false), "intent %s failed: %s" % [intent, r])
	return r


func _node(id: String) -> Vector2:
	return sim.knet.nodes[id]


## Drives the robot through the given points a metre at a time, at its real speed.
func _drive(points: Array, light: bool = true) -> void:
	_do({"type": "robot.state", "moving": true, "light": light, "docked": false})
	var at: Vector2 = sim.robot_pos if sim.robot_pos.x < 1e5 else points[0]
	for target in points:
		var to: Vector2 = target
		while at.distance_to(to) > 0.01:
			at = at.move_toward(to, 1.0)
			_do({"type": "robot.at", "x": at.x, "z": at.y})
			sim.advance(2.0 / SPEED)
	_do({"type": "robot.state", "moving": false})


func _route(ids: Array) -> Array:
	return ids.map(func(id: String) -> Vector2: return _node(id))


## The robot from the dock down to the gallery's foot (Sala K, the ramp).
func _to_gallery() -> void:
	_drive([Vector2(0, -1.5), Vector2(0, -12), Vector2(-8.4, -12), _node("SK"), _node("N0")])


func _antenna() -> void:
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(181.0)
	_do({"type": "mara.task", "task": "lower_antenna"})
	sim.advance(91.0)


func _drop_at(ids: Array) -> void:
	for id in ids:
		_drive([_node(id)])
		_do({"type": "robot.drop_repeater"})


func test_starts_with_the_plan_and_three_repeaters() -> void:
	assert_almost_eq(sim.robot.battery, 90.0, 0.01)
	sim.advance(15.0)
	assert_true(sim.signals.is_discovered("P1"))
	assert_eq(sim.repeaters_left, 3)
	assert_true(sim.world.is_flag("mara.in_station"))


func test_only_the_gallery_is_line_k() -> void:
	_do({"type": "robot.at", "x": 0.0, "z": -20.0})
	assert_false(sim.robot_in_k, "service tunnel")
	_do({"type": "robot.at", "x": -9.8, "z": -12.0})
	assert_false(sim.robot_in_k, "inside Sala K")
	_do({"type": "robot.at", "x": -8.4, "z": -40.0})
	assert_true(sim.robot_in_k)
	assert_between(sim.k_signal(), 0.05, 0.22, "Sala K's rack alone: a weak link (Allan 17/10: the antenna is needed)")


func test_the_link_dies_past_the_second_junction() -> void:
	_do({"type": "robot.at", "x": _node("N3").x, "z": _node("N3").y})
	assert_between(sim.k_signal(), 0.2, 0.4)
	_do({"type": "robot.at", "x": _node("N5").x, "z": _node("N5").y})
	assert_almost_eq(sim.k_signal(), 0.0, 0.01, "nothing reaches the collapse without a repeater")


func test_bends_cost_signal() -> void:
	# N6 is 30 m west of N3 in a straight line; N1 is 30 m north of N3, so round one corner.
	var straight := sim.knet.link(_node("N3"), _node("N6"))
	var round_corner := sim.knet.link(_node("N1"), _node("N3") + Vector2(-30, 0))
	assert_almost_eq(straight - sim.knet.link(_node("N3"), _node("N3") + Vector2(-30, 0)), 0.0, 0.001)
	assert_lt(round_corner, straight - 0.1, "60 m and a bend")
	assert_eq(int(sim.knet.path(_node("SK"), _node("LAB"))["bends"]), 4)


func test_repeaters_extend_the_link_to_the_lab() -> void:
	_antenna()   # (without it no repeater holds: test_the_lab_needs_the_antenna)
	_to_gallery()
	_drop_at(["N1", "N3", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	assert_gt(sim.k_signal(), 0.05, "the robot can be driven in the lab")
	assert_eq(sim.repeaters_left, 0)
	assert_false(sim.apply({"type": "robot.drop_repeater"})["ok"], "only three")


func test_hellem_cuts_the_door_and_gets_the_scar() -> void:
	assert_false(sim.task_available("lower_antenna"), "the shaft is behind a welded door")
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(181.0)
	assert_true(sim.world.is_flag("hellem.scar"))
	assert_true(lines.has("m04.mara.scar"))
	assert_true(sim.task_available("lower_antenna"))


func test_the_antenna_and_the_corners_carry_the_video() -> void:
	_antenna()
	assert_eq(sim.k_base()["q"], 0.95)
	_to_gallery()
	_drop_at(["N3", "N6", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	assert_true(sim.world.is_flag("lab.reached"))
	assert_gt(sim.k_signal(), 0.38)


func test_picking_a_repeater_back_up() -> void:
	_to_gallery()
	_drop_at(["N1"])
	assert_eq(sim.repeaters_left, 2)
	_do({"type": "robot.pick_repeater"})
	assert_eq(sim.repeaters_left, 3)
	assert_eq(sim.repeaters.size(), 0)


func test_exploring_finds_the_plan_is_wrong() -> void:
	_to_gallery()
	_drop_at(["N1"])
	_drive(_route(["N3", "N5"]))
	assert_true(sim.signals.is_discovered("X1"), "the south tunnel ends in rubble")
	var conflicts := sim.signals.conflicts()
	assert_eq(conflicts.size(), 1)
	_drive(_route(["N3", "N6"]))
	assert_true(sim.signals.is_discovered("X2"), "a west gallery the plan does not show")


func test_the_gallery_drains_the_battery_faster() -> void:
	_do({"type": "robot.state", "moving": true, "light": true, "docked": false})
	_do({"type": "robot.at", "x": 0.0, "z": -20.0})
	var before := sim.robot.battery
	sim.advance(60.0)
	var outside := before - sim.robot.battery
	_do({"type": "robot.at", "x": -8.4, "z": -40.0})
	before = sim.robot.battery
	sim.advance(60.0)
	assert_almost_eq((before - sim.robot.battery) / outside, 1.6, 0.01)


func test_a_careful_round_trip_just_makes_it() -> void:
	_antenna()
	_to_gallery()
	_drop_at(["N3", "N6", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	_do({"type": "robot.interact", "target": "lab_tape"})
	_drive(_route(["N8", "N7", "N6", "N3", "N1", "N0", "SK"]) + [Vector2(-8.4, -12), Vector2(0, -12), Vector2(0, -1.5)])
	assert_gt(sim.robot.battery, 0.0, "home with %.1f%% left" % sim.robot.battery)
	assert_lt(sim.robot.battery, 20.0, "but not much")


func test_the_k_cells_recharge_and_bring_the_eco_forward() -> void:
	_to_gallery()
	_drive(_route(["N1", "N2"]))
	var before := sim.robot.battery
	_do({"type": "robot.interact", "target": "k_cells"})
	sim.advance(60.0)
	assert_gt(sim.robot.battery, before + 20.0)
	assert_true(sim.world.is_flag("k.fed"))
	assert_true(lines.has("m04.mara.k_fed"))
	sim.advance(sim.time_until("04:06:30"))
	assert_true(sim.eco_active, "the Eco came six minutes early")
	assert_true(sim.world.is_flag("robot.lost"), "and the robot was still in the gallery")


func test_the_video_needs_a_steady_link() -> void:
	_to_gallery()
	_drop_at(["N1", "N3", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	_do({"type": "robot.interact", "target": "lab_projector"})
	sim.advance(125.0)
	assert_false(sim.signals.is_discovered("L2"), "too weak: only broken frames reached the station")
	assert_false(sim.world.is_flag("lab.playing"))


func test_the_video_reaches_the_station_and_is_recorded() -> void:
	_antenna()
	_to_gallery()
	_drop_at(["N3", "N6", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	_do({"type": "robot.interact", "target": "lab_console"})
	assert_true(sim.signals.is_discovered("L1"))
	_do({"type": "power.switch", "load": "cam01", "on": false})
	_do({"type": "power.switch", "load": "tape_deck", "on": true})
	assert_true(sim.power.breaker_ok)
	_do({"type": "robot.interact", "target": "lab_projector"})
	sim.advance(95.0)
	assert_true(sim.signals.is_discovered("L2"))
	assert_true(sim.world.is_flag("lab.video_recorded"))
	sim.advance(sim.time_until("04:15"))
	assert_eq(sim.outcome, "gravado")
	assert_true(sim.world.is_flag("robot.lost"), "nobody drove it home")


func test_hellem_stays_and_confesses_with_trust() -> void:
	sim.world.trust = 65
	sim.signals.discover("L2", sim.clock.time_s)
	sim.advance(REVEAL_S)
	assert_true(sim.signals.is_discovered("H1"))
	assert_true(lines.has("m04.mara.confess"))
	assert_true(sim.world.is_flag("mara.in_station"))


func test_hellem_leaves_without_trust() -> void:
	sim.world.trust = 50
	sim.signals.discover("L2", sim.clock.time_s)
	sim.advance(REVEAL_S)
	assert_true(sim.world.is_flag("hellem.left"))
	assert_false(sim.world.is_flag("mara.in_station"))
	assert_false(sim.apply({"type": "mara.task", "task": "cut_k49"})["ok"], "she is gone")


func test_telling_her_the_truth_first_keeps_her() -> void:
	sim.world.trust = 52
	assert_false(sim.apply({"type": "mara.task", "task": "tell_truth"}).get("accepted", false), "nothing to tell before the lab console")
	sim.signals.discover("L1", sim.clock.time_s)   # the robot found the console with your name on it
	_do({"type": "mara.task", "task": "tell_truth"})
	sim.advance(21.0)
	assert_eq(sim.world.trust, 62)
	sim.signals.discover("L2", sim.clock.time_s)
	sim.advance(REVEAL_S)
	assert_true(sim.world.is_flag("hellem.confessed"))


func test_bringing_the_master_tape_home() -> void:
	_to_gallery()
	_drop_at(["N1", "N3", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	_do({"type": "robot.interact", "target": "lab_tape"})
	_drive(_route(["N8", "N7", "N6", "N3", "N1", "N0", "SK"]) + [Vector2(-8.4, -12), Vector2(0, -12), Vector2(0, -1.5)], false)
	_do({"type": "robot.state", "docked": true})
	sim.advance(1.0)
	assert_true(sim.world.is_flag("lab.tape_home"))
	assert_true(sim.signals.is_discovered("L2"), "Hellem puts the tape on: it cannot be kept from her (audit 13/10)")
	sim.advance(REVEAL_S)
	assert_true(sim.world.is_flag("hellem.confessed") or sim.world.is_flag("hellem.left"), "and she reacts to it")
	_do({"type": "power.switch", "load": "cam01", "on": false})
	_do({"type": "power.switch", "load": "tape_deck", "on": true})
	_do({"type": "tape.play", "tape": "lab_master"})
	assert_true(sim.signals.is_discovered("L2"))
	sim.advance(sim.time_until("04:15"))
	assert_eq(sim.outcome, "fita")
	assert_false(sim.world.is_flag("robot.lost"))


func test_reaching_the_lab_and_losing_everything() -> void:
	_to_gallery()
	_drop_at(["N1", "N3", "N7"])
	_drive(_route(["N7", "N8", "LAB"]))
	sim.advance(sim.time_until("04:15"))
	assert_eq(sim.outcome, "cego")


func test_never_reaching_the_lab() -> void:
	sim.advance(sim.time_until("04:15"))
	assert_eq(sim.outcome, "fora_de_alcance")
	assert_false(sim.world.is_flag("robot.lost"), "it never left the station")
	assert_eq(EndingCard.report_variant(sim.outcome, sim), "", "the plan's wrong turn is the lesson")


## Playtest 03, night 4: the robot found the west gallery and died on its way to the lab; the
## report said "the plan is wrong, the way turns west", which the player had already found.
func test_out_of_battery_in_the_west_gallery_says_so() -> void:
	_to_gallery()
	_drive(_route(["N1", "N3", "N6"]))
	assert_true(sim.signals.is_discovered("X2"))
	sim.robot.battery = 0.0
	sim.advance(sim.time_until("04:15"))
	assert_eq(sim.outcome, "fora_de_alcance")
	assert_eq(EndingCard.report_variant(sim.outcome, sim), "battery")
	var report := "\n".join(EndingCard.report(sim.outcome, sim))
	assert_string_contains(report, str(TranslationServer.translate("end.fora_de_alcance.other.battery")))


func test_teo_sees_the_robot_from_the_platform() -> void:
	sim.apply_carry({"outcome": "aurora", "trust": 70, "group_safe": true})
	_do({"type": "radio.tune", "station": "teo"})
	sim.advance(sim.time_until("03:06"))
	assert_true(lines.has("m04.teo.call"))
	_to_gallery()
	_drop_at(["N1"])
	_drive(_route(["N3", "N4"]))
	assert_true(sim.signals.is_discovered("X3"))
	assert_true(lines.has("m04.teo.robot"))


func test_save_and_load_keep_the_chain() -> void:
	_to_gallery()
	_drop_at(["N1"])
	var copy := Simulation.create("m04")
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	assert_eq(copy.repeaters.size(), 1)
	assert_eq(copy.repeaters_left, 2)
	assert_true(copy.robot_in_k)
	assert_almost_eq(copy.k_signal(), sim.k_signal(), 0.001)


func test_cutting_k_on_night_2_weakens_the_gallery() -> void:
	# 13/10 audit: the Sala K rack still relayed at 0.82 after its fuse was pulled on night 2.
	var cut := Simulation.create("m04")
	cut.apply_carry({"outcome": "aurora", "trust": 60, "k_cut": true})
	assert_true(cut.world.is_flag("k.cut"))
	assert_almost_eq(float(cut.k_base()["q"]), 0.12, 0.001, "its rack is dead: a weaker line still")
	cut.world.set_flag("k.antenna", true)
	assert_almost_eq(float(cut.k_base()["q"]), 0.95, 0.001, "the antenna down the K-49 shaft makes up for it")


## The objective the night shows now (data/hints/m04.json, first rule that holds).
func _objective() -> String:
	var hints: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hints/m04.json"))
	for rule in hints["objectives"]:
		if Condition.evaluate(rule.get("when", {}), sim):
			return str(rule["text"])
	return ""


## PLAYTEST 03 n4 #5: the note with the player's name on the lab's slide lasted 3 s and Hellem's
## confession came on top of it. The note now holds (signals.json "note_seconds", real seconds) and
## she answers only once it has been read.
func test_hellem_waits_until_the_reveal_has_been_read() -> void:
	sim.world.trust = 65
	sim.signals.discover("L2", sim.clock.time_s)
	sim.advance(10.0)
	assert_false(lines.has("m04.mara.confess"), "not while the name is still on screen")
	assert_false(sim.signals.is_discovered("H1"))
	sim.advance(REVEAL_S - 10.0)
	assert_true(lines.has("m04.mara.confess"), "then she answers it")
	var hold := float(sim.signals.definition("L2").get("note_seconds", 0.0))
	assert_gte(hold, 8.0, "the reveal's note stays long enough to read")
	var gate := 0.0
	var events: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/m04/events.json"))
	for ev in events["events"]:
		if ev["id"] == "hellem_hears":
			for c in ev["when"]["all"]:
				if c.has("discovered_for"):
					gate = float(c["gte"])
	var scale := float(sim.mission_data()["time_scale"])
	assert_gte(gate / scale, hold + 1.0, "her answer waits for the note to go (game s / time scale = real s)")


func test_she_reacts_to_the_tape_after_the_reveal_too() -> void:
	sim.world.trust = 50
	sim.signals.discover("L2", sim.clock.time_s)
	sim.advance(2.0)
	assert_false(sim.world.is_flag("hellem.left"), "the name first")
	sim.advance(REVEAL_S)
	assert_true(sim.world.is_flag("hellem.left"))


## PLAYTEST 03 n4 #7: the antenna almost went unnoticed (nothing spoke of door K-49).
func test_hellem_reminds_of_door_k49_at_the_start() -> void:
	sim.advance(sim.time_until("02:52"))
	assert_true(lines.has("m04.mara.k49_hint"))
	assert_lt(lines.find("m04.mara.start"), lines.find("m04.mara.k49_hint"), "after the opening")


func test_no_k49_reminder_once_she_is_on_it() -> void:
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(sim.time_until("02:52"))
	assert_false(lines.has("m04.mara.k49_hint"))


func test_no_k49_reminder_when_k_was_cut() -> void:
	sim.world.set_flag("k.cut", true)   # night 2's fuse: her k_dead line already names the shaft
	sim.advance(sim.time_until("02:52"))
	assert_true(lines.has("m04.mara.k_dead"))
	assert_false(lines.has("m04.mara.k49_hint"))


## PLAYTEST 03 n4 #3: the K cells were first named in the end report.
func test_hellem_names_the_k_cells_when_the_robot_reaches_the_gallery() -> void:
	assert_false(lines.has("m04.mara.cells_hint"))
	_to_gallery()
	assert_true(lines.has("m04.mara.cells_hint"))


func test_the_plan_shows_the_k_cells() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("pt_BR")
	assert_true(tr("sig.P1.note").contains("CÉLULAS K"))
	TranslationServer.set_locale("en")
	assert_true(tr("sig.P1.note").contains("K CELLS"))
	TranslationServer.set_locale(locale)


func test_low_battery_points_at_the_cells_until_they_were_used() -> void:
	_to_gallery()
	sim.robot.battery = 29.0
	sim.advance(1.0)
	assert_true(lines.has("m04.mara.battery_cells"))
	assert_false(lines.has("m04.mara.battery"))


func test_low_battery_after_the_cells_just_says_turn_back() -> void:
	_to_gallery()
	sim.world.set_flag("k.fed", true)
	sim.robot.battery = 29.0


## Allan 17/10: the shelf is never pulled out for you on night four; until the operator finds the
## door behind it, Hellem has nothing to cut.
func test_no_cutting_until_the_door_is_found() -> void:
	var fresh := Simulation.create("m04")
	var r := fresh.apply({"type": "mara.task", "task": "cut_k49"})
	assert_false(bool(r.get("accepted", r.get("ok", false))), "the door is still hidden behind the shelf")
	fresh.apply({"type": "k49.found"})
	assert_true(fresh.world.is_flag("k49.found"))
	r = fresh.apply({"type": "mara.task", "task": "cut_k49"})
	assert_true(bool(r.get("accepted", r.get("ok", false))), "found: she can cut it now")


## Allan 17/10: lowering the antenna down the K-49 shaft is not an extra. Sala K's rack alone is too
## weak to feed a repeater (under connect_min), so no chain of three, wherever they stand, reaches
## the lab; with the antenna at the ramp's foot a chain does, and well enough for its video.
func _best_at_lab(fresh: Simulation) -> float:
	var spots: Array[Vector2] = []
	for n in fresh.knet.nodes:
		spots.append(fresh.knet.nodes[n])
	for e in fresh.knet.edges:   # and the middle of every tunnel
		spots.append((fresh.knet.nodes[e["a"]] + fresh.knet.nodes[e["b"]]) * 0.5)
	var lab: Vector2 = fresh.knet.nodes["LAB"]
	var base := fresh.k_base()
	var best := fresh.knet.signal_at(lab, base["pos"], float(base["q"]), [])
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			for k in range(j + 1, spots.size()):
				best = maxf(best, fresh.knet.signal_at(lab, base["pos"], float(base["q"]), [spots[i], spots[j], spots[k]]))
	return best


func test_the_lab_needs_the_antenna() -> void:
	var fresh := Simulation.create("m04")
	assert_lt(_best_at_lab(fresh), 0.05, "without the antenna no chain reaches the lab")
	fresh.world.set_flag("k.antenna", true)
	var video_min := float(fresh.mission_data()["k_network"]["video"]["min_signal"])
	assert_gt(_best_at_lab(fresh), video_min, "with it a chain of three carries even the video")
	sim.advance(1.0)
	assert_true(lines.has("m04.mara.battery"))
	assert_false(lines.has("m04.mara.battery_cells"))


func test_the_way_home_names_the_cells_when_the_battery_is_low() -> void:
	_to_gallery()
	sim.world.set_flag("lab.reached", true)
	sim.signals.discover("L2", sim.clock.time_s)
	sim.robot.battery = 60.0
	assert_eq(_objective(), "obj.m04.home")
	sim.robot.battery = 40.0
	assert_eq(_objective(), "obj.m04.home_cells")
	sim.world.set_flag("k.fed", true)
	assert_eq(_objective(), "obj.m04.home", "once used, no more")


## Allan 17/10: after the door he did not know what to do, and the robot "drove itself". Hellem
## says what the shaft is for once it opens, and why the robot backs up when it loses the link.
func test_hellem_points_to_the_antenna_once_the_door_opens() -> void:
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(185.0)
	assert_true(lines.has("m04.mara.after_door"), "the shaft is for the antenna")


func test_losing_the_link_without_the_antenna_is_explained() -> void:
	_to_gallery()
	_do({"type": "robot.backtrack"})
	sim.advance(2.0)
	assert_true(lines.has("m04.mara.lost_no_antenna"), "it backs up by itself: the rack does not reach")
	assert_false(lines.has("m04.mara.lost_repeater"))
	_antenna()
	_do({"type": "robot.backtrack"})
	sim.advance(2.0)
	assert_true(lines.has("m04.mara.lost_repeater"), "with the antenna: drop a repeater before the bend")


func test_the_objective_starts_at_the_hidden_door() -> void:
	sim.world.set_flag("k49.found", false)   # (before_each found it: here nobody has yet)
	assert_eq(_objective(), "obj.m04.find_door")
	sim.world.set_flag("k49.found", true)
	assert_eq(_objective(), "obj.m04.open_door")
	_do({"type": "mara.task", "task": "cut_k49"})
	sim.advance(185.0)
	assert_eq(_objective(), "obj.m04.antenna")
