class_name PanelFire
extends RefCounted
## The power panel catching fire (Allan, 15/10: something that catches fire only if the player gets it
## wrong, and they have to fetch the extinguisher and put it out). The wrong thing is overloading
## the board: every trip of the main breaker heats its contacts, and they cool slowly; trip it
## again before they have cooled (forcing loads back on, resetting into an overload) and the panel
## catches fire. A burning panel cannot be reset, and left alone it takes the generator with it.
## Put out with the extinguisher (spray on it until it is gone); the panel then works again, its
## contacts cold. No timer and no dice: only what the player does sets it off. Updated in real
## seconds by the station (not the mission clock: it ran 45x after the night settled and the fire
## spread in a blink).

signal ignited
signal spread          # left burning: its smoke fills the station (the Simulation fouls the air)
signal put_out

const TRIP_HEAT := 0.55      # one trip heats the contacts this much (1.0: they catch fire)
const COOL_PER_S := 1.0 / 3600.0  # and they cool this much a second: two of his trips within 6 min burn
# (at 1/1200, within 2 min: with the relays' 30 s lockout it almost never happened; Allan 18/10:
# "fica difícil de pegar fogo demais")
# (at 1/300 it was within 30 s, too quick to heed the warning that follows the first: R2b)
# (the relays' own lockout is 30 s, so "within 18 s" could never happen; R2 review, 17/10)
const SPREAD_AFTER := 75.0   # seconds burning before it reaches the generator's feed
const SPRAY_TO_OUT := 3.0    # seconds of spraying that put out a full fire
const REKINDLE_PER_S := 0.08 # an unfinished fire grows back this much a second

var heat: float = 0.0
var state: String = "none"   # none | burning | out (once put out, nights may light it again)
var strength: float = 0.0    # 0 … 1 while burning: how big it is
var burning_for: float = 0.0
var spread_done: bool = false
var _sprayed: bool = false
var _power: PowerGrid


func burning() -> bool:
	return state == "burning"


## The main breaker tripped. Only the player's overloads heat it: a trip the night itself makes
## (the phantom load stepping up, the ENSAIO) never sets the panel on fire behind his back.
func on_trip() -> void:
	if burning() or (_power and _power.external_trip):
		return
	heat += TRIP_HEAT
	if heat >= 1.0:
		state = "burning"
		strength = 0.6
		burning_for = 0.0
		spread_done = false
		ignited.emit()


func update(dt: float, power: PowerGrid) -> void:
	if not burning():
		heat = maxf(0.0, heat - COOL_PER_S * dt)
		return
	burning_for += dt
	if not _sprayed:
		strength = minf(1.0, strength + REKINDLE_PER_S * dt)
	_sprayed = false
	_power = power
	# Left burning it takes the panel's own wiring: the breaker cannot be reset (it stays tripped)
	# until it is out. It used to switch the generator off, which on nights without the generator's
	# switch left the station dark for good and set off the night-2 generator trap (R2 review).
	if burning_for >= SPREAD_AFTER and not spread_done:
		spread_done = true
		spread.emit()


## The extinguisher on it for `dt` seconds. True once it is out.
func spray(dt: float) -> bool:
	if not burning():
		return false
	_sprayed = true
	strength -= dt / SPRAY_TO_OUT
	if strength > 0.0:
		return false
	strength = 0.0
	state = "out"
	heat = 0.0
	put_out.emit()
	return true


func to_dict() -> Dictionary:
	return {"heat": heat, "state": state, "strength": strength, "burning_for": burning_for, "spread": spread_done}


func from_dict(d: Dictionary) -> void:
	heat = float(d.get("heat", 0.0))
	state = str(d.get("state", "none"))
	strength = float(d.get("strength", 0.0))
	burning_for = float(d.get("burning_for", 0.0))
	spread_done = bool(d.get("spread", false))
