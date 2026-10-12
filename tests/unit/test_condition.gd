extends GutTest

var sim: Simulation


func before_each() -> void:
	sim = Simulation.create("m01")


func test_empty_condition_is_true() -> void:
	assert_true(Condition.evaluate({}, sim))
	assert_true(Condition.evaluate(null, sim))


func test_fact_comparisons() -> void:
	assert_true(Condition.evaluate({"fact": "ponte.pista", "eq": "comprometida"}, sim))
	assert_false(Condition.evaluate({"fact": "ponte.pista", "eq": "intacta"}, sim))
	assert_true(Condition.evaluate({"fact": "ponte.pista", "neq": "intacta"}, sim))
	assert_true(Condition.evaluate({"fact": "ponte.pista"}, sim), "an existing fact is truthy")
	assert_false(Condition.evaluate({"fact": "does.not.exist"}, sim))


func test_numeric_comparisons_mix_int_and_float() -> void:
	sim.world.set_flag("n", 3)
	assert_true(Condition.evaluate({"flag": "n", "eq": 3.0}, sim))
	assert_true(Condition.evaluate({"flag": "n", "gte": 3}, sim))
	assert_false(Condition.evaluate({"flag": "n", "lte": 2}, sim))


func test_boolean_composition() -> void:
	var yes := {"fact": "clima", "eq": "chuva"}
	var no := {"fact": "clima", "eq": "sol"}
	assert_true(Condition.evaluate({"all": [yes, yes]}, sim))
	assert_false(Condition.evaluate({"all": [yes, no]}, sim))
	assert_true(Condition.evaluate({"any": [no, yes]}, sim))
	assert_true(Condition.evaluate({"not": no}, sim))


func test_clock_power_and_trust() -> void:
	assert_true(Condition.evaluate({"clock_before": "03:01"}, sim))
	assert_false(Condition.evaluate({"clock_after": "03:01"}, sim))
	assert_true(Condition.evaluate({"power_on": "radio"}, sim))
	assert_false(Condition.evaluate({"power_on": "pump"}, sim))
	assert_true(Condition.evaluate({"trust_gte": 50}, sim))
	assert_true(Condition.evaluate({"mara_state": "idle"}, sim))


func test_unknown_operator_is_false() -> void:
	assert_false(Condition.evaluate({"bogus": 1}, sim))
	assert_push_error("unknown operator")
