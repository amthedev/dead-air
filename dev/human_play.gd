extends SceneTree
## Plays the game the way a person does, one batch of actions at a time, driven from outside (a
## Claude session looking at each screenshot and deciding). Every input goes through the same path a
## player's does (Input.parse_input_event / action presses): walking at walking speed, turning the
## mouse at a hand's speed, clicking where the eye is, typing letter by letter. Between batches the
## game stands still (the main loop waits), so the thinking takes no game time; with the Movie Maker
## every frame played is recorded.
##
##   $GODOT --path <project> --write-movie <out>.avi --fixed-fps 30 --resolution 1280x720 --script res://dev/human_play.gd
##
## No user arguments on purpose: the game then behaves as for a player (chapter cards and all).
## The folder is res://dev/out/play/: write cmd_<n>.txt (one action per line), wait for
## done_<n>.json + step_<n>.png. Actions:
##   wait S                 let S seconds of the game run
##   walk S [keys]          hold movement (w, a, s, d, combos like "wa") for S seconds (default w)
##   run S                  sprint forward S seconds
##   turn DX [DY]           turn the view by degrees (right +, up +), at a hand's speed
##   face X Z               turn towards a point on the floor
##   goto X Z               walk to a point on the floor, steering like a person
##   key K [S]              press a key (e, q, f, t, esc, enter, tab, f5, f9, space, left, right, up, down, backspace, letters), held S s
##   hold ACTION S          hold an input action (e.g. wait_time) S seconds
##   move X Y               move the mouse to a screen point (1280x720 frame)
##   click X Y [right]      move there and click
##   drag X1 Y1 X2 Y2       press, move, release
##   scroll X Y N           mouse wheel at a point (N>0 down)
##   click_text TEXT        click the 2D control whose text contains TEXT
##   type TEXT              type letters
##   shot NAME              save a screenshot now

const DIR := "res://dev/out/play/"
const TURN_SPEED := 160.0     # degrees per second, a relaxed mouse hand
const MOUSE_SPEED := 1400.0   # pixels per second across the screen

var _queue: Array[String] = []
var _cur: Dictionary = {}
var _batch: int = 0
var _frame: int = 0
var _lines: Array = []        # what was said (subtitle keys), newest last
var _notes: Array = []
var _mouse := Vector2(640, 360)
var _setup_left: int = 10


func _initialize() -> void:
	Engine.set_meta("human_play", true)   # another window taking focus must not pause the night (PauseMenu.dev_run)
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("cmd_") or f.begins_with("done_"):
			DirAccess.remove_absolute(DIR + f)
	change_scene_to_file("res://scenes/main_menu.tscn")


## What is said and what happens, from the Simulation's own signals (the autoload exists only once
## the tree runs).
func _hook() -> void:
	var sim := root.get_node_or_null("Sim")
	if sim == null or sim.line.is_connected(_on_line):
		return
	sim.line.connect(_on_line)
	sim.event_emitted.connect(func(e: String) -> void:
		_notes.append({"f": _frame, "event": e})
		_notes = _notes.slice(-12))


func _on_line(key: String, heard: bool) -> void:
	var text := tr(key)
	_lines.append({"f": _frame, "key": key, "heard": heard, "text": text})
	_lines = _lines.slice(-12)


func _process(delta: float) -> bool:
	_frame += 1
	_hook()
	if _setup_left > 0:
		_setup_left -= 1
		root.always_on_top = true   # macOS stops drawing a covered window
		return false
	if _cur.is_empty():
		if _queue.is_empty():
			if _batch > 0:
				_report()
			_wait_for_batch()
		_start(_queue.pop_front())
	_step(delta)
	return false


# ---------------------------------------------------------------- batches

func _wait_for_batch() -> void:
	_batch += 1
	var path := ProjectSettings.globalize_path(DIR + "cmd_%d.txt" % _batch)
	while not FileAccess.file_exists(path):
		OS.delay_msec(120)
		DisplayServer.process_events()   # keeps the window alive (no beach ball) while it waits
	OS.delay_msec(60)   # the writer may still be finishing the file
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var l := line.strip_edges()
		if l != "" and not l.begins_with("#"):
			_queue.append(l)
	if _queue.is_empty():
		_queue.append("wait 0")


func _report() -> void:
	var img := root.get_texture().get_image()
	img.save_png(DIR + "step_%d.png" % _batch)
	var state := _state()
	var f := FileAccess.open(DIR + "done_%d.json" % _batch, FileAccess.WRITE)
	f.store_string(JSON.stringify(state, "\t"))
	f.close()


func _state() -> Dictionary:
	var s := {"batch": _batch, "frame": _frame, "seconds": snappedf(_frame / 30.0, 0.1),
		"scene": current_scene.scene_file_path if current_scene else "", "paused": paused,
		"mouse_mode": Input.mouse_mode, "lines": _lines, "events": _notes}
	var sim_node := root.get_node_or_null("/root/Sim")
	if sim_node and sim_node.get("sim"):
		var sim: Object = sim_node.get("sim")
		s["mission"] = sim.mission_id
		var ts := int(sim.clock.time_s)
		s["clock"] = "%02d:%02d:%02d" % [ts / 3600, ts % 3600 / 60, ts % 60]
		s["ended"] = sim.ended
		s["outcome"] = sim.outcome
		s["signals"] = sim.signals.discovered_ids()
		s["trust"] = sim.world.trust if "trust" in sim.world else null
		# The robot's own numbers (its telemetry drowns in the feed's noise when the link is weak).
		s["robot_battery"] = snappedf(float(sim.robot.battery), 0.1)
		if not sim.knet.is_empty():
			s["k_signal"] = snappedf(sim.k_signal(), 0.01)
			s["repeaters"] = sim.repeaters.size()
	var station: Node = current_scene if current_scene and current_scene.get("player") else null
	if station:
		var p: Node3D = station.get("player")
		s["player"] = {"pos": [snappedf(p.global_position.x, 0.01), snappedf(p.global_position.y, 0.01), snappedf(p.global_position.z, 0.01)],
			"yaw": snappedf(rad_to_deg(p.rotation.y), 0.1), "pitch": snappedf(rad_to_deg(float(p.get("_pitch"))), 0.1),
			"console": str(p.get("console").name) if p.get("console") else "", "prompt": (p.get("_prompt") as Label).text}
		s["objective"] = station.get("hint").current() if station.get("hint") else ""
		var robot: Node3D = station.get("robot") as Node3D if "robot" in station else null
		if robot:   # where the robot is, in the tunnel's own coordinates (its feed alone is hard to read)
			var rp := robot.global_position - Vector3(8.4, -4.0, 7.8)
			s["robot"] = {"tunnel_pos": [snappedf(rp.x, 0.01), snappedf(rp.z, 0.01)], "yaw": snappedf(rad_to_deg(robot.global_rotation.y), 0.1)}
	return s


# ---------------------------------------------------------------- actions

func _start(line: String) -> void:
	var parts := line.split(" ", false)
	var verb := parts[0].to_lower()
	var args := parts.slice(1)
	_cur = {"verb": verb, "args": args, "t": 0.0, "line": line}
	match verb:
		"walk", "run":
			var keys := str(args[1]) if args.size() > 1 else "w"
			var acts: Array[String] = []
			for c in keys:
				acts.append({"w": "move_forward", "s": "move_back", "a": "move_left", "d": "move_right"}.get(c, "move_forward"))
			if verb == "run":
				acts = ["move_forward", "sprint"]
			_cur["actions"] = acts
			for a in acts:
				Input.action_press(a)
		"turn":
			_cur["left"] = Vector2(float(args[0]), float(args[1]) if args.size() > 1 else 0.0)
		"hold":
			_action(str(args[0]), true)
		"key":
			_key(str(args[0]), true)
		"click", "move":
			_cur["to"] = Vector2(float(args[0]), float(args[1]))
		"drag":
			_cur["from"] = Vector2(float(args[0]), float(args[1]))
			_cur["to"] = Vector2(float(args[2]), float(args[3]))
			_cur["phase"] = 0
		"click_text":
			var target := _find_text(line.substr(line.find(" ") + 1))
			if target == Vector2(-1, -1):
				_cur["error"] = "text not found"
			_cur["to"] = target
		"type":
			_cur["text"] = line.substr(line.find(" ") + 1)
		"scroll":
			_cur["to"] = Vector2(float(args[0]), float(args[1]))
		"shot":
			root.get_texture().get_image().save_png(DIR + "shot_%s.png" % str(args[0]))


func _step(delta: float) -> void:
	var verb: String = _cur["verb"]
	var args: Array = _cur["args"]
	_cur["t"] = float(_cur["t"]) + delta
	var t: float = _cur["t"]
	match verb:
		"wait":
			if t >= float(args[0]):
				_done()
		"walk", "run":
			if t >= float(args[0]):
				for a in _cur["actions"]:
					Input.action_release(a)
				_done()
		"turn":
			var left: Vector2 = _cur["left"]
			var step := TURN_SPEED * delta
			var d := Vector2(clampf(left.x, -step, step), clampf(left.y, -step, step))
			_look(d)
			_cur["left"] = left - d
			if (_cur["left"] as Vector2).length() < 0.01:
				_done()
		"face":
			if _steer(Vector2(float(args[0]), float(args[1])), delta, false) or t > 6.0:
				_done()
		"goto":
			var target := Vector2(float(args[0]), float(args[1]))
			var arrived := _steer(target, delta, true)
			if arrived or t > 40.0:
				Input.action_release("move_forward")
				if not arrived:
					_cur["error"] = "did not arrive (blocked?)"
				_done()
		"hold":
			if t >= float(args[1]):
				_action(str(args[0]), false)
				_done()
		"key":
			if t >= (float(args[1]) if args.size() > 1 else 0.08):
				_key(str(args[0]), false)
				_done()
		"move", "click", "click_text":
			if _cur.has("error"):
				_done()
				return
			var phase := int(_cur.get("phase", 0))
			var which := MOUSE_BUTTON_RIGHT if args.has("right") else MOUSE_BUTTON_LEFT
			if phase == 0 and _glide(_cur["to"], delta):
				if verb == "move":
					_done()
					return
				# The screens read the real cursor (Viewport.get_mouse_position): put it there for the
				# click (macOS takes a moment to report a warped cursor), press and hold like a finger,
				# then give the cursor back to whoever owns this Mac.
				_borrow_cursor()
				_cur["phase"] = 1
				_cur["at"] = t
			elif phase == 1 and t - float(_cur["at"]) > 0.1:
				_glide(_cur["to"], delta)   # a motion at the spot, so what is under it lights up
				_button(which, true)
				_cur["phase"] = 2
				_cur["at"] = t
			elif phase == 2 and t - float(_cur["at"]) > 0.1:
				_button(which, false)
				_cur["phase"] = 3
				_cur["at"] = t
			elif phase == 3 and t - float(_cur["at"]) > 0.1:
				_return_cursor()
				_done()
		"drag":
			var phase := int(_cur["phase"])
			if phase == 0 and _glide(_cur["from"], delta):
				_borrow_cursor()
				_button(MOUSE_BUTTON_LEFT, true)
				_cur["phase"] = 1
			elif phase == 1:
				var arrived := _glide(_cur["to"], delta * 0.6)
				root.warp_mouse(_mouse)
				if arrived:
					_button(MOUSE_BUTTON_LEFT, false)
					_cur["phase"] = 2
			elif phase == 2:
				_cur["phase"] = 3
			elif phase == 3:
				_return_cursor()
				_done()
		"type":
			var text: String = _cur["text"]
			var i := int(t / 0.12)
			var typed := int(_cur.get("typed", 0))
			while typed < mini(i, text.length()):
				_char(text[typed])
				typed += 1
			_cur["typed"] = typed
			if typed >= text.length():
				_done()
		"scroll":
			# Like a click, the screens find what is under the wheel from the real cursor: borrow it
			# (playtest 03, night 3: the radio's argument list never scrolled).
			var phase := int(_cur.get("phase", 0))
			if phase == 0 and _glide(_cur["to"], delta):
				_borrow_cursor()
				_cur["phase"] = 1
				_cur["at"] = t
			elif phase == 1 and t - float(_cur["at"]) > 0.1:
				_glide(_cur["to"], delta)
				var n := int(args[2])
				for k in absi(n):
					_button(MOUSE_BUTTON_WHEEL_DOWN if n > 0 else MOUSE_BUTTON_WHEEL_UP, true)
					_button(MOUSE_BUTTON_WHEEL_DOWN if n > 0 else MOUSE_BUTTON_WHEEL_UP, false)
				_cur["phase"] = 2
				_cur["at"] = t
			elif phase == 2 and t - float(_cur["at"]) > 0.1:
				_return_cursor()
				_done()
		_:
			_done()


func _done() -> void:
	if _cur.has("error"):
		_notes.append({"f": _frame, "error": "%s: %s" % [_cur["line"], _cur["error"]]})
	_cur = {}


# ---------------------------------------------------------------- the hand

func _look(deg: Vector2) -> void:
	var sens := float(root.get_node("/root/Settings").get_value("controls/mouse_sensitivity"))
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(deg_to_rad(deg.x), -deg_to_rad(deg.y)) / sens
	e.position = _mouse
	Input.parse_input_event(e)


## Turns (and walks, if asked) towards a floor point; true when there.
func _steer(target: Vector2, delta: float, walking: bool) -> bool:
	var p: Node3D = current_scene.get("player") if current_scene else null
	if p == null:
		return true
	var here := Vector2(p.global_position.x, p.global_position.z)
	var to := target - here
	if walking and to.length() < 0.35:
		return true
	var forward := -p.global_transform.basis.z
	var err := rad_to_deg(Vector2(forward.x, forward.z).angle_to(to))
	var step := TURN_SPEED * delta
	_look(Vector2(clampf(err, -step, step), 0.0))
	if not walking:
		return absf(err) < 1.5
	if absf(err) < 35.0:
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")
	return false


func _glide(to: Vector2, delta: float) -> bool:
	var d := to - _mouse
	var step := MOUSE_SPEED * delta
	var next := _mouse + d.limit_length(step)
	var e := InputEventMouseMotion.new()
	e.position = next
	e.global_position = next   # (no relative: a pointer gliding over screens must not turn the head)
	_mouse = next
	Input.parse_input_event(e)
	return _mouse.distance_to(to) < 0.5


var _owner_cursor := Vector2i(-1, -1)


func _borrow_cursor() -> void:
	_owner_cursor = DisplayServer.mouse_get_position()
	root.warp_mouse(_mouse)


func _return_cursor() -> void:
	if _owner_cursor.x >= 0:
		DisplayServer.warp_mouse(_owner_cursor - DisplayServer.window_get_position())
		_owner_cursor = Vector2i(-1, -1)


## An input action as an event too (consoles read wait_time and the like in _input, which
## Input.action_press alone never reaches: playtest 03, holding wait_time did nothing).
func _action(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)


func _button(index: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = _mouse
	e.global_position = _mouse
	Input.parse_input_event(e)


const KEYS := {"e": KEY_E, "q": KEY_Q, "f": KEY_F, "t": KEY_T, "g": KEY_G, "l": KEY_L, "r": KEY_R, "esc": KEY_ESCAPE,
	"enter": KEY_ENTER, "tab": KEY_TAB, "f5": KEY_F5, "f9": KEY_F9, "space": KEY_SPACE, "left": KEY_LEFT,
	"right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "backspace": KEY_BACKSPACE, "shift": KEY_SHIFT}


func _key(name: String, pressed: bool) -> void:
	var e := InputEventKey.new()
	var code: Key = KEYS.get(name.to_lower(), OS.find_keycode_from_string(name.to_upper()))
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _char(c: String) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.unicode = c.unicode_at(0)
		e.keycode = OS.find_keycode_from_string(c.to_upper()) if c != " " else KEY_SPACE
		e.pressed = pressed
		Input.parse_input_event(e)


## Where on screen a visible 2D control showing this text is (its centre), or (-1, -1).
func _find_text(text: String) -> Vector2:
	var want := text.to_lower()
	var best := Vector2(-1, -1)
	for c in root.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if not ctrl.is_visible_in_tree() or ctrl.get_viewport() != root:
			continue
		var shown := ""
		if ctrl is Button:
			shown = (ctrl as Button).text
		elif ctrl is Label:
			shown = (ctrl as Label).text
		elif ctrl is LineEdit:
			shown = (ctrl as LineEdit).placeholder_text + (ctrl as LineEdit).text
		if shown.to_lower().contains(want):
			var r := ctrl.get_global_rect()
			best = r.get_center()
			if ctrl is Button:
				return best   # a button beats a label with the same words
	return best
