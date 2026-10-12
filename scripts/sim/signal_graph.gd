class_name SignalGraph
extends RefCounted
## Signal Causality (TECH_DESIGN §5): every piece of information is a signal that claims values
## for world facts. The graph tracks what the player discovered, which dependencies they revealed
## and where discovered signals contradict each other. It never says which side is true.

signal signal_discovered(id: String)
signal conflict_found(fact: String)
signal dependencies_revealed(id: String)

var sources: Dictionary = {}       # source id -> definition
var _defs: Dictionary = {}         # signal id -> definition
var _order: Array[String] = []
var _discovered: Dictionary = {}   # signal id -> game time of discovery
var _inspected: Dictionary = {}    # signal id -> true once its metadata was opened


func setup(data: Dictionary) -> void:
	sources = data.get("sources", {})
	for d in data["signals"]:
		var def := d as Dictionary
		_defs[def["id"]] = def
		_order.append(str(def["id"]))


func ids() -> Array[String]:
	return _order.duplicate()


func definition(id: String) -> Dictionary:
	return _defs.get(id, {})


func is_defined(id: String) -> bool:
	return _defs.has(id)


func is_discovered(id: String) -> bool:
	return _discovered.has(id)


func discovered_ids() -> Array[String]:
	var result: Array[String] = []
	for id in _order:
		if _discovered.has(id):
			result.append(id)
	return result


func discovered_at(id: String) -> float:
	return float(_discovered.get(id, -1.0))


## Marks a signal as discovered. The caller checks `available_when` first. Returns true if new.
func discover(id: String, at: float) -> bool:
	if not _defs.has(id) or _discovered.has(id):
		return false
	var before := _conflict_facts()
	_discovered[id] = at
	signal_discovered.emit(id)
	for fact in _conflict_facts():
		if not before.has(fact):
			conflict_found.emit(fact)
	return true


## Opening a discovered signal's metadata reveals what it depends on.
func inspect(id: String) -> bool:
	if not _discovered.has(id) or _inspected.has(id):
		return false
	_inspected[id] = true
	if not revealed_dependencies(id).is_empty():
		dependencies_revealed.emit(id)
	return true


func is_inspected(id: String) -> bool:
	return _inspected.has(id)


func revealed_dependencies(id: String) -> Array[String]:
	var result: Array[String] = []
	if _inspected.has(id):
		for dep in _defs[id].get("depends_on", []):
			result.append(str(dep))
	return result


## value -> [signal ids] for every discovered signal that claims something about `fact`.
func claims_for(fact: String) -> Dictionary:
	var by_value := {}
	for id in discovered_ids():
		for claim in _defs[id].get("claims", []):
			if claim["fact"] == fact:
				var value: Variant = claim["value"]
				if not by_value.has(value):
					by_value[value] = []
				by_value[value].append(id)
	return by_value


## [{fact, values: {value: [ids]}}] for each fact with two or more claimed values.
func conflicts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for fact in _claimed_facts():
		var by_value := claims_for(fact)
		if by_value.size() > 1:
			result.append({"fact": fact, "values": by_value})
	return result


## How many discovered signals back `value` for `fact`, counting a signal as non-independent when
## the player has revealed that it depends on another signal in the same group.
func independent_support(fact: String, value: Variant) -> int:
	var group: Array = claims_for(fact).get(value, [])
	var count := 0
	for id in group:
		var dependent := false
		for dep in revealed_dependencies(id):
			if group.has(dep):
				dependent = true
				break
		if not dependent:
			count += 1
	return count


func _claimed_facts() -> Array[String]:
	var facts: Array[String] = []
	for id in discovered_ids():
		for claim in _defs[id].get("claims", []):
			if not facts.has(claim["fact"]):
				facts.append(str(claim["fact"]))
	return facts


func _conflict_facts() -> Array[String]:
	var facts: Array[String] = []
	for c in conflicts():
		facts.append(str(c["fact"]))
	return facts


func to_dict() -> Dictionary:
	return {"discovered": _discovered.duplicate(), "inspected": _inspected.duplicate()}


func from_dict(d: Dictionary) -> void:
	_discovered = {}
	for id in d.get("discovered", {}):
		_discovered[str(id)] = float(d["discovered"][id])
	_inspected = {}
	for id in d.get("inspected", {}):
		_inspected[str(id)] = true
