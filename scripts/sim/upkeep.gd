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
##   station goes dark until it is refuelled (a can from the drum: +CAN) and warms up again.
## - filter 0…100: clogs while the ventilation runs (FILTER_LIFE real seconds), faster with the panel
##   burning (its smoke). At 0 the fan stalls (PowerGrid.jammed): no air moves until it is cleaned.

signal sputtering
signal starved
signal refuelled
signal clogging
signal clogged
signal cleaned

const FUEL_FULL := 840.0     # real seconds a full tank lasts with the generator at full load
const LOW := 18.0            # % of fuel under which it sputters
const CAN := 45.0            # % a can from the drum puts back
const FILTER_LIFE := 600.0   # real seconds of running before the filter is choked
const FILTER_WARN := 25.0    # % under which the fan labours (and says so)
const SMOKE_CLOG := 4.0      # how much faster it clogs with the panel on fire

var fuel: float = 100.0
var filter: float = 100.0
var _warned_fuel := false
var _warned_filter := false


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


## A can of diesel into the tank. A starved generator then comes back up (it warms again first).
func refuel(power: PowerGrid) -> Dictionary:
	if fuel >= 99.0:
		return {"ok": false, "reason": "full"}
	fuel = minf(100.0, fuel + CAN)
	_warned_fuel = fuel < LOW
	if power.fuel_out:
		power.fuel_out = false
		power.generator_warm = 0.0   # (it catches and comes up to load again)
	refuelled.emit()
	return {"ok": true, "fuel": fuel}


## The filter taken out, beaten clean and put back: the fan turns again.
func clean(power: PowerGrid) -> Dictionary:
	if filter >= 95.0 and not power.jammed.has("ventilation"):
		return {"ok": false, "reason": "clean"}
	filter = 100.0
	_warned_filter = false
	power.jammed.erase("ventilation")
	cleaned.emit()
	return {"ok": true}


func to_dict() -> Dictionary:
	return {"fuel": fuel, "filter": filter}


func from_dict(d: Dictionary) -> void:
	fuel = float(d.get("fuel", 100.0))
	filter = float(d.get("filter", 100.0))
	_warned_fuel = fuel < LOW
	_warned_filter = filter < FILTER_WARN
