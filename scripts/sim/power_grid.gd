class_name PowerGrid
extends RefCounted
## Station power: switched loads against a generator capacity (TECH_DESIGN §6).
## A switch keeps its lever position when the main breaker trips; resetting the breaker restores
## every switched load, and trips again if demand still exceeds capacity.

signal load_changed(id: String, powered: bool)
signal breaker_tripped
signal breaker_reset
signal load_shed(id: String)
signal pulse_finished(id: String)

var capacity: int = 0
var breaker_ok: bool = true
var lockout_seconds: float = 0.0   # after a trip the breaker cannot be reset for this long
var lockout_left: float = 0.0
var energy_used: float = 0.0       # unit·seconds drawn this mission (campaign result)
var _defs: Dictionary = {}    # id -> load definition from power.json
var _state: Dictionary = {}   # id -> {switched, warm, pulse_left, off_time, order}
var _order_counter: int = 0


func setup(data: Dictionary) -> void:
	capacity = int(data["capacity"])
	lockout_seconds = float(data.get("trip_lockout_seconds", 0.0))
	for d in data["loads"]:
		var def := d as Dictionary
		_defs[def["id"]] = def
		_state[def["id"]] = {"switched": bool(def.get("default_on", false)), "warm": 0.0,
			"pulse_left": 0.0, "off_time": 0.0, "order": 0}
	for id in _state:
		if _state[id]["switched"]:
			_state[id]["warm"] = float(_defs[id].get("warmup_seconds", 0.0))


func ids() -> Array:
	return _defs.keys()


func definition(id: String) -> Dictionary:
	return _defs.get(id, {})


func units(id: String) -> int:
	return int(_defs[id]["units"])


func is_switched(id: String) -> bool:
	return _state.has(id) and bool(_state[id]["switched"])


func is_powered(id: String) -> bool:
	return breaker_ok and is_switched(id)


## Powered long enough to finish warming up (loads without warmup are ready when powered).
func is_ready(id: String) -> bool:
	return is_powered(id) and float(_state[id]["warm"]) >= float(_defs[id].get("warmup_seconds", 0.0))


func warmup_left(id: String) -> float:
	return maxf(0.0, float(_defs[id].get("warmup_seconds", 0.0)) - float(_state[id]["warm"]))


func pulse_left(id: String) -> float:
	return float(_state[id]["pulse_left"])


func demand() -> int:
	var total := 0
	for id in _state:
		if _state[id]["switched"]:
			total += units(id)
	return total


func free_units() -> int:
	return capacity - demand()


## Flips a lever. Returns "ok", "tripped" (the main breaker went off) or "unknown".
func set_switch(id: String, on: bool) -> String:
	if not _state.has(id):
		return "unknown"
	var s: Dictionary = _state[id]
	if bool(s["switched"]) == on:
		return "ok"
	s["switched"] = on
	if on:
		_order_counter += 1
		s["order"] = _order_counter
		if _defs[id].has("pulse_seconds"):
			s["pulse_left"] = float(_defs[id]["pulse_seconds"])
	else:
		s["pulse_left"] = 0.0
		s["warm"] = 0.0
	if not breaker_ok:
		return "ok"
	if on and demand() > capacity:
		_trip()
		return "tripped"
	load_changed.emit(id, on)
	return "ok"


## Resets the main breaker. Returns false while the lockout runs or if demand still exceeds
## capacity (it trips again).
func reset_breaker() -> bool:
	if breaker_ok:
		return true
	if lockout_left > 0.0:
		return false
	if demand() > capacity:
		breaker_tripped.emit()
		return false
	breaker_ok = true
	breaker_reset.emit()
	for id in _state:
		if _state[id]["switched"]:
			load_changed.emit(id, true)
	return true


func update(dt: float) -> void:
	lockout_left = maxf(0.0, lockout_left - dt)
	if breaker_ok:
		energy_used += demand() * dt
	for id in _state:
		var s: Dictionary = _state[id]
		var def: Dictionary = _defs[id]
		if is_powered(id):
			s["warm"] = minf(float(s["warm"]) + dt, float(def.get("warmup_seconds", 0.0)))
			s["off_time"] = 0.0
			if def.has("pulse_seconds"):
				s["pulse_left"] = float(s["pulse_left"]) - dt
				if float(s["pulse_left"]) <= 0.0:
					s["pulse_left"] = 0.0
					s["switched"] = false
					load_changed.emit(id, false)
					pulse_finished.emit(id)
		else:
			s["warm"] = 0.0
			s["off_time"] = float(s["off_time"]) + dt
			if def.has("max_off_seconds") and not s["switched"] \
					and float(s["off_time"]) >= float(def["max_off_seconds"]):
				_auto_restart(id)


func off_time(id: String) -> float:
	return float(_state[id]["off_time"])


## A priority load (ventilation) switching itself back on sheds lower-priority loads, newest
## first, instead of tripping the breaker.
func _auto_restart(id: String) -> void:
	_order_counter += 1
	_state[id]["switched"] = true
	_state[id]["order"] = _order_counter
	_state[id]["off_time"] = 0.0
	var priority := int(_defs[id].get("priority", 0))
	while demand() > capacity:
		var victim := ""
		var newest := -1
		for other in _state:
			if other == id or not _state[other]["switched"]:
				continue
			if int(_defs[other].get("priority", 0)) < priority and int(_state[other]["order"]) > newest:
				newest = int(_state[other]["order"])
				victim = other
		if victim == "":
			break
		_state[victim]["switched"] = false
		_state[victim]["pulse_left"] = 0.0
		load_shed.emit(victim)
		load_changed.emit(victim, false)
	if breaker_ok:
		load_changed.emit(id, true)


func _trip() -> void:
	breaker_ok = false
	lockout_left = lockout_seconds
	breaker_tripped.emit()


func to_dict() -> Dictionary:
	return {"breaker_ok": breaker_ok, "order": _order_counter, "state": _state.duplicate(true),
		"lockout_left": lockout_left, "energy_used": energy_used}


func from_dict(d: Dictionary) -> void:
	breaker_ok = bool(d["breaker_ok"])
	_order_counter = int(d["order"])
	lockout_left = float(d.get("lockout_left", 0.0))
	energy_used = float(d.get("energy_used", 0.0))
	for id in d["state"]:
		if _state.has(id):
			var src: Dictionary = d["state"][id]
			_state[id] = {"switched": bool(src["switched"]), "warm": float(src["warm"]),
				"pulse_left": float(src["pulse_left"]), "off_time": float(src["off_time"]),
				"order": int(src["order"])}
