extends GutTest
## Anomalies (data/anomalies.json): the station is not quite as it was, night by night.

var station: Station


func _load(mission: String) -> void:
	Sim.new_game(mission)
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(4)


func test_night_three_is_as_it_always_was() -> void:
	await _load("m01")
	assert_null(station.get_node_or_null("AnomalyNote"))
	assert_almost_eq((station.get_node("RadioChair") as Node3D).rotation_degrees.y, 172.0, 0.5)


func test_on_night_six_the_chair_is_turned_and_a_note_is_on_the_desk() -> void:
	await _load("m04")
	assert_almost_ne((station.get_node("RadioChair") as Node3D).rotation_degrees.y, 172.0, 5.0)
	assert_not_null(station.get_node_or_null("AnomalyNote"), "a note in his own hand")


func test_on_night_five_a_clock_stopped_at_23_47() -> void:
	await _load("m03")
	assert_eq(float(station._clocks[0].get("stopped", -1.0)), float(MissionClock.parse("23:47")))


func test_the_knocks_come_three_times_and_the_room_goes_quiet() -> void:
	await _load("m02")
	var a := station.find_children("*", "Anomalies", false, false)[0] as Anomalies
	var bus := AudioServer.get_bus_index("Ambience")
	var before := AudioServer.get_bus_volume_db(bus)
	a._t = 1000.0
	a._process(0.0)
	assert_eq(a._knocks.size(), 3, "behind one wall, the other, then in the room")
	await wait_seconds(1.8)
	assert_lt(AudioServer.get_bus_volume_db(bus), before - 20.0, "the room goes quiet first")
	AudioServer.set_bus_volume_db(bus, before)
