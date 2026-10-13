extends GutTest
## Playtest (a first night played cold): standing right in front of the radio with the crosshair on
## the shift notes, no prompt showed and E did nothing. The radio's collision was one box up to its
## panel's top, standing over the worktop the clipboard lies on. What lies on a console's worktop
## must answer the crosshair from where a player naturally stands, and the console must still
## stop the body.

## Where the eyes are at the radio (x, z). The first one is the playtest's; the last is as close as
## the body gets (stopped by the worktop), looking down at the paper.
const RADIO_SPOTS: Array[Vector2] = [Vector2(0.0, -7.04), Vector2(-0.38, -6.9), Vector2(0.3, -6.6),
		Vector2(-0.6, -7.1), Vector2(0.35, -7.15), Vector2(-0.38, -7.4)]
## Eye heights: standing still the head bone rides a little below Player.EYE_HEIGHT.
const EYE_HEIGHTS: Array[float] = [1.54, Player.EYE_HEIGHT]

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_physics_frames(3)


func _eyes() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spot in RADIO_SPOTS:
		for h in EYE_HEIGHTS:
			out.append(Vector3(spot.x, h, spot.y))
	return out


## What the player's crosshair finds looking from `eye` towards `at` (the hover ray, full reach).
func _hover(eye: Vector3, at: Vector3) -> Interactable:
	var to := eye + (at - eye).normalized() * Player.REACH
	return Player.hover_along(station.get_world_3d().direct_space_state, eye, to, [station.player.get_rid()])


## What the same ray meets first, for the failure message.
func _first_hit(eye: Vector3, at: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(eye, eye + (at - eye).normalized() * Player.REACH, Interactable.LAYER_INTERACT | 1)
	q.collide_with_areas = true
	q.exclude = [station.player.get_rid()]
	var hit := station.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "nothing"
	var node := hit["collider"] as Node
	return "%s (child of %s) at %s" % [node.get_class(), node.get_parent().name, hit["position"]]


func test_shift_notes_answer_the_crosshair_at_the_radio() -> void:
	var notes := station.consoles["shift_notes"] as DocumentProp
	assert_true(notes.interactable.enabled)
	# The middle of the sheet and points near its corners (the sheet is 0.2 × 0.27 m on the clipboard),
	# and the middle of its interactable (the playtest's ray).
	var targets: Array[Vector3] = [notes.interactable.global_position]
	for c: Vector2 in [Vector2.ZERO, Vector2(-0.07, -0.1), Vector2(0.07, -0.1), Vector2(-0.07, 0.1), Vector2(0.07, 0.1)]:
		targets.append(notes.to_global(Vector3(c.x, 0.017, 0.02 + c.y)))
	for eye in _eyes():
		for t in targets:
			assert_eq(_hover(eye, t), notes.interactable, "notes from %s aiming at %s: first hit %s" % [eye, t, _first_hit(eye, t)])


func test_radio_still_answers_on_its_screens() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	for eye in _eyes():
		for screen in radio.screens:
			var t := screen.global_position
			assert_eq(_hover(eye, t), radio.interactable, "radio from %s aiming at %s: first hit %s" % [eye, t, _first_hit(eye, t)])


func test_radio_still_stops_the_body() -> void:
	var radio := station.consoles["radio"] as RadioConsole
	var space := station.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()   # the player's
	capsule.radius = 0.3
	capsule.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.exclude = [station.player.get_rid()]
	# Console-local spots in front of the worktop (its edge is at z 0.44): pressing into it, then clear of it.
	for x in [-0.45, 0.0, 0.45]:
		q.transform = Transform3D(Basis(), radio.to_global(Vector3(x, 0.885, 0.62)))
		var hits := space.intersect_shape(q)
		var radio_hit := hits.any(func(h: Dictionary) -> bool: return (h["collider"] as Node).get_parent() == radio)
		assert_true(radio_hit, "a body pressing into the radio's worktop at x %.2f is stopped" % x)
		q.transform = Transform3D(Basis(), radio.to_global(Vector3(x, 0.885, 0.8)))
		hits = space.intersect_shape(q)
		radio_hit = hits.any(func(h: Dictionary) -> bool: return (h["collider"] as Node).get_parent() == radio)
		assert_false(radio_hit, "a body standing clear of the worktop at x %.2f is free" % x)
