extends GutTest
## The flashlight as he looks around (R3/R4 reviews): held up in front looking ahead or up, lowered
## to his side looking down at his feet, the beam then out of its own lens, at the floor; never the
## other way round (the rule was once turned: up, it lowered and lit behind him).

var station: Station


func before_each() -> void:
	Sim.new_game()
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)
	station.player.light_on = true


func _look(pitch: float) -> void:
	station.player.head.rotation_degrees.x = pitch
	await wait_frames(40)


func test_looking_up_it_stays_up_and_lights_ahead() -> void:
	await _look(60.0)
	assert_false(station.player._looking_down)
	var fwd: Vector3 = -station.player.camera.global_basis.z
	var beam: Vector3 = -station.player.flashlight.global_basis.z
	assert_gt(fwd.dot(beam), 0.7, "the beam goes where he looks, not behind him")


func test_looking_down_it_is_lowered_and_lights_the_floor() -> void:
	await _look(-75.0)
	assert_true(station.player._looking_down)
	var beam: Vector3 = -station.player.flashlight.global_basis.z
	assert_lt(beam.y, -0.3, "out of the hanging lamp's lens, down at the floor")


func test_held_up_its_lens_faces_where_he_looks() -> void:
	await _look(0.0)
	await wait_frames(40)
	var lens: Vector3 = -station.player.body.lens().basis.z
	var fwd: Vector3 = -station.player.camera.global_basis.z
	assert_gt(lens.dot(fwd), 0.8, "the lens turned in the fist toward the view (R5: 78° off)")
