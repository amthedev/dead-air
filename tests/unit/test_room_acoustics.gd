extends GutTest
## Room acoustics, the generator's governor and footfalls (docs/PONTOS_CEGOS.md §2.6-2.9), without
## sound: the rules are numbers.


func test_each_room_is_found_by_the_station_plan() -> void:
	assert_eq(RoomAcoustics.room_at(Vector3(0, 1.6, -5)), "radio")
	assert_eq(RoomAcoustics.room_at(Vector3(-8.3, 1.6, -4)), "archive")
	assert_eq(RoomAcoustics.room_at(Vector3(-7, 1.6, 4)), "energy")
	assert_eq(RoomAcoustics.room_at(Vector3(7, 1.6, 4)), "workshop")
	assert_eq(RoomAcoustics.room_at(Vector3(3, 1.6, 0)), "corridor")
	assert_eq(RoomAcoustics.room_at(Vector3(15, 1.6, 0)), "", "the vestibule behind the blast door")
	assert_eq(RoomAcoustics.room_at(Vector3(8.4, -3.0, 6.3)), "", "the tunnel under the workshop")


func test_room_sizes_in_the_data_are_the_stations() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RoomAcoustics.DATA))
	for id in ["radio", "archive", "energy", "workshop", "corridor"]:
		var rect := RoomAcoustics._rect(id)
		var size: Array = data["sizes"][id]
		assert_almost_eq(float(size[0]), rect.size.x, 0.01, "%s width (rerun tools/audio/reverb_fit.py)" % id)
		assert_almost_eq(float(size[1]), rect.size.y, 0.01, "%s depth (rerun tools/audio/reverb_fit.py)" % id)


func test_reverb_follows_the_rooms_physics() -> void:
	var rt := {}
	for id in ["radio", "archive", "energy", "workshop", "corridor"]:
		var p := RoomAcoustics.preset(id)
		assert_true(p.has("room_size") and p.has("wet"), id)
		rt[id] = float(p["rt60"])
	assert_gt(rt["corridor"], rt["radio"], "a long bare corridor rings longest")
	assert_lt(rt["archive"], rt["radio"], "shelves of paper deaden the archive")
	assert_gt(RoomAcoustics.preset("corridor")["room_size"], RoomAcoustics.preset("archive")["room_size"])


func test_the_bus_layout_starts_as_the_radio_room() -> void:
	var p := RoomAcoustics.preset("radio")
	for bus_name in RoomAcoustics.REVERB_BUSES:
		var bus := AudioServer.get_bus_index(bus_name)
		var found := false
		for i in AudioServer.get_bus_effect_count(bus):
			var reverb := AudioServer.get_bus_effect(bus, i) as AudioEffectReverb
			if reverb:
				found = true
				assert_almost_eq(reverb.room_size, float(p["room_size"]), 0.001, bus_name)
				assert_almost_eq(reverb.wet, float(p["wet"]), 0.001, bus_name)
		assert_true(found, "%s has its room reverb" % bus_name)
	for bus_name in ["SFX", "Ambience", "Radio", "Voice"]:
		var muffled := AudioServer.get_bus_index(bus_name + RoomAcoustics.MUFFLED)
		assert_gte(muffled, 0, bus_name + " has its muffled twin")
		assert_eq(AudioServer.get_bus_send(muffled), StringName(bus_name), "and it plays through the bus (its volume setting holds)")


func test_floors_under_the_feet() -> void:
	var tree := get_tree()
	assert_eq(RoomAcoustics.surface_at(Vector3(0, 0, -5), tree), "concrete")
	assert_eq(RoomAcoustics.surface_at(Vector3(3, 0, 0), tree), "wet", "the corridor's damp floor")
	assert_eq(RoomAcoustics.surface_at(Station.DOCK, tree), "metal", "the lift's deck")
	var puddle := Decal.new()
	puddle.size = Vector3(1.6, 0.3, 1.1)
	puddle.add_to_group("puddle")
	add_child_autofree(puddle)
	puddle.global_position = Vector3(-2.8, 0, 0.25)
	assert_eq(RoomAcoustics.surface_at(Vector3(-2.8, 0, 0.3), tree), "puddle")


func test_the_generator_holds_its_speed_and_bogs_on_a_load_step() -> void:
	var gen := GeneratorSound.new()
	gen.step(0.2, true, 0.016)
	for i in 300:
		gen.step(0.2, true, 0.016)
	var steady := gen.speed
	assert_almost_eq(steady, 1.0 - GeneratorSound.DROOP * 0.2, 0.002, "the governor's droop")
	gen.step(0.9, true, 0.016)
	assert_lt(gen.speed, steady - 0.04, "a big load switched on: it bogs")
	for i in 120:
		gen.step(0.9, true, 0.016)
	assert_almost_eq(gen.speed, 1.0 - GeneratorSound.DROOP * 0.9, 0.01, "pulled back within two seconds")
	assert_gt(gen.speed, 0.95, "the load is heard as labour, not as the pitch falling away")
	gen.step(0.0, true, 0.016)
	assert_gt(gen.speed, 1.0, "the breaker opens: it flares")
	for i in 600:
		gen.step(0.0, false, 0.016)
	assert_almost_eq(gen.spin, 0.0, 0.001, "switched off, it runs down")
	gen.free()


func test_a_foot_lands_once_per_step() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var skel := Skeleton3D.new()
	root.add_child(skel)
	skel.add_bone("LeftFoot")
	skel.set_bone_rest(0, Transform3D(Basis(), Vector3(0, 0.1, 0)))
	skel.reset_bone_poses()
	var feet := FootPlants.new(skel, root, ["LeftFoot"])
	assert_true(feet.valid())
	var landings := 0
	var dt := 1.0 / 60.0
	for frame in 120:   # two strides a second for two seconds: the foot lifts 15 cm and comes down
		var phase := fmod(frame * dt * 2.0, 1.0)
		var lift := maxf(0.0, sin(phase * TAU)) * 0.15
		skel.set_bone_pose_position(0, Vector3(0, 0.1 + lift, 0))
		landings += feet.update(dt).size()
	assert_eq(landings, 4, "one landing per stride, none while the foot rests")
