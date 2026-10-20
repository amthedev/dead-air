class_name PowerGrid
extends RefCounted
## Station power: switched loads against a generator capacity (TECH_DESIGN §6).
## A switch keeps its lever position when the main breaker trips; resetting the breaker restores
## every switched load, and trips again if demand still exceeds capacity.

## A reset tried while the switched loads still exceed capacity (it would trip again at once).
signal reset_refused(demand: int)
## A reset tried while the relays still cool after a trip; `seconds_left` until one can work.
signal reset_locked(seconds_left: float)
signal load_changed(id: String, powered: bool)
signal breaker_tripped
signal breaker_reset
signal load_shed(id: String)
signal pulse_finished(id: String)

var capacity: int = 0
var breaker_ok: bool = true
var external_trip: bool = false   # true while a trip not caused by the player goes out (PanelFire ignores it)
var lockout_seconds: float = 0.0   # after a trip the breaker cannot be reset for this long
var lockout_left: float = 0.0
var energy_used: float = 0.0       # unit·seconds drawn this mission (campaign result)
## Feeders (chapter 2): every load hangs on feeder "A" (station) or "B" (city link); a feeder
## breaker opened on the panel unpowers its loads. Feeder "K" is not on the panel: it carries the
## phantom load, drawn from the generator bus while `k_on_bus`.
var feeder_on: Dictionary = {"A": true, "B": true}
var phantom_units: int = 0
var k_on_bus: bool = true
var generator_on: bool = true
## The generator must be running on its own before the panel switch does anything. Switched off at
## the panel it stops (generator_ready = false): the operator walks to it and starts it by hand
## (generator_ready = true), comes back, switches it on, and it takes GENERATOR_WARM seconds to come
## up to load (generator_warm counts up to it). The station has power only once it is warm.
var generator_ready: bool = true
## Upkeep (scripts/sim/upkeep.gd): the tank ran dry (no feed until refuelled), and loads whose
## machine has stalled (the ventilation's choked filter): switched on, they still do nothing.
var fuel_out: bool = false
var jammed: Dictionary = {}
const GENERATOR_WARM := 4.0
var generator_warm: float = GENERATOR_WARM   # seconds warming; starts warm (the night opens with the generator up)
## A station fuse drawn in Sala K (chapter 2: the wrong carrier): the whole station is dark and the
## breaker cannot be reset while it is out; put back, the relays hold off for `restart` seconds and
## then close on their own.
var fuse_pulled: bool = false
var auto_reset: bool = false
## Automatic reclosers: a feeder opened by hand closes itself again after this many seconds unless
## someone holds the lever (feeder B, the city link). {feeder: seconds}
var _reclose: Dictionary = {}
var reclose_left: Dictionary = {}
## Load history for the chart recorder: [{t, A, B, K}] every HISTORY_STEP game seconds.
const HISTORY_STEP := 30.0
const HISTORY_MAX := 160
var history: Array = []
var _history_timer: float = 0.0
var clock_time: float = 0.0
var _defs: Dictionary = {}    # id -> load definition from power.json
var _state: Dictionary = {}   # id -> {switched, warm, pulse_left, off_time, order}
var _order_counter: int = 0


func setup(data: Dictionary) -> void:
	capacity = int(data["capacity"])
	lockout_seconds = float(data.get("trip_lockout_seconds", 0.0))
	for f in data.get("feeders", {}):
		if (data["feeders"][f] as Dictionary).has("reclose_seconds"):
			_reclose[f] = float(data["feeders"][f]["reclose_seconds"])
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


## The generator is actually feeding the bus: switched on at the panel AND warmed up (it takes
## GENERATOR_WARM seconds after the switch to come up to load). Starting it by hand only makes it
## ready to be switched on; the warm-up is what the station waits on.
func generator_live() -> bool:
	return generator_on and not fuel_out and generator_warm >= GENERATOR_WARM


func is_powered(id: String) -> bool:
	return breaker_ok and generator_live() and is_switched(id) and bool(feeder_on.get(feeder(id), true)) and not jammed.has(id)


func feeder(id: String) -> String:
	return str(_defs.get(id, {}).get("feeder", "A"))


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
		if _state[id]["switched"] and bool(feeder_on.get(feeder(id), true)):
			total += units(id)
	if k_on_bus:
		total += phantom_units
	return total


## Current drawn per feeder right now (what the chart recorder and the ammeters show).
func feeder_load(name: String) -> int:
	if name == "K":
		return phantom_units
	if not breaker_ok or not generator_on or not bool(feeder_on.get(name, true)):
		return 0
	var total := 0
	for id in _state:
		if _state[id]["switched"] and feeder(id) == name:
			total += units(id)
	return total


## Sum of the switched loads the panel knows about (the ammeter reads this plus K).
func panel_load() -> int:
	return feeder_load("A") + feeder_load("B")


## Opens or closes a feeder breaker. Closing it may trip the main breaker. Returns "ok"/"tripped".
func set_feeder(name: String, on: bool, held: bool = false) -> String:
	if on or held:
		reclose_left.erase(name)
	elif _reclose.has(name):
		reclose_left[name] = _reclose[name]
	if bool(feeder_on.get(name, true)) == on:
		return "ok"
	feeder_on[name] = on
	if on and breaker_ok and demand() > capacity:
		_trip()
		return "tripped"
	return "ok"


## Changes the phantom load (chapter 2 schedule); trips the breaker if the bus can't carry it.
func set_phantom(units_now: int) -> void:
	phantom_units = units_now
	if breaker_ok and generator_on and k_on_bus and demand() > capacity:
		external_trip = true   # (the night's own load did it, not the player: PanelFire does not count it)
		_trip()
		external_trip = false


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
	if fuse_pulled:
		return false
	if lockout_left > 0.0:
		reset_locked.emit(lockout_left)
		return false
	if demand() > capacity:
		reset_refused.emit(demand())   # it would trip at once: something has to go off first
		return false
	breaker_ok = true
	breaker_reset.emit()
	for id in _state:
		if _state[id]["switched"]:
			load_changed.emit(id, true)
	return true


## Why a reset would be refused right now ("" = it would work): "locked_out" while the relays cool
## after a trip, "over_capacity" while the switched loads would trip it again at once.
func reset_refusal() -> String:
	if breaker_ok:
		return ""
	if fuse_pulled or lockout_left > 0.0:
		return "locked_out"
	if demand() > capacity:
		return "over_capacity"
	return ""


func update(dt: float) -> void:
	clock_time += dt
	_history_timer += dt
	if _history_timer >= HISTORY_STEP:
		_history_timer = 0.0
		history.append({"t": clock_time, "A": feeder_load("A"), "B": feeder_load("B"), "K": feeder_load("K")})
		if history.size() > HISTORY_MAX:
			history.pop_front()
	if not fuse_pulled:
		lockout_left = maxf(0.0, lockout_left - dt)
	if auto_reset and not fuse_pulled and lockout_left <= 0.0:
		auto_reset = false
		reset_breaker()
	for f in reclose_left.keys():
		reclose_left[f] = float(reclose_left[f]) - dt
		if float(reclose_left[f]) <= 0.0:
			external_trip = true   # (the recloser's doing, not the player's: no heat on the panel; R2b)
			set_feeder(str(f), true)
			external_trip = false
	if generator_on and not fuel_out and generator_warm < GENERATOR_WARM:   # coming up to load after the panel switch (or a refuel)
		generator_warm = minf(generator_warm + dt, GENERATOR_WARM)
	if breaker_ok and generator_live():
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


## Something outside the panel tripped the main breaker (chapter 5: the ENSAIO, back up line K).
## `lockout` holds the reset off longer than the relays' own (the generator trap's five minutes); it
## is set before "breaker_tripped" goes out, so whoever hears the trip reads the real lockout.
func trip(lockout: float = 0.0) -> void:
	if breaker_ok:
		external_trip = true
		_trip(lockout)
		external_trip = false
	lockout_left = maxf(lockout_left, lockout)


## The wrong fuse drawn (true): the station goes dark at once and stays so. Put back (false): the
## breaker closes by itself `restart` seconds later.
func pull_station_fuse(out: bool, restart: float) -> void:
	if out == fuse_pulled:
		return
	fuse_pulled = out
	if out:
		auto_reset = false
		if breaker_ok:
			external_trip = true   # (no heat on the panel: nobody overloaded it)
			_trip()
			external_trip = false
	else:
		lockout_left = restart
		auto_reset = true


func _trip(lockout: float = 0.0) -> void:
	breaker_ok = false
	lockout_left = maxf(lockout_seconds, lockout)
	breaker_tripped.emit()


func to_dict() -> Dictionary:
	return {"breaker_ok": breaker_ok, "order": _order_counter, "state": _state.duplicate(true),
		"lockout_left": lockout_left, "energy_used": energy_used, "feeder_on": feeder_on.duplicate(),
		"phantom_units": phantom_units, "k_on_bus": k_on_bus, "generator_on": generator_on, "generator_ready": generator_ready, "generator_warm": generator_warm,
		"history": history.duplicate(true), "clock_time": clock_time, "reclose_left": reclose_left.duplicate(),
		"fuse_pulled": fuse_pulled, "auto_reset": auto_reset, "fuel_out": fuel_out, "jammed": jammed.keys()}


func from_dict(d: Dictionary) -> void:
	breaker_ok = bool(d["breaker_ok"])
	_order_counter = int(d["order"])
	lockout_left = float(d.get("lockout_left", 0.0))
	energy_used = float(d.get("energy_used", 0.0))
	feeder_on = (d.get("feeder_on", {"A": true, "B": true}) as Dictionary).duplicate()
	phantom_units = int(d.get("phantom_units", 0))
	k_on_bus = bool(d.get("k_on_bus", true))
	generator_on = bool(d.get("generator_on", true))
	generator_ready = bool(d.get("generator_ready", true))
	generator_warm = float(d.get("generator_warm", GENERATOR_WARM))
	history = []
	for row in d.get("history", []):   # JSON turns the ints into floats
		history.append({"t": float(row["t"]), "A": int(row["A"]), "B": int(row["B"]), "K": int(row["K"])})
	clock_time = float(d.get("clock_time", 0.0))
	reclose_left = (d.get("reclose_left", {}) as Dictionary).duplicate()
	fuse_pulled = bool(d.get("fuse_pulled", false))
	auto_reset = bool(d.get("auto_reset", false))
	fuel_out = bool(d.get("fuel_out", false))
	jammed = {}
	for id in d.get("jammed", []):
		jammed[str(id)] = true
	for id in d["state"]:
		if _state.has(id):
			var src: Dictionary = d["state"][id]
			_state[id] = {"switched": bool(src["switched"]), "warm": float(src["warm"]),
				"pulse_left": float(src["pulse_left"]), "off_time": float(src["off_time"]),
				"order": int(src["order"])}
