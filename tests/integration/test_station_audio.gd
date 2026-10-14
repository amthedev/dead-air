extends GutTest
## The station's sound in place (docs/PONTOS_CEGOS.md §2): rooms change the reverb, walls muffle,
## the generator runs on its own loops, the lift's motor stops with the lift, and steps land with
## the feet.

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func after_each() -> void:
	Sim.stop()


func _acoustics() -> RoomAcoustics:
	return station.find_children("*", "RoomAcoustics", false, false)[0] as RoomAcoustics


func _reverb() -> AudioEffectReverb:
	var bus := AudioServer.get_bus_index("SFX")
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
			return AudioServer.get_bus_effect(bus, i)
	return null


func test_walking_into_the_corridor_changes_the_reverb() -> void:
	assert_eq(_acoustics().room, "radio")
	station.player.global_position = Vector3(5, 0, 0)
	await wait_seconds(1.5)
	assert_eq(_acoustics().room, "corridor")
	assert_almost_eq(_reverb().room_size, float(RoomAcoustics.preset("corridor")["room_size"]), 0.01,
		"the corridor's long tail, slid in through the doorway")


func test_a_sound_behind_a_wall_is_muffled_and_one_in_sight_is_not() -> void:
	var placed: Array[AudioStreamPlayer3D] = []
	AudioDirector.placed.connect(func(p: AudioStreamPlayer3D) -> void: placed.append(p))
	AudioDirector.play_at("relay", Vector3(-7.5, 1.0, 4.0), station)    # in the energy room
	AudioDirector.play_at("relay", Vector3(1.0, 1.0, -4.0), station)    # here, in the radio room
	assert_eq(placed.size(), 2)
	assert_eq(placed[0].bus, &"SFX Muffled", "two walls away: low-passed and quieter")
	assert_eq(placed[1].bus, &"SFX", "in sight: clear")


func test_the_generator_is_heard_through_its_door_not_its_wall() -> void:
	var gen := station._hum
	await wait_seconds(0.3)
	assert_eq(gen.light.bus, &"Ambience Muffled", "from the radio room")
	station.player.global_position = Vector3(-7.0, 0, 4.0)   # inside the energy room
	await wait_seconds(0.3)
	assert_eq(gen.light.bus, &"Ambience", "in the room with it")
	assert_eq(gen.loaded.bus, &"Ambience")


func test_the_generator_runs_down_when_switched_off() -> void:
	var gen := station._hum
	Sim.sim.power.generator_on = false
	await wait_seconds(1.0)
	assert_lt(gen.spin, 0.8, "winding down")
	assert_lt(gen.light.pitch_scale, 0.95)


func test_one_shots_never_outlive_their_sound() -> void:
	var before := AudioDirector.get_child_count()
	AudioDirector.play_sfx("hum", -80.0, 4.0)   # a loop played as a one-shot: one pass, then gone
	assert_eq(AudioDirector.get_child_count(), before + 1)
	await wait_seconds(AudioDirector.stream("hum").get_length() / 4.0 + 0.3)
	assert_eq(AudioDirector.get_child_count(), before, "the looping stream did not play forever")


func test_steps_land_with_the_feet() -> void:
	var steps: Array[String] = []
	var watch := func(node: Node) -> void:
		var p := node as AudioStreamPlayer
		if p and p.stream and p.stream.resource_path.get_file().begins_with("step_"):
			steps.append(p.stream.resource_path.get_file())
	get_tree().node_added.connect(watch)
	station.player.global_position = Vector3(-9.0, 0, 0)   # down the corridor, clear of its puddles
	station.player.rotation.y = -PI / 2.0                   # facing +x
	await wait_seconds(0.5)
	steps.clear()
	Input.action_press("move_forward")
	await wait_seconds(2.0)
	Input.action_release("move_forward")
	get_tree().node_added.disconnect(watch)
	assert_between(steps.size(), 3, 8, "a brisk walk lands about two steps a second")
	for s in steps:
		assert_true(s.begins_with("step_wet"), "the corridor's damp concrete: %s" % s)
