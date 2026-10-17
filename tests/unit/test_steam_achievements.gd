extends GutTest
## The achievement rules (data/steam.json, SteamService.earned_now): which a night's end earns, from
## its mission, its outcome and the campaign results; the one that needs all four endings.

var specs: Array


func before_each() -> void:
	specs = (JSON.parse_string(FileAccess.get_file_as_string(SteamService.DATA)) as Dictionary)["achievements"]


func test_a_night_earns_its_outcome() -> void:
	var got := SteamService.earned_now(specs, "m01", "travessia", {}, [] as Array[String])
	assert_true(got.has("NIGHT1_CROSSING"))
	assert_false(got.has("NIGHT1_LONG_WAY"))
	got = SteamService.earned_now(specs, "m03", "viaduto", {}, [] as Array[String])
	assert_true(got.has("NIGHT3_ALIVE"), "the group out alive, by any street")
	assert_false(got.has("NIGHT3_AURORA"))


func test_another_nights_outcome_earns_nothing_here() -> void:
	assert_eq(SteamService.earned_now(specs, "m02", "travessia", {}, [] as Array[String]), [] as Array[String])


func test_campaign_results() -> void:
	var got := SteamService.earned_now(specs, "m04", "cego", {"robot_lost": false}, [] as Array[String])
	assert_true(got.has("NIGHT4_ROBOT_HOME"))
	got = SteamService.earned_now(specs, "m04", "cego", {"robot_lost": true}, [] as Array[String])
	assert_false(got.has("NIGHT4_ROBOT_HOME"))
	got = SteamService.earned_now(specs, "m05", "no_ar", {"hold": 0}, [] as Array[String])
	assert_true(got.has("ENSAIO_SILENCED"), "an int hold of 0 matches the JSON's 0")
	assert_true(got.has("ENDING_ON_AIR"))
	assert_true(got.has("THE_WEEK"))


func test_all_four_endings() -> void:
	var before: Array[String] = ["ENDING_SILENCE", "ENDING_OPERATOR", "ENDING_BEFORE"]
	var got := SteamService.earned_now(specs, "m05", "no_ar", {"hold": 2}, before)
	assert_true(got.has("ALL_ENDINGS"))
	before = ["ENDING_SILENCE", "ENDING_OPERATOR"]
	got = SteamService.earned_now(specs, "m05", "no_ar", {"hold": 2}, before)
	assert_false(got.has("ALL_ENDINGS"))


func test_every_night_ends_with_its_own_outcomes() -> void:
	# Each achievement's outcomes are ones its mission can really end with.
	for spec: Dictionary in specs:
		if not spec.has("outcome"):
			continue
		var mission := str(spec["mission"])
		var possible: Array = []
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s/mission.json" % mission))
		for rule: Dictionary in data.get("outcomes", data.get("outcome_rules", [])):
			possible.append(str(rule.get("outcome", "")))
		if mission == "m01":
			possible = [Simulation.OUTCOME_CROSSING, Simulation.OUTCOME_LONG, Simulation.OUTCOME_INJURED, Simulation.OUTCOME_SILENCE]
		for o in spec["outcome"]:
			assert_true(possible.has(o), "%s: %s is an outcome of %s" % [spec["id"], o, mission])


func test_presence_reads_the_night() -> void:
	Sim.new_game("m03")
	var text := SteamService.presence_text()
	var day := int(Sim.sim.mission_data()["day"])
	assert_true(text.contains(tr("presence.night").split("%")[0].strip_edges()) and text.contains(str(day)), "the day, as the game says it: %s" % text)
	Sim.stop()
	assert_eq(SteamService.presence_text(), tr("presence.menu"))
