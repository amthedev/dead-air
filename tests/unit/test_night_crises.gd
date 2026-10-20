extends GutTest
## Every night brings its own crises whatever the player does (Allan, 18/10: "dá pra zerar o jogo
## sem o gerador pegar fogo, sem alucinação, sem desligar a ventilação"): the events force them.


func _crises(mission: String) -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s/events.json" % mission))
	return (d["events"] as Array).filter(func(e: Dictionary) -> bool: return str(e["id"]).begins_with("crisis_"))


func test_every_night_has_a_crisis_and_they_grow() -> void:
	var counts := []
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		counts.append(_crises(m).size())
	assert_true(counts.all(func(n: int) -> bool: return n >= 2), "every night: %s" % [counts])
	assert_true(counts[4] >= counts[0], "the last night has more than the first")


func test_the_effects_force_the_crisis() -> void:
	var sim := Simulation.create("m02")
	sim.run_effects([{"ignite": true}, {"starve": 8}, {"clog": 6}, {"dread": 0.65}])
	assert_true(sim.fire.burning(), "the panel burns without any trip of the player's")
	assert_lte(sim.upkeep.fuel, 8.0)
	assert_lte(sim.upkeep.filter, 6.0)
	assert_gte(sim.mind.dread, 0.65)
	assert_eq(sim.mind.stage(), 2, "he hears and sees things")


func test_crisis_effects_are_known() -> void:
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		for e in _crises(m):
			for eff in e["do"]:
				for key in (eff as Dictionary):
					assert_true(Simulation.known_effects().has(key), "%s: %s" % [m, key])
