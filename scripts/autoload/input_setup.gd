class_name InputSetup
extends RefCounted
## Default bindings for every action (keyboard/mouse and controller). Registered in code so the
## list lives in one readable place; Settings saves and restores the player's remaps on top.

const DEADZONE := 0.2

## action -> [keys..., {"mouse": button}, {"joy_button": n}, {"joy_axis": axis, "dir": ±1}]
const DEFAULTS := {
	"move_forward": [KEY_W, KEY_UP, {"joy_axis": JOY_AXIS_LEFT_Y, "dir": -1}],
	"move_back": [KEY_S, KEY_DOWN, {"joy_axis": JOY_AXIS_LEFT_Y, "dir": 1}],
	"move_left": [KEY_A, KEY_LEFT, {"joy_axis": JOY_AXIS_LEFT_X, "dir": -1}],
	"move_right": [KEY_D, KEY_RIGHT, {"joy_axis": JOY_AXIS_LEFT_X, "dir": 1}],
	"look_left": [{"joy_axis": JOY_AXIS_RIGHT_X, "dir": -1}],
	"look_right": [{"joy_axis": JOY_AXIS_RIGHT_X, "dir": 1}],
	"look_up": [{"joy_axis": JOY_AXIS_RIGHT_Y, "dir": -1}],
	"look_down": [{"joy_axis": JOY_AXIS_RIGHT_Y, "dir": 1}],
	"sprint": [KEY_SHIFT, {"joy_button": JOY_BUTTON_LEFT_STICK}],
	"interact": [KEY_E, {"mouse": MOUSE_BUTTON_LEFT}, {"joy_button": JOY_BUTTON_A}],
	"focus_exit": [KEY_Q, KEY_TAB, {"mouse": MOUSE_BUTTON_RIGHT}, {"joy_button": JOY_BUTTON_B}],
	"flashlight": [KEY_F, {"joy_button": JOY_BUTTON_Y}],
	"wait_time": [KEY_T, {"joy_button": JOY_BUTTON_X}],
	"robot_light": [KEY_L, {"joy_button": JOY_BUTTON_RIGHT_SHOULDER}],
	"robot_return": [KEY_R, {"joy_button": JOY_BUTTON_LEFT_SHOULDER}],
	"walkie": [KEY_V, {"joy_button": JOY_BUTTON_BACK}],   # (not the d-pad: it moves through the menus)   # the portable radio: ask Hellem from anywhere
	"robot_repeater": [KEY_G, {"joy_button": JOY_BUTTON_DPAD_DOWN}],
	"pause": [KEY_ESCAPE, {"joy_button": JOY_BUTTON_START}],
	"quick_save": [KEY_F5],
	"quick_load": [KEY_F9],
}


static func register_defaults() -> void:
	for action in DEFAULTS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, DEADZONE)
		for spec in DEFAULTS[action]:
			InputMap.action_add_event(action, make_event(spec))


static func make_event(spec: Variant) -> InputEvent:
	if spec is int:
		var key := InputEventKey.new()
		key.physical_keycode = spec
		return key
	var d := spec as Dictionary
	if d.has("mouse"):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = d["mouse"]
		return mouse
	if d.has("joy_button"):
		var button := InputEventJoypadButton.new()
		button.button_index = d["joy_button"]
		button.device = -1
		return button
	var axis := InputEventJoypadMotion.new()
	axis.axis = d["joy_axis"]
	axis.axis_value = float(d["dir"])
	axis.device = -1
	return axis
