extends GutTest
## Scrolling lists on in-world screens with the mouse wheel (Allan: "panels that need scrolling
## don't work with the mouse at all").

var station: Station


func before_each() -> void:
	Sim.new_game("m01")
	station = load("res://scenes/station/station.tscn").instantiate()
	add_child_autofree(station)
	await wait_frames(3)


func _wheel(screen: ScreenSurface, at: Vector2, down: bool) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = pressed
		e.factor = 1.0
		e.position = at
		e.global_position = at
		screen.viewport.push_input(e, true)


func test_wheel_scrolls_the_power_list() -> void:
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	await wait_frames(2)
	var scroll := power.screens[0].viewport.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var before := scroll.scroll_vertical
	var over_row := scroll.global_position + Vector2(200, 60)
	for i in 4:
		_wheel(power.screens[0], over_row, true)
		await wait_frames(1)
	assert_gt(scroll.scroll_vertical, before, "the wheel over a row scrolls the list")


## The same list through the player's pointer path, with a MacBook two-finger scroll.
func test_trackpad_pan_scrolls_the_power_list() -> void:
	var power := station.consoles["power"] as PowerConsole
	power._refresh(0.1)
	await wait_frames(2)
	var screen := power.screens[0]
	var scroll := screen.viewport.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var before := scroll.scroll_vertical
	var at := screen.to_world_pos(scroll.global_position + Vector2(200, 60))
	for i in 6:
		var pan := InputEventPanGesture.new()
		pan.delta = Vector2(0, 2.0)
		screen.push_pointer(pan, at)
		await wait_frames(1)
	assert_gt(scroll.scroll_vertical, before, "a two-finger scroll moves the list")
