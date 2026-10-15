extends GutTest
## Hellem's hands (Allan, 15/10: "os personagens estão segurando as coisas com a mão ao contrário"):
## her model comes from Meshy with its hands closed as fists round a handle, so nothing is cut or
## curled at run time; what she holds goes through the fist, and the mug stands off its palm side.

var station: Station


func before_each() -> void:
	Sim.new_game("m02")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func _hellem() -> MaraActor:
	return station.get_node("Hellem") as MaraActor


func test_her_fists_are_modelled_not_cut() -> void:
	var sk := _hellem()._skel
	assert_not_null(sk, "her skeleton")
	for side in ["Right", "Left"]:
		assert_eq(sk.find_bone(side + "Fingers1"), -1, "%s: no finger bones added at run time" % side)


func test_the_mug_stands_off_her_fist_while_she_drinks() -> void:
	for pose in ["sit:y/Sit_and_Drink@1.5", "stand:y/Stand_and_Drink@1.0"]:
		var m := _hellem()
		m.dev_pose(pose)
		await wait_seconds(0.4)
		var side: String = MaraActor.DRINKS[pose.get_slice(":", 1).get_slice("@", 0)]["hand"]
		var sk := m._skel
		var wrist := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
		var away := wrist.distance_to(m._mug.global_position)
		assert_true(m._mug.visible, "%s: the mug in her hand" % pose)
		assert_between(away, 0.08, 0.22, "%s: the mug beside her fist, not in it or far off (%.3f m)" % [pose, away])


func test_the_flashlight_goes_through_her_fist() -> void:
	var m := _hellem()
	m.dev_pose("stand:" + MaraActor.LAMP_SEARCH + "@2.0")
	await wait_seconds(0.4)
	var sk := m._skel
	var wrist := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	var lamp := m._lamp.get_child(0) as Node3D
	assert_true(m._lamp.visible, "the flashlight in her hand")
	assert_lt(wrist.distance_to(lamp.global_position), 0.25, "held at the fist, not floating off it")
