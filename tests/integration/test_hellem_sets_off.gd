extends GutTest
## Hellem sets off wherever she is sent (R5 review: from home a path began with the spot she stood
## on, its zero-length first leg read as a big turn, and she spun on the spot for good).

var station: Station


func before_each() -> void:
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func test_from_home_she_walks_off_to_every_spot() -> void:
	var mara: MaraActor = station._mara
	assert_not_null(mara)
	for to in ["panel", "archive", "cameras", "cabinet", "vestibule"]:
		mara._path = PackedVector3Array()
		mara._going = ""
		mara._at = "home"
		mara._gait = 0.0
		mara._turn_first = false
		mara.global_position = MaraActor.SPOTS["home"]["pos"]
		var from := mara.global_position
		mara._going = to
		mara._start_walk(to)
		await wait_seconds(2.5)
		assert_gt(mara.global_position.distance_to(from), 0.4, "on her way to %s within 2.5 s" % to)
