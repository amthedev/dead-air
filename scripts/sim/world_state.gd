class_name WorldState
extends RefCounted
## The truth of the mission world (facts), progress flags and Mara's trust.
## Facts are what really is; the player only ever sees signals about them.

signal fact_changed(id: String, value: Variant)
## Hellem's trust moved (the station shows it in the fiction: she hesitates, she trusts you more).
signal trust_changed(delta: int)

var facts: Dictionary = {}
var flags: Dictionary = {}
var trust: int = 50


func fact(id: String) -> Variant:
	return facts.get(id)


func set_fact(id: String, value: Variant) -> void:
	var old: Variant = facts.get(id)
	if typeof(old) == typeof(value) and old == value:
		return
	facts[id] = value
	fact_changed.emit(id, value)


func flag(id: String) -> Variant:
	return flags.get(id)


## True when a flag is set to a truthy value (unset flags are false).
func is_flag(id: String) -> bool:
	return Condition._truthy(flags.get(id))


func set_flag(id: String, value: Variant) -> void:
	flags[id] = value


func add_trust(delta: int) -> void:
	var before := trust
	trust = clampi(trust + delta, 0, 100)
	if trust != before:
		trust_changed.emit(trust - before)


func to_dict() -> Dictionary:
	return {"facts": facts.duplicate(true), "flags": flags.duplicate(true), "trust": trust}


func from_dict(d: Dictionary) -> void:
	facts = d["facts"].duplicate(true)
	flags = d["flags"].duplicate(true)
	trust = int(d["trust"])
