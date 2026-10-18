extends Node
## Save slots in user://saves/ (TECH_DESIGN §4). A save is the Simulation state plus where the
## player stands; station nodes rebuild themselves from the Simulation after loading.

signal saved(slot: String)
signal loaded(slot: String)

## Under UserDir: the player's user:// in the game, a throwaway folder in tests and dev runs.
var DIR: String = UserDir.path("saves/")
## Results of each finished chapter, carried into the next (MISSION_01 §10).
var CAMPAIGN: String = UserDir.path("campaign.json")
const QUICK := "quick"
const AUTO := "auto"
## Written right before each of the night's big decisions (DecisionPoints): "Repeat from the
## decision" on the ending card. Never what "Continue" resumes (that is the latest quick or auto save).
const DECISION := "decision"
## The nights in order: the story goes on by itself (no chapter select).
const CHAPTERS := ["m01", "m02", "m03", "m04", "m05"]
const NEXT_KEY := "_next"   # in campaign.json, beside the per-chapter results: the night to play next
## In campaign.json: the persistent world each night left (data/locks.json "persist" keys), by night.
const WORLD_KEY := "_world"

## Set by the station: returns {"position": [x,y,z], "yaw": f, "pitch": f}.
var player_state_provider: Callable
## Set by the station: applies a player state dictionary.
var player_state_consumer: Callable


func _exit_tree() -> void:
	UserDir.cleanup()   # a dev run's own folder (the game's user:// is never touched)


func save(slot: String, extra: Dictionary = {}) -> bool:
	if not Sim.is_running():
		return false
	var data := {
		"version": Simulation.SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"sim": Sim.sim.to_dict(),
		"player": player_state_provider.call() if player_state_provider.is_valid() else {},
	}
	data.merge(extra)
	DirAccess.make_dir_recursive_absolute(DIR)
	if not _write_safely(DIR + slot + ".json", JSON.stringify(data, "\t")):
		push_error("SaveSystem: cannot write %s" % slot)
		return false
	saved.emit(slot)
	return true


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(DIR + slot + ".json")


func read(slot: String) -> Dictionary:
	if not has_save(slot):
		return {}
	return _read_safely(DIR + slot + ".json")


## Restores the simulation; the caller (station) then applies the player part. A save from another
## version of the game is replayed from its intents (Sim.replay_state) instead of being refused.
func load_slot(slot: String) -> bool:
	var data := read(slot)
	if data.is_empty() or not (data.get("sim") is Dictionary):
		return false
	if int(data.get("version", 0)) == Simulation.SAVE_VERSION:
		Sim.load_state(data["sim"])
	elif not Sim.replay_state(data["sim"]):
		return false
	if player_state_consumer.is_valid() and data.has("player"):
		player_state_consumer.call(data["player"])
	loaded.emit(slot)
	return true


## The night a save belongs to ("" when there is none or it cannot be read).
func mission_of(slot: String) -> String:
	return str((read(slot).get("sim", {}) as Dictionary).get("mission", ""))


func latest_slot() -> String:
	var best := ""
	var best_time := 0
	for slot in [QUICK, AUTO]:
		var path: String = DIR + str(slot) + ".json"
		if FileAccess.file_exists(path):
			var t := FileAccess.get_modified_time(path)
			if t > best_time:
				best_time = t
				best = str(slot)
	return best


## Records a finished chapter's results (overwrites a previous run of the same chapter).
func record_campaign(mission_id: String, results: Dictionary) -> void:
	var all := _campaign()
	all[mission_id] = results
	_write_campaign(all)


## Records what a finished night left the world in (a valve opened stays open). Overwrites a previous
## run of the same night, so replaying a night starts from what the nights before it left.
func record_world(mission_id: String, snapshot: Dictionary) -> void:
	var all := _campaign()
	var worlds: Dictionary = all.get(WORLD_KEY, {})
	worlds[mission_id] = snapshot
	all[WORLD_KEY] = worlds
	_write_campaign(all)


## The world as a night starts: every earlier night's snapshot laid over the last, in order.
func world_before(mission_id: String) -> Dictionary:
	var worlds: Dictionary = _campaign().get(WORLD_KEY, {})
	var out := {"facts": {}, "flags": {}}
	var i := CHAPTERS.find(mission_id)
	for j in (i if i >= 0 else 0):
		var snap: Dictionary = worlds.get(CHAPTERS[j], {})
		(out["facts"] as Dictionary).merge(snap.get("facts", {}), true)
		(out["flags"] as Dictionary).merge(snap.get("flags", {}), true)
	return out


## After a night ends: the next one is where "Continue" takes the player ("end" after the last).
func advance_after(mission_id: String) -> void:
	var i := CHAPTERS.find(mission_id)
	var all := _campaign()
	all[NEXT_KEY] = CHAPTERS[i + 1] if i >= 0 and i + 1 < CHAPTERS.size() else "end"
	_write_campaign(all)


## A lost night: the story stays on it ("Continue" starts it again).
func stay_on(mission_id: String) -> void:
	var all := _campaign()
	all[NEXT_KEY] = mission_id
	_write_campaign(all)


## Plays a night again (the ending card, or the pause menu): the story goes back to it, with what
## the nights before it carried. Its own results are overwritten when it ends again.
func replay(mission_id: String) -> void:
	var all := _campaign()
	all[NEXT_KEY] = mission_id
	_write_campaign(all)
	Sim.new_game(mission_id)


## The save point before a decision of the night in progress (DecisionPoints): its point id.
func save_decision(point_id: String) -> bool:
	return save(DECISION, {"decision": {"id": point_id, "mission": Sim.sim.mission_id,
		"time_s": Sim.sim.clock.time_s}})


## The decision point saved for this night: {"id", "mission", "time_s"}, or {} when there is none for
## it (none reached yet, or the save belongs to another night).
func decision_point(mission_id: String) -> Dictionary:
	var data := read(DECISION)
	var point: Dictionary = data.get("decision", {}) if data.get("decision") is Dictionary else {}
	if point.is_empty() or str(point.get("mission", "")) != mission_id or mission_of(DECISION) != mission_id:
		return {}
	return point


## Plays a night again from its last decision point: the story goes back to that night as with
## replay(), and the station loads the decision save (its results are overwritten when it ends again,
## as a whole replay's are). false when this night has no decision point saved.
func replay_from_decision(mission_id: String) -> bool:
	if decision_point(mission_id).is_empty():
		return false
	var all := _campaign()
	all[NEXT_KEY] = mission_id
	_write_campaign(all)
	Engine.get_main_loop().set_meta("load_slot", DECISION)
	return true


## The latest save of either kind (quick or auto), "" when there is none.
func latest_loadable() -> String:
	var best := ""
	var best_time := -1
	for slot in [QUICK, AUTO]:
		if has_save(slot):
			var t := FileAccess.get_modified_time(DIR + str(slot) + ".json")
			if t > best_time:
				best = str(slot)
				best_time = t
	return best


## The night the story is at: "" before the first shift, "end" after the last.
func next_chapter() -> String:
	var all := _campaign()
	if all.has(NEXT_KEY):
		return str(all[NEXT_KEY])
	for id in CHAPTERS:   # campaigns from before this field: the first night not yet finished
		if not all.has(id):
			return id if not all.is_empty() else ""
	return "end"


## What "Continue" does: {"slot": s} resumes a save of the night in progress, {"mission": id}
## starts the next night, {} when there is nothing to continue.
func resume() -> Dictionary:
	var next := next_chapter()
	var latest := latest_slot()
	if latest != "":
		var data := read(latest)
		var mission := str((data.get("sim", {}) as Dictionary).get("mission", ""))
		var ended := campaign_results(mission).size() > 0 and (next == "" or mission != next)
		var loadable := int(data.get("version", 0)) == Simulation.SAVE_VERSION \
				or (data.get("sim", {}) as Dictionary).get("intent_log") is Array   # replayed
		if mission != "" and not ended and loadable:
			return {"slot": latest}
	if next != "" and next != "end":
		return {"mission": next}
	return {}


## A new shift from the first night: the old saves and results are cleared.
func start_over() -> void:
	for slot in [QUICK, AUTO, DECISION]:
		for suffix in [".json", ".json.bak"]:
			if FileAccess.file_exists(DIR + str(slot) + suffix):
				DirAccess.remove_absolute(DIR + str(slot) + suffix)
	_write_campaign({NEXT_KEY: CHAPTERS[0]})


func _write_campaign(all: Dictionary) -> void:
	if not _write_safely(CAMPAIGN, JSON.stringify(all, "\t")):
		push_error("SaveSystem: cannot write the campaign")


## A save is never left half-written: the text goes to a ".tmp" first, is read back, and only then
## takes the save's place; the save it replaces stays as ".bak". A crash, a full disk or a power cut
## mid-write used to leave a truncated campaign.json, read back as "no campaign": the four nights
## before it (and the hidden ending that needs them) were lost.
func _write_safely(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:   # the disk took less than it was given
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path) and _parse(FileAccess.get_file_as_string(path)) is Dictionary:
		DirAccess.copy_absolute(path, path + ".bak")   # the last good one, if this one is lost
	return DirAccess.rename_absolute(tmp, path) == OK


## The save at `path`, or its ".bak" when the save itself is missing or damaged; {} when neither reads.
func _read_safely(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var parsed: Variant = _parse(FileAccess.get_file_as_string(candidate))
			if parsed is Dictionary:
				return parsed
	return {}


func _parse(text: String) -> Variant:
	var json := JSON.new()   # JSON.parse_string prints an error for a damaged file; this stays quiet
	return json.data if json.parse(text) == OK else null


## The results a chapter ended with, or {} when it was never finished.
func campaign_results(mission_id: String) -> Dictionary:
	return _campaign().get(mission_id, {}) if mission_id != "" and mission_id != NEXT_KEY and mission_id != WORLD_KEY else {}


func _campaign() -> Dictionary:
	return _read_safely(CAMPAIGN)
