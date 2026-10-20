extends Node
## Tracks whether the player last used keyboard/mouse or a controller and formats action hints.

signal device_changed(gamepad: bool)

var gamepad: bool = false

const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_BACK: "Back",
}


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4)
	var kbm := event is InputEventKey or event is InputEventMouseButton
	if (pad and not gamepad) or (kbm and gamepad):
		gamepad = pad
		device_changed.emit(gamepad)


## "[E]" or "(A)" for the first binding of `action` on the active device.
func verb(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if gamepad and e is InputEventJoypadButton:
			return "(%s)" % PAD_NAMES.get(e.button_index, str(e.button_index))
		if not gamepad and e is InputEventKey:
			return "[%s]" % OS.get_keycode_string(e.physical_keycode)
	return ""


## The four walking/driving keys ("W A S D"), or the left stick on a controller.
func move() -> String:
	if gamepad:
		return tr("input.left_stick")
	var keys: PackedStringArray = []
	for action in ["move_forward", "move_left", "move_back", "move_right"]:
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				keys.append(OS.get_keycode_string(e.physical_keycode))
				break
	return " ".join(keys)


## Replaces {action} tokens in a text with the active device's binding ("[E]", "(A)"), and {move}
## with the movement keys or the stick.
func format(text: String) -> String:
	if text.contains("{move}"):
		text = text.replace("{move}", move())
	for action in ["interact", "focus_exit", "wait_time", "sprint", "flashlight", "pause", "robot_repeater", "robot_light", "robot_return", "walkie"]:
		text = text.replace("{%s}" % action, verb(action))
	return text
