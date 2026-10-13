extends GutTest
## A save from another version of the game is not lost: it is replayed from its intents
## (Sim.replay_state), and the night it rebuilds is the night that was saved.


func after_each() -> void:
	Sim.sim = null


## A first night well under way: contact, evidence, the strain gauge, the deck contested.
func _played_night() -> Dictionary:
	Sim.new_game("m01")
	var s := Sim.sim
	s.advance(s.time_until("03:02:30"))
	Sim.intent({"type": "radio.answer"})
	Sim.intent({"type": "signal.observe", "id": "S03"})
	Sim.intent({"type": "signal.observe", "id": "S01"})
	s.advance(40.0)
	Sim.intent({"type": "signal.inspect", "id": "S01"})
	Sim.intent({"type": "radio.contest", "evidence": "S03"})
	Sim.intent({"type": "power.switch", "load": "sg_n2", "on": true})
	s.advance(260.0)
	Sim.intent({"type": "signal.observe", "id": "S04"})
	s.advance(95.5)
	return s.to_dict()


## Same structure, same values (floats to the millisecond: the replay reaches each moment by other steps).
func _same(a: Variant, b: Variant, path: String) -> void:
	if a is Dictionary and b is Dictionary:
		assert_eq((a as Dictionary).keys().size(), (b as Dictionary).keys().size(), path + " keys")
		for k in a:
			if (b as Dictionary).has(k):
				_same(a[k], b[k], "%s.%s" % [path, k])
			else:
				fail_test("%s.%s missing after replay" % [path, k])
	elif a is Array and b is Array:
		assert_eq((a as Array).size(), (b as Array).size(), path + " size")
		for i in mini((a as Array).size(), (b as Array).size()):
			_same(a[i], b[i], "%s[%d]" % [path, i])
	elif (a is float or a is int) and (b is float or b is int):
		assert_almost_eq(float(a), float(b), 0.001, path)
	else:
		assert_eq(a, b, path)


func test_replaying_the_intents_rebuilds_the_same_night() -> void:
	var saved := _played_night()
	assert_true(Sim.replay_state(saved))
	_same(saved, Sim.sim.to_dict(), "sim")
	assert_true(Sim.sim.signals.is_discovered("S04"), "what the player found is found again")


func test_a_save_of_another_version_loads_by_replay() -> void:
	var saved := _played_night()
	var path := SaveSystem.DIR + "replay_test.json"
	DirAccess.make_dir_recursive_absolute(SaveSystem.DIR)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": Simulation.SAVE_VERSION - 1, "sim": saved}))
	f.close()
	Sim.sim = null
	assert_true(SaveSystem.load_slot("replay_test"), "an older save is replayed, not refused")
	assert_almost_eq(Sim.sim.clock.time_s, float(saved["clock"]["time_s"]), 0.001)
	assert_true(Sim.sim.signals.is_discovered("S03"))
	DirAccess.remove_absolute(path)


func test_a_save_without_intents_cannot_be_replayed() -> void:
	assert_false(Sim.replay_state({"mission": "m01"}))
