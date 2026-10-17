class_name Locks
extends RefCounted
## The persistent world's in-world locks (data/locks.json). Nothing appears or vanishes between
## nights: a thing that is not ready yet stands there LOCKED for a physical reason (a seized valve, a
## bolted grate, a chained gate, a breaker tagged out), and trying it gives a line and a sound.
##
## Per id:  "initial": "locked"|"open", "unlock": condition, "done": condition,
##          "use_when_locked": {"line", "sfx", "lines": [{"if", "line"}]}, "after_done": {"line", "sfx"},
##          "persist": ["fact:<id>", "flag:<id>"]   (carried into the nights after this one)
## An effect {"unlock": id} (or the flag "lock.<id>") opens a lock for good, whatever its condition.
## Top level "persist": world keys carried between nights that belong to no lock (station props).

const PATH := "res://data/locks.json"
## The nights in order (same as SaveSystem.CHAPTERS; the Simulation does not depend on autoloads).
const CHAPTERS := ["m01", "m02", "m03", "m04", "m05"]

const LOCKED := "locked"
const OPEN := "open"
const DONE := "done"

static var _cache: Dictionary = {}

var defs: Dictionary = {}
var _sim: Simulation


static func load_defs() -> Dictionary:
	if _cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_cache = parsed if parsed is Dictionary else {"locks": {}, "persist": []}
	return _cache


static func chapter_index(mission_id: String) -> int:
	var i := CHAPTERS.find(mission_id)
	return i if i >= 0 else CHAPTERS.size()   # a test or unknown mission sits after the campaign


func setup(sim: Simulation, data: Dictionary = {}) -> void:
	_sim = sim
	defs = (data if not data.is_empty() else load_defs()).get("locks", {})


func has(id: String) -> bool:
	return defs.has(id)


## "locked", "open" or "done" ("open" for an id that has no lock).
func state(id: String) -> String:
	if not defs.has(id):
		return OPEN
	var d: Dictionary = defs[id]
	if d.has("done") and Condition.evaluate(d["done"], _sim):
		return DONE
	if _sim.world.is_flag("lock." + id):
		return OPEN
	if str(d.get("initial", LOCKED)) == OPEN:
		return OPEN
	if d.has("unlock") and Condition.evaluate(d["unlock"], _sim):
		return OPEN
	return LOCKED


## Trying it: {ok: true} when it can be worked now, else {ok: false, reason, line, sfx}.
func try(id: String) -> Dictionary:
	var s := state(id)
	if s == OPEN:
		return {"ok": true}
	var d: Dictionary = defs[id]
	var say: Dictionary = d.get("use_when_locked" if s == LOCKED else "after_done", {})
	for alt in say.get("lines", []):   # a different line while its condition holds (the first that does)
		if Condition.evaluate((alt as Dictionary)["if"], _sim):
			say = say.duplicate()
			say["line"] = alt["line"]
			break
	return {"ok": false, "reason": "locked" if s == LOCKED else "done",
		"line": str(say.get("line", "")), "sfx": str(say.get("sfx", "thunk"))}


func unlock(id: String) -> void:
	_sim.world.set_flag("lock." + id, true)


## Every world key carried between nights: the locks' own, the top-level list, and lock.* flags.
static func persist_keys(data: Dictionary = {}) -> Array[String]:
	var src := data if not data.is_empty() else load_defs()
	var out: Array[String] = []
	for k in src.get("persist", []):
		out.append(str(k))
	for id in src.get("locks", {}):
		for k in (src["locks"][id] as Dictionary).get("persist", []):
			if not out.has(str(k)):
				out.append(str(k))
		out.append("flag:lock." + str(id))
	return out


## The persisted part of the world as it stands now: {"facts": {...}, "flags": {...}} (unset keys left out).
static func snapshot(world: WorldState, data: Dictionary = {}) -> Dictionary:
	var facts := {}
	var flags := {}
	for key in persist_keys(data):
		var kind := key.get_slice(":", 0)
		var id := key.substr(kind.length() + 1)
		if kind == "fact" and world.facts.has(id):
			facts[id] = world.facts[id]
		elif kind == "flag" and world.flags.has(id) and world.flags[id] != null:
			flags[id] = world.flags[id]
	return {"facts": facts, "flags": flags}


## Lays a snapshot over the world (a fresh night, before the station and tunnel are built).
static func merge(world: WorldState, snap: Dictionary) -> void:
	for id in snap.get("facts", {}):
		world.facts[id] = snap["facts"][id]
	for id in snap.get("flags", {}):
		world.flags[id] = snap["flags"][id]
