class_name Upkeep
extends RefCounted
## The station's upkeep (Allan, 18/10: harder, more to keep busy with, more ways for the light and the
## ventilation to go, avoidable only by someone who learns to): the generator burns diesel and the
## ventilation's filter clogs. Neither is a timer that strikes by itself: both run on what the player
## does, and both are put right by hand, in the power room. Updated in real seconds by the station
## (the night's clock races when it hurries; a tank emptied by the hurry would be unfair).
##
## - fuel 0…100: burns with the load (a full tank lasts FUEL_FULL real seconds at full load, longer
##   with less on). Under LOW the generator sputters (the lights flicker); at 0 it starves and the
##   station goes dark until it is refuelled and warms up again.
## - The diesel comes in cans, counted for the whole week (Allan, 20/10: "o galão acaba"): the pallet
##   holds what is left, and what one night burns the next one does not have. A can is taken off the
##   pallet into the hand, carried to the generator and poured (+CAN); the empty one is set down.
##   With the pallet bare, the old drum's last dregs can be pumped by hand once a night (+DREG): never
##   a dead end, but slow, in the dark, with the back to the door.
## - The diesel log on the pallet's clipboard: every can taken, at what time, in the operator's hand.
##   Some nights a can is gone that he never took, and the log says he took it (the ghost refuel:
##   it waits until nobody is in the power room). One night there is one can too many, tagged
##   TURNO 213: it pours darker and its fumes get into the head.
## - filter 0…100: clogs while the ventilation runs (FILTER_LIFE real seconds), faster with the panel
##   burning (its smoke). At 0 the fan stalls (PowerGrid.jammed): no air moves until it is cleaned.
##   While it is out of its housing the fan stands still too, and the duct behind it is open.

signal sputtering
signal starved
signal refuelled
signal clogging
signal clogged
signal cleaned
signal ghost_refuelled(entry: Dictionary)

const FUEL_FULL := 840.0     # real seconds a full tank lasts with the generator at full load
const LOW := 18.0            # % of fuel under which it sputters
const CAN := 45.0            # % a can puts back
const DARK_CAN := 60.0       # % the TURNO 213 can puts back (it is fuller than it should be)
const DREG := 25.0           # % the drum's last dregs put back (enough to close a night that ran dry)
const FILTER_LIFE := 600.0   # real seconds of running before the filter is choked
const FILTER_WARN := 25.0    # % under which the fan labours (and says so)
const SMOKE_CLOG := 4.0      # how much faster it clogs with the panel on fire
## What may be in the player's hand.
const FULL := "full"
const DARK := "dark"         # the TURNO 213 can
const DREGS := "dregs"       # a can with the drum's dregs in it
const EMPTY := "empty"
const HOLLOW := "hollow"     # a can from the stack that was never full: it weighs like one in the dark
## The world flags the week's diesel is carried in between nights (data/locks.json "persist").
const W_CANS := "upkeep.cans"
const W_LOG := "upkeep.log"
const W_213 := "upkeep.can213"

var fuel: float = 100.0
var filter: float = 100.0
var cans: int = 0            ## full cans left on the pallet (the week's stock)
var held: String = ""        ## what is in the player's hand ("" nothing)
var can213: String = ""      ## the TURNO 213 can: "" not come, "here" on the pallet, "taken", "used"
var dregs_used := false      ## the drum scraped this night
var filter_out := false      ## the filter is out of its housing (being cleaned)
var diesel_log: Array = []   ## the week's diesel log: {"t": "03:10", "n": 5, "who": "op"|"ghost"|"213"|"dregs"}
var ghost: Dictionary = {}   ## a refuel by nobody, pending until nobody is watching
var prophecy := ""           ## a line already in the log for a can not yet taken ("03:35"), "" none
var prophecy_kept := false   ## the can it foretold has been taken (at or after its time)
var hollow_pending := false  ## one can of tonight's stack is empty: the first one taken in the dark
var _vent_was_jammed := false   # (the fan was already stalled before the filter came out)
var _warned_fuel := false
var _warned_filter := false


## This night's upkeep from its mission.json "upkeep": the stock if the week has no record of its own
## (a chapter started from the menu), the tank as it stands, the extra can.
func setup(data: Dictionary) -> void:
	cans = int(data.get("stock", 0))
	fuel = float(data.get("fuel", 100.0))
	if bool(data.get("extra_can", false)):
		can213 = "here"
	prophecy = str(data.get("prophecy", ""))
	hollow_pending = bool(data.get("hollow", false))


## The week's diesel as the nights before left it (the persistent world). A night with no record
## keeps its mission's stock.
func restore_week(world: WorldState, data: Dictionary) -> void:
	var c: Variant = world.flag(W_CANS)
	if c != null:
		cans = int(c)
	var l: Variant = world.flag(W_LOG)
	if l is Array:
		diesel_log = (l as Array).duplicate(true)
	var s: Variant = world.flag(W_213)
	if s != null and str(s) in ["taken", "used"]:
		can213 = "used"   # (one week, one such can: it does not come back)
	elif bool(data.get("extra_can", false)):
		can213 = "here"


## Writes the week's diesel into the world, for the nights after this one.
func record_week(world: WorldState) -> void:
	world.set_flag(W_CANS, cans)
	world.set_flag(W_LOG, diesel_log.duplicate(true))
	if can213 != "":
		world.set_flag(W_213, "used" if can213 in ["taken", "used"] else can213)


func update(dt: float, power: PowerGrid, smoke: bool) -> void:
	if power.generator_live():
		var load := clampf(float(power.demand()) / maxf(float(power.capacity), 1.0), 0.15, 1.0)
		fuel = maxf(0.0, fuel - load * 100.0 / FUEL_FULL * dt)
		if fuel < LOW and not _warned_fuel:
			_warned_fuel = true
			sputtering.emit()
		if fuel <= 0.0 and not power.fuel_out:
			power.fuel_out = true
			power.generator_warm = 0.0
			starved.emit()
	if filter_out:
		return   # (out of its housing: the fan stands still, nothing clogs it)
	if power.is_switched("ventilation") and not power.jammed.has("ventilation") and power.breaker_ok and power.generator_live():
		filter = maxf(0.0, filter - 100.0 / FILTER_LIFE * (SMOKE_CLOG if smoke else 1.0) * dt)
		if filter < FILTER_WARN and not _warned_filter:
			_warned_filter = true
			clogging.emit()
		if filter <= 0.0:
			power.jammed["ventilation"] = true
			clogged.emit()


## The generator sputters (fuel low): its lights dip now and then.
func sputters() -> bool:
	return fuel > 0.0 and fuel < LOW


## Cans the player can see on the pallet (the stock and the TURNO 213 one if it is there).
func on_pallet() -> int:
	return cans + (1 if can213 == "here" else 0)


## A can off the pallet into the hand. `which`: FULL (the stock) or DARK (the TURNO 213 can).
func take_can(which: String, at: String, dark: bool = false) -> Dictionary:
	if held != "":
		return {"ok": false, "reason": "hands_full"}
	if which == DARK:
		if can213 != "here":
			return {"ok": false, "reason": "none"}
		can213 = "taken"
		held = DARK
		diesel_log.append({"t": at, "n": 213, "who": "213"})
		return {"ok": true, "held": held}
	if cans <= 0:
		return {"ok": false, "reason": "none"}
	cans -= 1
	held = FULL
	if hollow_pending and dark:   # (in the dark the empty one is taken for a full one: nothing tells them apart by feel)
		hollow_pending = false
		held = HOLLOW
	diesel_log.append({"t": at, "n": _taken() + 1, "who": "op"})
	if prophecy != "" and not prophecy_kept and at.contains(":") and MissionClock.parse(at) >= MissionClock.parse(prophecy):
		prophecy_kept = true   # (he has taken it: the can, the number and the time the log already had)
	return {"ok": true, "held": held}


## A full can set back on the pallet (changed his mind).
func put_back() -> Dictionary:
	if held == FULL:
		cans += 1
		diesel_log.pop_back()   # (the line he had written for it is struck out)
	elif held == DARK:
		can213 = "here"
	else:
		return {"ok": false, "reason": "nothing"}
	held = ""
	return {"ok": true}


## An empty can picked up off the floor (one he set down).
func pick_empty() -> Dictionary:
	if held != "":
		return {"ok": false, "reason": "hands_full"}
	held = EMPTY
	return {"ok": true}


## The empty can set down on the floor.
func drop_empty() -> Dictionary:
	if held != EMPTY:
		return {"ok": false, "reason": "not_empty"}
	held = ""
	return {"ok": true}


## The drum scraped: its last dregs run from its tap into the empty can in his hand, once a night,
## only with the racks bare.
func pump_dregs(at: String) -> Dictionary:
	if held != EMPTY:
		return {"ok": false, "reason": "need_can"}
	if on_pallet() > 0:
		return {"ok": false, "reason": "cans_left"}
	if dregs_used:
		return {"ok": false, "reason": "drum_dry"}
	dregs_used = true
	held = DREGS
	diesel_log.append({"t": at, "n": 0, "who": "dregs"})
	return {"ok": true, "held": held}


## The can in hand poured into the tank. A starved generator then comes back up (it warms again).
func refuel(power: PowerGrid) -> Dictionary:
	if held == HOLLOW:   # (tipped over the funnel, and nothing comes)
		held = EMPTY
		return {"ok": false, "reason": "hollow"}
	if not held in [FULL, DARK, DREGS]:
		return {"ok": false, "reason": "no_can"}
	if fuel >= 99.0:
		return {"ok": false, "reason": "full"}
	var poured := held
	fuel = minf(100.0, fuel + {FULL: CAN, DARK: DARK_CAN, DREGS: DREG}[held])
	held = EMPTY
	if poured == DARK:
		can213 = "used"
	_warned_fuel = fuel < LOW
	if power.fuel_out:
		power.fuel_out = false
		power.generator_warm = 0.0   # (it catches and comes up to load again)
	refuelled.emit()
	return {"ok": true, "fuel": fuel, "poured": poured}


## The filter taken out of its housing: the fan stops, the duct is open behind it.
func take_filter(power: PowerGrid = null) -> Dictionary:
	if filter_out:
		return {"ok": false, "reason": "out"}
	filter_out = true
	if power:   # (out of its housing the fan stands: no air moves while he cleans it)
		_vent_was_jammed = power.jammed.has("ventilation")
		power.jammed["ventilation"] = true
	return {"ok": true, "filter": filter}


## The filter back in its housing, beaten clean (or not, `cleaned` false: put back as it was).
func put_filter(power: PowerGrid, beaten: bool = true) -> Dictionary:
	if not filter_out:
		return {"ok": false, "reason": "in"}
	filter_out = false
	if beaten:
		filter = 100.0
		_warned_filter = false
		power.jammed.erase("ventilation")
		cleaned.emit()
	elif not _vent_was_jammed:
		power.jammed.erase("ventilation")   # (back as it was: the fan turns again, clogging as before)
	return {"ok": true, "cleaned": beaten}


## The filter out, cleaned, back in, in one go (the old intent; kept for saves and tests).
func clean(power: PowerGrid) -> Dictionary:
	if filter >= 95.0 and not power.jammed.has("ventilation"):
		return {"ok": false, "reason": "clean"}
	filter_out = true
	return put_filter(power, true)


## A refuel by nobody, from the night's events: it waits (pending) until nobody is watching.
func queue_ghost(data: Dictionary) -> void:
	ghost = data.duplicate()


## The ghost refuel happens: a can gone from the pallet, the tank lower than it was, and a line in
## the log at this time, in his hand, saying he did it.
func apply_ghost(at: String) -> Dictionary:
	if ghost.is_empty():
		return {"ok": false, "reason": "none"}
	var took := mini(int(ghost.get("cans", 1)), cans)
	cans -= took
	fuel = maxf(0.0, fuel - float(ghost.get("fuel", 0.0)))
	var entry := {"t": str(ghost.get("log_at", at)), "n": _taken() + 1, "who": "ghost"}
	if took > 0:
		diesel_log.append(entry)
	ghost.clear()
	ghost_refuelled.emit(entry)
	return {"ok": true, "entry": entry}


## The log's lines as they read now: what was taken, and the line for a can not yet taken when the
## log already has it (the prophecy), numbered as the next can will be.
func log_lines() -> Array:
	var out := diesel_log.duplicate(true)
	if prophecy != "" and not prophecy_kept:
		out.append({"t": prophecy, "n": _taken() + 1, "who": "op"})
	return out


## Cans the operator (or "he") has taken this week, counted from the log.
func _taken() -> int:
	var n := 0
	for e: Dictionary in diesel_log:
		if str(e.get("who", "")) in ["op", "ghost"]:
			n += 1
	return n


func to_dict() -> Dictionary:
	return {"fuel": fuel, "filter": filter, "cans": cans, "held": held, "can213": can213,
		"dregs_used": dregs_used, "filter_out": filter_out, "log": diesel_log.duplicate(true), "ghost": ghost.duplicate(),
		"prophecy": prophecy, "prophecy_kept": prophecy_kept, "hollow": hollow_pending, "vent_was_jammed": _vent_was_jammed}


func from_dict(d: Dictionary) -> void:
	fuel = float(d.get("fuel", 100.0))
	filter = float(d.get("filter", 100.0))
	cans = int(d.get("cans", cans))
	held = str(d.get("held", ""))
	can213 = str(d.get("can213", ""))
	dregs_used = bool(d.get("dregs_used", false))
	filter_out = bool(d.get("filter_out", false))
	diesel_log = (d.get("log", []) as Array).duplicate(true)
	ghost = (d.get("ghost", {}) as Dictionary).duplicate()
	prophecy = str(d.get("prophecy", prophecy))
	prophecy_kept = bool(d.get("prophecy_kept", false))
	hollow_pending = bool(d.get("hollow", hollow_pending))
	_vent_was_jammed = bool(d.get("vent_was_jammed", false))
	_warned_fuel = fuel < LOW
	_warned_filter = filter < FILTER_WARN
