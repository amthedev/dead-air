class_name PlayerMind
extends RefCounted
## What the dark and the air do to the operator (Allan, 16/10). Updated by the station every frame
## with real seconds and what it sees: is he in the dark (the station's lights off and no flashlight)
## and is the flashlight on. Testable without a screen.
##
## - dread 0…1: grows in the dark (full in a little over a minute), falls quickly once there is light.
##   Over 0.3 he hears things that are not there; over 0.55 he also sees them; over 0.8 they come
##   close (Hallucinations, in the station). Bad air makes it climb faster.
## - air 0…1: how foul the air he breathes is, from the CO2 meter (the ventilation off: nothing for
##   ten minutes, the worst at twenty-five, the same scale that puts Hellem to sleep). It blurs and
##   darkens his sight and slows him down.
## - battery 0…100: the flashlight's, draining while it is on (about six minutes from full);
##   low it flickers and dims, empty it goes out. It charges only in its charger.

const DREAD_UP := 1.0 / 70.0       # per second in the dark (Allan, 18/10: harder; was 1/120)
const DREAD_DOWN := 1.0 / 40.0     # per second in the light
const AIR_FROM := 600.0            # CO2 meter (game seconds without ventilation): it starts
const AIR_TO := 1500.0             # and is at its worst
const DRAIN := 100.0 / 360.0       # % per second with the flashlight on (six minutes from full; was nine)
const CHARGE := 100.0 / 60.0       # % per second in the charger
const LOW := 15.0                  # % below which it flickers and dims

var dread: float = 0.0
var air: float = 0.0
var battery: float = 100.0
var charging: bool = false


func update(dt: float, in_dark: bool, torch_on: bool, co2: float, powered: bool = true) -> void:
	air = clampf((co2 - AIR_FROM) / (AIR_TO - AIR_FROM), 0.0, 1.0)
	if in_dark:
		dread = minf(1.0, dread + DREAD_UP * (1.0 + air) * dt)
	else:
		dread = maxf(0.0, dread - DREAD_DOWN * dt)
	if charging and powered:
		battery = minf(100.0, battery + CHARGE * dt)
	elif torch_on:
		battery = maxf(0.0, battery - DRAIN * dt)


func flashlight_dead() -> bool:
	return battery <= 0.0


## 0 (out) … 1 (full beam): dims and flickers under LOW.
func beam_strength(t: float) -> float:
	if battery <= 0.0:
		return 0.0
	if battery >= LOW:
		return 1.0
	var k := battery / LOW
	var flicker := 1.0 if sin(t * 31.0) * sin(t * 7.3) < 0.75 - 0.6 * (1.0 - k) else 0.15
	return clampf(0.35 + 0.65 * k, 0.0, 1.0) * flicker


## The hallucination stage: 0 none, 1 sounds, 2 sounds and sights, 3 they come close.
func stage() -> int:
	return 3 if dread >= 0.8 else (2 if dread >= 0.55 else (1 if dread >= 0.3 else 0))


func to_dict() -> Dictionary:
	return {"dread": dread, "battery": battery, "charging": charging}


func from_dict(d: Dictionary) -> void:
	dread = float(d.get("dread", 0.0))
	battery = float(d.get("battery", 100.0))
	charging = bool(d.get("charging", false))
