extends GutTest
## Visual QA as a test (playtest 1: a lamp hung through a ceiling beam). Fixtures, pipes and
## consoles must not clip through beams, columns, door frames or walls.

func test_nothing_clips_through_structure() -> void:
	Sim.new_game()
	var station: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(2)
	var problems := station.qa_overlaps()
	for p in problems:
		gut.p("clip: " + p)
	assert_eq(problems.size(), 0, "overlapping meshes (see log)")
