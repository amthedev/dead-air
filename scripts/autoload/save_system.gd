extends Node
## Save slots in user://saves/ (TECH_DESIGN §4). A save is the Simulation state plus where the
## player stands; station nodes rebuild themselves from the Simulation after loading.

signal saved(slot: String)
signal loaded(slot: String)

const DIR := "user://saves/"
const QUICK := "quick"
const AUTO := "auto"

## Set by the station: returns {"position": [x,y,z], "yaw": f, "pitch": f}.
var player_state_provider: Callable
## Set by the station: applies a player state dictionary.
var player_state_consumer: Callable


func save(slot: String) -> bool:
	if not Sim.is_running():
		return false
	var data := {
		"version": Simulation.SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"sim": Sim.sim.to_dict(),
		"player": player_state_provider.call() if player_state_provider.is_valid() else {},
	}
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + slot + ".json", FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % slot)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	saved.emit(slot)
	return true


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(DIR + slot + ".json")


func read(slot: String) -> Dictionary:
	if not has_save(slot):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + slot + ".json"))
	return parsed if parsed is Dictionary else {}


## Restores the simulation; the caller (station) then applies the player part.
func load_slot(slot: String) -> bool:
	var data := read(slot)
	if data.is_empty() or int(data.get("version", 0)) != Simulation.SAVE_VERSION:
		return false
	Sim.load_state(data["sim"])
	if player_state_consumer.is_valid() and data.has("player"):
		player_state_consumer.call(data["player"])
	loaded.emit(slot)
	return true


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
