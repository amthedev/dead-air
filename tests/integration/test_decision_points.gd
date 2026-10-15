extends GutTest
## Save points right before each night's big decisions, and "Repeat from the decision" on the ending
## card (audit 15/10: "Repeat this night" meant 36 to 82 real minutes to try one decision again).


func after_each() -> void:
	get_tree().paused = false
	if Engine.get_main_loop().has_meta("load_slot"):
		Engine.get_main_loop().remove_meta("load_slot")
	for suffix in [".json", ".json.bak"]:
		if FileAccess.file_exists(SaveSystem.DIR + SaveSystem.DECISION + suffix):
			DirAccess.remove_absolute(SaveSystem.DIR + SaveSystem.DECISION + suffix)


func test_every_night_has_sound_decision_points_with_labels() -> void:
	var was := TranslationServer.get_locale()
	for mission in SaveSystem.CHAPTERS:
		assert_eq(DecisionPoints.audit(mission), [] as Array[String], mission)
		var points := DecisionPoints.create(mission)
		assert_gte(points.ids().size(), 2, "%s: at least two moments that decide the night" % mission)
		for id in points.ids():
			var key := "decision.%s.%s" % [mission, id]
			for locale in ["pt_BR", "en"]:
				TranslationServer.set_locale(locale)
				assert_ne(tr(key), key, "%s in %s" % [key, locale])
	TranslationServer.set_locale(was)


## Night 1: the route is proposed after Hellem is on the air: the point comes when she is, once.
func test_the_route_point_comes_once_when_the_decision_opens() -> void:
	Sim.new_game("m01")
	var s := Sim.sim
	var points := DecisionPoints.create("m01")
	assert_eq(points.check(s), "", "the start only learns what holds")
	s.advance(s.time_until("03:02:30"))
	assert_eq(points.check(s), "")
	Sim.intent({"type": "radio.answer"})
	assert_eq(points.check(s), "route", "contact: the route is hers to choose now")
	assert_eq(points.check(s), "", "not again while it stays open")
	var loaded := DecisionPoints.create("m01")
	assert_eq(loaded.check(s), "", "a save loaded mid-decision does not write over itself")
	assert_eq(loaded.check(s), "")


func test_the_decision_save_belongs_to_its_night() -> void:
	Sim.new_game("m01")
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	var t := Sim.sim.clock.time_s
	assert_true(SaveSystem.save_decision("route"))
	var point := SaveSystem.decision_point("m01")
	assert_eq(str(point.get("id", "")), "route")
	assert_almost_eq(float(point.get("time_s", 0.0)), t, 0.01)
	assert_eq(SaveSystem.decision_point("m02"), {}, "not offered on another night")
	assert_true(EndingCard.decision_detail("m01", point).contains(MissionClock.format(t)), "the card says when")
	assert_eq(SaveSystem.latest_loadable() != SaveSystem.DECISION, true, "Continue never picks it")


## Repeating from the decision sends the story back to that night (its result is written again
## when it ends, as a whole replay's is) and loads the decision save.
func test_repeating_from_the_decision_goes_back_to_that_night() -> void:
	Sim.new_game("m01")
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	Sim.intent({"type": "signal.observe", "id": "S03"})
	SaveSystem.save_decision("route")
	SaveSystem.record_campaign("m01", {"trust": 10})
	SaveSystem.advance_after("m01")
	assert_eq(SaveSystem.next_chapter(), "m02")
	assert_true(SaveSystem.replay_from_decision("m01"))
	assert_eq(SaveSystem.next_chapter(), "m01", "the story is back on night 1")
	assert_eq(str(Engine.get_main_loop().get_meta("load_slot")), SaveSystem.DECISION)
	Sim.new_game("m02")
	assert_true(SaveSystem.load_slot(SaveSystem.DECISION))
	assert_eq(Sim.sim.mission_id, "m01")
	assert_true(Sim.sim.signals.is_discovered("S03"), "the night as it stood at the decision")
	SaveSystem.record_campaign("m01", {"trust": 70})
	assert_eq(int(SaveSystem.campaign_results("m01")["trust"]), 70, "the new ending replaces the old result")
	assert_false(SaveSystem.replay_from_decision("m03"), "no point saved for a night not played")


## In the station: the point is written as it comes, and the ending card offers it.
func test_the_station_saves_the_point_and_the_card_offers_it() -> void:
	Sim.new_game("m01")
	var station := load("res://scenes/station/station.tscn").instantiate() as Station
	add_child_autofree(station)
	await wait_frames(3)
	station._check_decisions(Sim.sim, 1.0)
	assert_false(SaveSystem.has_save(SaveSystem.DECISION), "nothing to decide yet")
	Sim.sim.advance(Sim.sim.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	station._check_decisions(Sim.sim, 1.0)
	assert_eq(str(SaveSystem.decision_point("m01").get("id", "")), "route", "saved right before the route")
	var card := EndingCard.new()
	add_child_autofree(card)
	await wait_frames(1)
	card._mission = "m01"
	card._buttons()
	var found := false
	for b in card.find_children("*", "Button", true, false):
		found = found or (b as Button).text == tr("end.replay_decision").to_upper()
	assert_true(found, "Repeat from the decision")
	get_tree().paused = false
