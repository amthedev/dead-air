class_name Condition
extends RefCounted
## Evaluates the JSON condition language used by mission data (TECH_DESIGN §5.3).
## An empty condition is true. Unknown operators fail loudly in debug and evaluate to false.
##
##   {"all": [...]}  {"any": [...]}  {"not": {...}}
##   {"fact": id, "eq"|"neq"|"gte"|"lte": value}   (no operator = truthy)
##   {"flag": id}  or  {"flag": id, "eq": value}
##   {"clock_after": "03:24"}  {"clock_before": "04:12"}
##   {"power_on": load}  {"power_ready": load}  {"discovered": signal}  {"inspected": signal}
##   {"trust_gte": n}  {"trust_lt": n}  {"mara_state": state}  {"mara_route": route}
##   {"mara_at_start": true}  (idle, or blocked at the first segment of a route)
##   {"group_state": state}  {"group_route": route}  {"group_at_start": true}  (Teo's group, chapter 3)
##   {"mission_gte": "m02"}  (this night is that chapter or later: the persistent world's locks)
##   {"robot_in_k": true}  {"robot_docked": true}  {"robot_battery_lte": n}  (the robot, chapter 4)
##   {"discovered_for": signal, "gte": s}  (game seconds since it was discovered; false before: a
##   reveal read before anyone answers it)

const OPERATORS := ["eq", "neq", "gte", "lte"]


static func evaluate(cond: Variant, sim: Simulation) -> bool:
	if cond == null or cond is bool:
		return cond != false
	if not cond is Dictionary:
		push_error("Condition: expected a Dictionary, got %s" % [cond])
		return false
	var c := cond as Dictionary
	if c.is_empty():
		return true
	if c.has("all"):
		for sub in c["all"]:
			if not evaluate(sub, sim):
				return false
		return true
	if c.has("any"):
		for sub in c["any"]:
			if evaluate(sub, sim):
				return true
		return false
	if c.has("not"):
		return not evaluate(c["not"], sim)
	if c.has("fact"):
		return _compare(sim.world.fact(str(c["fact"])), c)
	if c.has("flag"):
		return _compare(sim.world.flag(str(c["flag"])), c)
	if c.has("clock_after"):
		return sim.clock.time_s >= MissionClock.parse(str(c["clock_after"]))
	if c.has("clock_before"):
		return sim.clock.time_s < MissionClock.parse(str(c["clock_before"]))
	if c.has("power_on"):
		return sim.power.is_powered(str(c["power_on"]))
	if c.has("power_ready"):
		return sim.power.is_ready(str(c["power_ready"]))
	if c.has("discovered"):
		return sim.signals.is_discovered(str(c["discovered"]))
	if c.has("discovered_for"):
		var id := str(c["discovered_for"])
		return sim.signals.is_discovered(id) and _compare(sim.clock.time_s - sim.signals.discovered_at(id), c)
	if c.has("inspected"):
		return sim.signals.is_inspected(str(c["inspected"]))
	if c.has("trust_gte"):
		return sim.world.trust >= int(c["trust_gte"])
	if c.has("trust_lt"):
		return sim.world.trust < int(c["trust_lt"])
	if c.has("mara_state"):
		return sim.mara.state == str(c["mara_state"])
	if c.has("mara_at_start"):
		return sim.mara.is_at_start() == bool(c["mara_at_start"])
	if c.has("meter"):
		return _compare(sim.meters.get(str(c["meter"])), c)
	if c.has("phantom_gte"):
		return sim.power.phantom_units >= int(c["phantom_gte"])
	if c.has("feeder_on"):
		return bool(sim.power.feeder_on.get(str(c["feeder_on"]), true))
	if c.has("k_on_bus"):
		return sim.power.k_on_bus == bool(c["k_on_bus"])
	if c.has("generator_on"):
		return sim.power.generator_on == bool(c["generator_on"])
	if c.has("mara_condition"):
		return sim.mara_condition() == str(c["mara_condition"])
	if c.has("mara_route"):
		return sim.mara.route_id == str(c["mara_route"])
	if c.has("group_state"):
		return sim.group.state == str(c["group_state"])
	if c.has("group_route"):
		return sim.group.route_id == str(c["group_route"])
	if c.has("group_at_start"):
		return sim.group.is_at_start() == bool(c["group_at_start"])
	if c.has("robot_in_k"):
		return sim.robot_in_k == bool(c["robot_in_k"])
	if c.has("robot_docked"):
		return sim.robot.docked == bool(c["robot_docked"])
	if c.has("robot_battery_lte"):
		return sim.robot.battery <= float(c["robot_battery_lte"])
	if c.has("eco_active"):
		return sim.eco_active == bool(c["eco_active"])
	if c.has("mara_task"):
		return str(sim.task.get("id", "")) == str(c["mara_task"])
	if c.has("mission_gte"):   # this night is that chapter or a later one (data/locks.json)
		return Locks.chapter_index(sim.mission_id) >= Locks.chapter_index(str(c["mission_gte"]))
	push_error("Condition: unknown operator in %s" % [c])
	return false


## Keys a condition may use; the data validation test rejects anything else.
static func known_keys() -> Array[String]:
	return ["all", "any", "not", "fact", "flag", "eq", "neq", "gte", "lte", "clock_after",
		"clock_before", "power_on", "power_ready", "discovered", "discovered_for", "trust_gte", "trust_lt",
		"mara_state", "mara_route", "mara_at_start", "inspected", "meter", "phantom_gte", "feeder_on",
		"k_on_bus", "generator_on", "mara_condition", "group_state", "group_route", "group_at_start",
		"robot_in_k", "robot_docked", "robot_battery_lte", "eco_active", "mara_task", "mission_gte"]


static func _compare(value: Variant, c: Dictionary) -> bool:
	if c.has("eq"):
		return _same(value, c["eq"])
	if c.has("neq"):
		return not _same(value, c["neq"])
	if c.has("gte"):
		return value != null and float(value) >= float(c["gte"])
	if c.has("lte"):
		return value != null and float(value) <= float(c["lte"])
	return _truthy(value)


static func _truthy(value: Variant) -> bool:
	if value == null:
		return false
	if value is bool:
		return value
	if value is String or value is StringName:
		return str(value) != ""
	if value is int or value is float:
		return value != 0
	return true


static func _same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if typeof(a) != typeof(b):
		return false
	return a == b
