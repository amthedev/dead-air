class_name RobotModel
extends RefCounted
## The maintenance robot's numbers (MISSION_01 §8): battery, radio link quality and command
## latency. Movement and collision belong to the robot node, which reports distance and bends.

const DRAIN_MOVING := 100.0 / 1440.0    # % per game second: ~12 real minutes of driving
const DRAIN_LIGHT := 0.5 * DRAIN_MOVING
const DRAIN_INFRARED := 0.15 * DRAIN_MOVING   # the infrared LEDs: a weak wash, cheap to run
const DRAIN_IDLE := 0.05 * DRAIN_MOVING
const CHARGE_RATE := 100.0 / 600.0      # % per game second on the dock
const MAX_RANGE_M := 140.0
const BEND_LOSS := 0.12
const MAX_LATENCY := 0.8                # real seconds at the edge of the signal

var battery: float = 100.0
var moving: bool = false
var light: bool = false
var infrared: bool = false
var docked: bool = true
## Chapter 4: the Line K gallery is cold and wet; the Simulation scales the drain while it is there.
var drain_scale: float = 1.0


func update(dt: float, charger_powered: bool) -> void:
	if docked:
		if charger_powered:
			battery = minf(100.0, battery + CHARGE_RATE * dt)
		return
	var drain := DRAIN_IDLE
	if moving:
		drain += DRAIN_MOVING
	if light:
		drain += DRAIN_LIGHT
	elif infrared:
		drain += DRAIN_INFRARED
	battery = maxf(0.0, battery - drain * drain_scale * dt)


func is_dead() -> bool:
	return battery <= 0.0


## Link quality 0..1 from distance along the tunnel and the number of bends between robot and relay.
static func signal_strength(distance_m: float, bends: int, eco: bool) -> float:
	if eco:
		return 0.0
	var by_distance := clampf(1.0 - pow(distance_m / MAX_RANGE_M, 1.6), 0.0, 1.0)
	return clampf(by_distance - BEND_LOSS * bends, 0.0, 1.0)


static func latency(strength: float) -> float:
	return MAX_LATENCY * clampf(1.0 - strength, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"battery": battery, "moving": moving, "light": light, "infrared": infrared, "docked": docked}


func from_dict(d: Dictionary) -> void:
	battery = float(d["battery"])
	moving = bool(d["moving"])
	light = bool(d["light"])
	infrared = bool(d.get("infrared", false))
	docked = bool(d["docked"])
