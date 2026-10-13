extends GutTest
## The save's shape is pinned to Simulation.SAVE_VERSION. A save of the running version is loaded
## straight (from_dict); one of another version is replayed from its intents (Sim.replay_state).
## So when the shape changes, SAVE_VERSION must go up, or an old save would be fed to from_dict in a
## shape it no longer reads. Bumping the version records the new shape here by itself.

const FIXTURE := "res://tests/data/save_shape.json"
const PER_MISSION := ["accumulators", "meters"]   # their keys are each chapter's own ids


func _shape() -> Array:
	var keys := {}
	for m in ["m01", "m02", "m03", "m04", "m05"]:
		var d := Simulation.create(m).to_dict()
		for k in d:
			keys[str(k)] = true
			if d[k] is Dictionary and not PER_MISSION.has(k):
				for k2 in d[k]:
					keys["%s.%s" % [k, k2]] = true
	var out := keys.keys()
	out.sort()
	return out


func test_the_save_shape_changes_only_with_its_version() -> void:
	var now := _shape()
	var pinned: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)) if FileAccess.file_exists(FIXTURE) else {}
	if pinned.is_empty() or Simulation.SAVE_VERSION > int(pinned.get("save_version", 0)):
		var f := FileAccess.open(FIXTURE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"save_version": Simulation.SAVE_VERSION, "shape": now}, "\t") + "\n")
		f.close()
		pass_test("recorded the shape of save version %d" % Simulation.SAVE_VERSION)
		return
	var was: Array = pinned["shape"]
	var added := now.filter(func(k: String) -> bool: return not was.has(k))
	var gone := was.filter(func(k: String) -> bool: return not now.has(k))
	assert_true(added.is_empty() and gone.is_empty(),
		"the save changed shape (new %s, gone %s): raise Simulation.SAVE_VERSION so older saves are replayed instead of loaded, then run the tests again (this file records the new shape)" % [added, gone])
