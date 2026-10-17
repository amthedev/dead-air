extends GutTest
## The persistent world in the station (data/locks.json): every night has the same furniture. What
## is not yet a night's stands locked, covered or sealed and says why when tried (a line and a
## sound, nothing moves); what an earlier night opened or pinned up stands so on the nights after,
## through a save and a load.

const ASIDE := ".test_aside"

var station: Station


func _paths() -> Array[String]:
	var out: Array[String] = []
	for suffix in ["", ".bak", ".tmp"]:
		out.append(SaveSystem.CAMPAIGN + suffix)
	return out


func before_each() -> void:
	for path in _paths():   # the player's own campaign is set aside: these nights start clean
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, path + ASIDE)


func after_each() -> void:
	for page in get_tree().root.get_children():
		if page is DocumentProp.DocumentReader:
			page.queue_free()
	get_tree().paused = false
	for path in _paths():
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		if FileAccess.file_exists(path + ASIDE):
			DirAccess.rename_absolute(path + ASIDE, path)


func _build(mission: String, world: Dictionary = {}) -> void:
	Sim.new_game(mission)
	if not world.is_empty():
		Sim.sim.apply_world(world)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


## The note on screen (or queued behind it) says this line.
func _noted(key: String) -> bool:
	var subs := station._subtitles
	if subs._note.text == tr(key):
		return true
	for n in subs._notes:
		if str(n["text"]) == tr(key):
			return true
	return false


func _furniture(mission: String) -> void:
	for id in ["cabinet", "timeline", "recorder", "works_log", "plan", "tapes", "field", "shift_notes"]:
		assert_true(station.consoles.has(id), "%s: the %s stands there" % [mission, id])
	assert_not_null(station.get_node_or_null("Amplifier"), "%s: the amplifier's stand" % mission)
	for path in ["KDoor/TryDoor", "KDoor/KShaft/KRiser", "KDoor/RiserUse", "K49Cutters", "MugDrum", "GasKit", "Shelf2"]:
		assert_not_null(station.get_node_or_null(path), "%s: %s" % [mission, path])


func test_night_one_has_everything_locked_with_a_reason() -> void:
	await _build("m01")
	_furniture("m01")
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	cabinet._on_used(station.player)
	assert_true(_noted("locks.archive_cabinet.locked"), "the cabinet: no key on the ring")
	assert_false(get_tree().paused, "no page opens")
	assert_true(cabinet._yank_t >= 0.0, "the cabinet jerks against its bolt")
	var wall := station.consoles["timeline"] as TimelineWall
	assert_eq(wall._mode, Locks.LOCKED)
	assert_null(wall._board, "bare cork: no paper on it")
	wall._on_used(station.player)
	assert_true(_noted("locks.timeline_wall.locked"))
	assert_null(station.player.console, "the view stays with the player")
	var recorder := station.consoles["recorder"] as RecorderConsole
	assert_true(recorder.covered)
	assert_not_null(recorder.get_node_or_null("DustSheet"))
	recorder._on_used(station.player)
	assert_true(_noted("locks.recorder.locked"))
	assert_null(station.player.console)
	var plan := station.consoles["plan"] as DocumentProp
	assert_false(plan._held.visible, "the plan is still rolled in its tube")
	plan._on_used(station.player)
	assert_true(_noted("locks.plan_1971.locked"))
	var amp := station.get_node("Amplifier") as AntennaAmplifier
	assert_true(amp.sealed)
	(amp.get_node("CrateUse") as Interactable).use(station.player)
	assert_true(_noted("locks.amplifier_case.locked"))
	(station.get_node("KDoor/TryDoor") as Interactable).use(station.player)
	assert_true(_noted("locks.k49_door.locked"))
	(station.get_node("ShelfGap") as Interactable).use(station.player)
	assert_true(_noted("locks.k49_gap.locked"))
	var field := station.consoles["field"] as FieldControl
	assert_not_null(field._remote)
	assert_string_contains(field._remote.text, tr("locks.field.no_link"))
	field._remote.pressed.emit()
	assert_true(_noted("locks.field_link.locked"))


func test_night_one_reads_the_works_log_and_the_k_tag() -> void:
	await _build("m01")
	var doc := station.consoles["works_log"] as DocumentProp
	assert_true(doc._held.visible)
	assert_eq(Sim.sim.locks.state("plan_1971"), Locks.LOCKED)
	assert_false(Sim.sim.signals.is_defined("K4"), "the tag is read, but K4 is a clue of night two")


func test_the_k49_door_is_shut_and_solid_until_it_is_cut() -> void:
	await _build("m02")
	var door := station.get_node("KDoor") as Node3D
	assert_false(station._weld.severed(), "the bar is still welded across the gap")
	assert_eq((door.get_node("Leaf") as Node3D).rotation_degrees.y, 0.0)
	assert_not_null(door.get_node_or_null("Leaf/LeafBody"), "the leaf blocks the doorway")
	for lamp in station._shaft_lights:
		assert_false(lamp.visible, "line K's lamps stay dark behind the welded leaf")
	assert_false(station._k_revealed, "night two: the shelf still stands against the wall")
	assert_false(Sim.sim.world.is_flag("k49.found"))
	Sim.intent({"type": "signal.observe", "id": "K5"})
	Sim.sim.advance(1.0)
	assert_false(Sim.sim.world.is_flag("k49.found"), "seen through the gap is not yet in the open (Allan 17/10)")
	Sim.intent({"type": "k49.found"})   # the operator dragged the shelf out
	assert_true(Sim.sim.world.is_flag("k49.found"), "found, and carried")
	station._process(0.016)
	assert_true(station._k_revealed)


func test_an_open_k49_door_stays_open_on_the_next_night() -> void:
	await _build("m05", {"facts": {}, "flags": {"k49.open": true, "k49.found": true}})
	var door := station.get_node("KDoor") as Node3D
	assert_almost_eq((door.get_node("Leaf") as Node3D).rotation_degrees.y, -Station.K_OPEN_DEG, 0.01, "already open: it does not swing again")
	assert_true(station._weld.severed(), "the bar was cut through on night four")
	assert_false((door.get_node("TryDoor") as Interactable).enabled)
	for lamp in station._shaft_lights:
		assert_true(lamp.visible)
	assert_true(station._k_revealed)
	var amp := station.get_node("Amplifier") as AntennaAmplifier
	assert_false(amp.sealed, "night five: the amplifier is out of its crate")
	assert_not_null(amp.get_node_or_null("Crate"), "and the emptied crate stays beside it")


func test_the_k_riser_is_locked_before_night_five() -> void:
	await _build("m04", {"facts": {}, "flags": {"k49.open": true}})
	(station.get_node("KDoor/RiserUse") as Interactable).use(station.player)
	assert_true(_noted("locks.k_riser.locked"))
	assert_false(Sim.sim.world.is_flag("k.cut.riser"))


func test_night_three_pins_the_wall_and_night_four_keeps_it_filed() -> void:
	Sim.new_game("m03")
	for id in ["A3", "R2", "R3"]:
		Sim.sim.signals.discover(id, Sim.sim.clock.time_s)
	Sim.sim.run_effects([{"set_flag": {"found.drawer214": true}}])
	var record := Station.world_record(Sim.sim)
	var pinned: Dictionary = record["flags"]["timeline.pinned"]
	assert_eq((pinned["cards"] as Array).size(), 3)
	assert_true(record["flags"].has("found.drawer214"))
	assert_true(record["facts"].has("tracao.aurora"), "the relays' last state is carried")
	SaveSystem.record_world("m03", JSON.parse_string(JSON.stringify(record)))   # as campaign.json holds it
	await _build("m04")
	assert_true(Sim.sim.world.flag("timeline.pinned") is Dictionary)
	var wall := station.consoles["timeline"] as TimelineWall
	assert_eq(wall._mode, Locks.DONE)
	wall._refresh(0.1)
	await wait_frames(1)
	assert_eq(wall._cards.get_child_count(), 3, "the same three cards, where they were")
	for card in wall._cards.get_children():
		assert_eq(card.find_children("*", "Button", true, false).size(), 0, "filed: nothing to move")
	wall._on_used(station.player)
	assert_true(_noted("locks.timeline_wall.done"))
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	assert_true(cabinet._opened, "the drawer forced on night three stands open")
	var field := station.consoles["field"] as FieldControl
	assert_string_contains(field._remote.text, tr("locks.field.link_lost"))
	assert_string_contains(field._remote.text, tr("field.se07_dead"))
	field._remote.pressed.emit()
	assert_true(_noted("locks.field_link.done"))
	# and a save of night four keeps the record
	var copy := Simulation.create("m04")
	copy.from_dict(JSON.parse_string(JSON.stringify(Sim.sim.to_dict())))
	assert_eq((copy.world.flag("timeline.pinned") as Dictionary)["cards"].size(), 3)


func test_a_drawer_never_forced_stays_jammed_until_night_five() -> void:
	await _build("m04")
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	assert_false(cabinet._opened)
	cabinet._on_used(station.player)   # unlocked from night three: its page opens
	assert_true(get_tree().paused)


func test_tapes_found_stay_on_the_shelf() -> void:
	Sim.new_game("m01")
	Sim.sim.run_effects([{"set_flag": {"tape.tx_d4": true}}])
	var shelf := TapeDeckConsole.shelf_record(Sim.sim)
	assert_eq(shelf.size(), 3, "night one's three reels are in the archive")
	SaveSystem.record_world("m01", JSON.parse_string(JSON.stringify(Station.world_record(Sim.sim))))
	# Night two: the K loop is not found (the robot never went to Sala K), so it does not go on the shelf.
	var m02: Simulation = Sim.fresh("m02")
	var after := TapeDeckConsole.shelf_record(m02)
	assert_eq(after.size(), 3)
	assert_false(after.any(func(e: Variant) -> bool: return str(e["id"]) == "k_loop"))
	m02.run_effects([{"set_flag": {"robot.k_rack": true}}])
	assert_true(TapeDeckConsole.shelf_record(m02).any(func(e: Variant) -> bool: return str(e["id"]) == "k_loop"))
	await _build("m02", {"facts": {}, "flags": {"tapes.shelf": JSON.parse_string(JSON.stringify(shelf))}})
	var deck := station.consoles["tapes"] as TapeDeckConsole
	Sim.intent({"type": "power.switch", "load": "tape_deck", "on": true})
	deck._rebuild_list()
	var texts: Array[String] = []
	for b in deck._list.get_children():
		if b is Button and not b.is_queued_for_deletion():
			texts.append((b as Button).text)
	assert_true(texts.any(func(t: String) -> bool: return t.begins_with(tr("tapes.tx_d4")) and t.contains(tr("locks.tapes.archived")) and t.ends_with("✓")))
	assert_true(texts.any(func(t: String) -> bool: return t.begins_with(tr("tapes.cam01_d1")) and t.contains(tr("locks.tapes.archived"))))
	var log_before := Sim.sim.intent_log.size()
	deck._tx_tape = "tx_d4"
	deck._set_mode("tx")
	for i in 400:
		deck._refresh(0.1)
	assert_eq(Sim.sim.intent_log.size(), log_before, "a shelf tape plays; it records nothing")


func test_night_two_uncovers_the_recorder_and_unseals_the_plan() -> void:
	await _build("m02")
	var recorder := station.consoles["recorder"] as RecorderConsole
	assert_false(recorder.covered)
	assert_null(recorder.get_node_or_null("DustSheet"))
	var plan := station.consoles["plan"] as DocumentProp
	assert_true(plan._held.visible, "the plan is out on its clipboard, the tube beside it")
	assert_not_null(plan.get_node_or_null("Tube"))
	assert_true((station.consoles["cabinet"] as ArchiveCabinet)._seen)
	(station.consoles["cabinet"] as ArchiveCabinet)._on_used(station.player)
	assert_true(_noted("locks.archive_cabinet.locked"), "the cabinet's key still is not on the ring")


func test_every_night_has_the_same_furniture_and_its_locks_say_why() -> void:
	for mission in Locks.CHAPTERS:
		await _build(mission)
		_furniture(mission)
		var amp := station.get_node("Amplifier") as AntennaAmplifier
		assert_not_null(amp.get_node_or_null("Crate"), "%s: the amplifier's crate (sealed, or emptied beside it)" % mission)
		assert_eq(amp.sealed, mission != "m05", "%s: the crate is sealed until night five" % mission)
		assert_not_null(station.get_node_or_null("KDoor/Leaf/LeafBody"), "%s: door K-49 is built" % mission)
		for id in ["archive_cabinet", "timeline_wall", "recorder", "amplifier_case", "plan_1971", "k49_door", "k49_gap", "k_riser", "field_link"]:
			var r := Sim.sim.locks.try(id)
			if r["ok"]:
				continue
			var line := str(r["line"])
			assert_ne(line, "", "%s: %s answers with a line" % [mission, id])
			assert_ne(tr(line), line, "%s: %s's line is translated" % [mission, id])
			assert_ne(str(r["sfx"]), "", "%s: %s answers with a sound" % [mission, id])
		station.queue_free()
		await wait_frames(1)


func test_the_dust_sheet_hangs_clear_of_the_wall() -> void:
	await _build("m01")
	var recorder := station.consoles["recorder"] as RecorderConsole
	var sheet := recorder.get_node("DustSheet") as MeshInstance3D
	var box := sheet.get_aabb()
	assert_gt(box.position.z, RecorderConsole.WALL_FACE, "the cloth stops at the wall behind the monitor")
	assert_lt(box.position.y, RecorderConsole.CABINET_TOP - 0.2, "and falls over the cabinet's sides")


## The player stands at `at` looking towards `look` (his head level).
func _stand(at: Vector3, look: Vector3) -> void:
	station.player.global_position = at
	var d := look - at
	station.player.rotation.y = atan2(-d.x, -d.z)
	var eye := station.player.head.global_position.y
	station.player.head.rotation.x = atan2(look.y - eye, Vector2(d.x, d.z).length())


func test_the_forced_drawer_waits_for_a_hand_and_never_moves_in_sight() -> void:
	await _build("m03")
	var mara := station.hellem()
	mara.global_position = MaraActor.SPOTS["home"]["pos"]   # far from it, in the radio room
	mara.visible = false
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	_stand(Vector3(-7.6, 0, -2.0), cabinet.global_position + Vector3(0, 0.3, 0))
	cabinet._refresh(0.016)   # a frame of the night before she forces it
	Sim.sim.run_effects([{"set_flag": {"found.drawer214": true}}])
	for i in 120:   # 12 s watched: nobody at it, it does not move
		cabinet._refresh(0.1)
	assert_eq(cabinet._drawer, "waiting")
	assert_eq(cabinet._run_x, 0.0, "shut while the operator looks at it")
	_stand(Vector3(-7.6, 0, -2.0), Vector3(-9.0, 1.6, -2.0))   # he turns his back on it
	cabinet._refresh(0.1)
	assert_eq(cabinet._drawer, "open")
	assert_almost_eq(cabinet._run_x, cabinet._forced_out(), 0.0001, "as far as it comes out when she forces it")


func test_the_forced_drawer_stops_clear_of_her_shoes() -> void:
	await _build("m03")
	var mara := station.hellem()
	mara.global_position = MaraActor.SPOTS["cabinet"]["pos"]
	mara._at = "cabinet"
	mara._face(MaraActor.SPOTS["cabinet"]["face"], true)
	Sim.intent({"type": "mara.task", "task": "find_plan"})
	Sim.sim.advance(59.0)
	var cabinet := station.consoles["cabinet"] as ArchiveCabinet
	for i in 90:
		await wait_frames(1)
	assert_true(Sim.sim.world.is_flag("found.drawer214"))
	assert_eq(cabinet._drawer, "open", "forced while she stood at it")
	assert_gte(cabinet._run_x, ArchiveCabinet.FORCE_JOLT - 0.001, "out by its jolt at least")
	assert_lte(cabinet._run_x, cabinet._forced_out() + 0.0001)
	# on the next night it stands out just as far
	var out := cabinet._run_x
	SaveSystem.record_world("m03", JSON.parse_string(JSON.stringify(Station.world_record(Sim.sim))))
	station.queue_free()
	await wait_frames(1)
	await _build("m04")
	var next := station.consoles["cabinet"] as ArchiveCabinet
	next._refresh(0.016)
	assert_almost_eq(next._run_x, out, 0.001)


func test_the_shelf_never_slides_by_itself_in_sight() -> void:
	# Allan 17/10: it used to be found pulled out once the operator looked away; now it never
	# moves at all unless he drags it (a discovery, not a gift).
	await _build("m02")
	var mara := station.hellem()
	mara.global_position = MaraActor.SPOTS["home"]["pos"]
	var shelf := station.get_node("Shelf2") as Node3D
	_stand(Vector3(-8.6, 0, -2.4), shelf.global_position + Vector3(0, 1.0, 0))
	var home := shelf.global_position
	Sim.intent({"type": "signal.observe", "id": "K5"})
	Sim.sim.advance(1.0)
	station._process(0.016)
	for i in 120:
		station._step_shelf(0.1)
	assert_almost_eq(shelf.global_position.distance_to(home), 0.0, 0.0001, "against the wall while watched")
	_stand(Vector3(-8.6, 0, -2.4), Vector3(0, 1.6, -2.4))   # back turned
	for i in 120:
		station._process(0.1)
	assert_almost_eq(shelf.global_position.distance_to(home), 0.0, 0.0001, "and with his back turned")
	assert_ne(station._shelf_move, "out")
