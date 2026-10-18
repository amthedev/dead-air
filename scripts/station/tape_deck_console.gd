class_name TapeDeckConsole
extends Console
## Archive tape deck (MISSION_01 §4/§5). Needs the "tape_deck" load. Two reels:
##  • CAM-01 D1 23:40 (damaged): hold the tracking in the clean band to recover it, then watch
##    the Silence hit the bridge. Recovery costs 6 game minutes (Sim intent "tape.play").
##  • TX RK-7 / D4: a transmission in the operator's own voice. Costs 4 game minutes.
## The persistent world: a tape found on a night stays on the archive's shelf for the nights after
## it (flag "tapes.shelf", written by Station.world_record), listed under tonight's and played as it
## was (no new evidence); a tape never found does not appear.

const MODEL := preload("res://assets/models/station/tape_deck.glb")
const RECOVER_HOLD := 2.5
const PLAYBACK_SECONDS := 20.0

var _reels: Array[MeshInstance3D] = []
var _list: VBoxContainer
var _player_view: Control
var _rec_viewport: SubViewport
var _rec_set: BridgeEast
var _yard_set: RailYard
var _tracking_buttons: Array[Button] = []
var _tracking_label: Label
var _tracking_bar: ProgressBar
var _status: Label
var _transcript: Label
var _noise: ColorRect
var _mode: String = "list"      # list | tracking | playing | tx
var _tracking: float = 0.2
var _target: float = 0.67
var _tx_tape: String = "tx_d4"
var _hold: float = 0.0
var _play_t: float = 0.0
var _tape_audio: AudioStreamPlayer3D
var _reel_speed: float = 0.0   # rad/s the reels turn at (they take time to get going and to stop)
## The transport: the tape's speed past the heads (m/s), a motor with the reels' weight on it. It
## sets off SPIN_DELAY after the transport's thunk (the pinch roller closes, then the capstan pulls)
## and brakes to a stop; each reel turns at that speed over its own radius, which changes as the
## tape goes from the left reel to the right.
const TAPE_PLAY := 0.15        # m/s past the heads, played
const TAPE_TRACK := 0.06       # and while searching for tracking
const SPIN_DELAY := 0.4
const HUB_R := 0.03            # the reels' hubs and full packs (m)
const PACK_R := 0.1
var _transport := Motion.Drive.new(0.2, 0.45, 0.3)
var _running: bool = false
var _spin_wait: float = 0.0
var _tape_voice: AudioStreamPlayer3D   # the dub of a transcribed tape (VoiceLines), from the deck
var _signature: String = ""
var _skip_hint: Label


func _build() -> void:
	power_load = "tape_deck"
	instance_model(MODEL)
	add_blocker(Vector3(0.75, 1.2, 0.75), Vector3(0, 0.6, 0))
	var b := StationBuilder
	var reel_mat := b.paint(Color(0.55, 0.56, 0.55), 0.35, 0.8)
	for x in [-0.17, 0.17]:
		var reel := b.cylinder(self, 0.11, 0.015, Vector3(x, 1.22, -0.05), Vector3.ZERO, reel_mat)
		b.box(reel, Vector3(0.2, 0.017, 0.03), Vector3.ZERO, b.paint(Color(0.2, 0.2, 0.2), 0.5, 0.6))
		_reels.append(reel)
	# Playback monitor on a small cabinet to the right.
	# Playback monitor on a workshop trolley (both CC0, Poly Haven).
	var cart := Kit.scene("tool_cart").instantiate() as Node3D
	add_child(cart)
	align_model(cart, -0.4, 0.0)
	cart.position.x += 1.15
	var screen := add_tv(Vector3(1.0, 0.96, -0.2))
	add_reading_zoom(screen, 20.0)   # its status line and hint read ~13 px from the focus view
	add_blocker(Vector3(1.27, 1.4, 0.75), Vector3(1.15, 0.7, -0.03))
	add_interactable("console.tapes", Vector3(1.6, 0.6, 0.4), Vector3(0.5, 1.1, 0.35))
	# Square on the playback monitor's measured glass (it sat off to the right of the view).
	focus.transform = Transform3D(Basis(), screen.position + Vector3(0, 0.05, 0.44)).looking_at(screen.position, Vector3.UP)
	_tape_audio = AudioDirector.loop_3d("tape", self, "SFX", -80.0)
	_tape_audio.position = Vector3(0, 1.2, 0)
	_tape_voice = AudioStreamPlayer3D.new()
	_tape_voice.bus = "Tape"   # (a voice off tape: band-limited, a little saturated, then the Voice level)
	_tape_voice.position = _tape_audio.position
	add_child(_tape_voice)
	_build_ui()


func _build_ui() -> void:
	var root := UiTheme.screen_root(screens[0].viewport)
	root.add_child(_at(UiTheme.label(tr("tapes.title"), 24, UiTheme.PHOSPHOR_DIM), Vector2(14, 6)))
	_list = VBoxContainer.new()
	_list.position = Vector2(14, 44)
	_list.size = Vector2(612, 420)
	_list.add_theme_constant_override("separation", 8)
	root.add_child(_list)
	_player_view = Control.new()
	_player_view.size = Vector2(640, 480)
	root.add_child(_player_view)
	var container := SubViewportContainer.new()
	container.position = Vector2(0, 40)
	container.size = Vector2(640, 360)
	container.stretch = true
	_player_view.add_child(container)
	_rec_viewport = SubViewport.new()
	_rec_viewport.size = Vector2i(640, 360)
	_rec_viewport.own_world_3d = true
	_rec_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(_rec_viewport)
	_rec_set = BridgeEast.new()
	_rec_viewport.add_child(_rec_set)
	_yard_set = RailYard.new()
	_yard_set.visible = false
	_yard_set.process_mode = Node.PROCESS_MODE_DISABLED
	_noise = ColorRect.new()
	_noise.position = Vector2(0, 40)
	_noise.size = Vector2(640, 360)
	var noise_mat := ShaderMaterial.new()
	noise_mat.shader = _noise_shader()
	_noise.material = noise_mat
	_player_view.add_child(_noise)
	_transcript = UiTheme.label("", 26)
	_transcript.position = Vector2(20, 60)
	_transcript.size = Vector2(600, 330)
	_transcript.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_player_view.add_child(_transcript)
	# Under the buttons: a click on the picture shows a transcript whole at once (audit 15/10: 15–20 s
	# of letters coming up, every time the night is played again), or a recording already seen to its end.
	var skip := Control.new()
	skip.size = Vector2(640, 480)
	skip.gui_input.connect(func(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			skip_to_end())
	_player_view.add_child(skip)
	_skip_hint = _at(UiTheme.label(tr("tapes.skip_hint"), 18, UiTheme.PHOSPHOR_DIM), Vector2(0, 8))
	_skip_hint.size = Vector2(626, 26)
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_player_view.add_child(_skip_hint)
	_tracking_label = _at(UiTheme.label(tr("tapes.tracking"), 22), Vector2(14, 406))
	_player_view.add_child(_tracking_label)
	_tracking_bar = ProgressBar.new()
	_tracking_bar.position = Vector2(170, 412)
	_tracking_bar.size = Vector2(300, 20)
	_tracking_bar.max_value = 1.0
	_tracking_bar.show_percentage = false
	_player_view.add_child(_tracking_bar)
	for spec in [["<", -0.04, 480], [">", 0.04, 540]]:
		var btn := Button.new()
		btn.text = spec[0]
		btn.position = Vector2(spec[2], 402)
		btn.add_theme_font_size_override("font_size", 24)
		var step: float = spec[1]
		btn.pressed.connect(func() -> void: _tracking = clampf(_tracking + step, 0.0, 1.0))
		_player_view.add_child(btn)
		_tracking_buttons.append(btn)
	# Left of the EJECT button and wrapped: a tape's label line ("... voice: unidentified (male)")
	# ran under the button and off the screen (playtest 03). Short lines still sit on the bottom row.
	_status = _at(UiTheme.label("", 22, UiTheme.PHOSPHOR_DIM), Vector2(14, 396))
	_status.size = Vector2(476, 80)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_status.clip_text = true
	_player_view.add_child(_status)
	var stop := Button.new()
	stop.text = tr("tapes.eject")
	stop.position = Vector2(500, 440)
	stop.add_theme_font_size_override("font_size", 22)
	stop.pressed.connect(func() -> void: _set_mode("list"))
	_player_view.add_child(stop)
	_set_mode("list")


func _noise_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type canvas_item;
uniform float amount = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float band = step(0.7, hash(vec2(floor(UV.y * 40.0 + TIME * 30.0), floor(TIME * 12.0))));
	float n = hash(UV * 300.0 + fract(TIME * 9.0));
	COLOR = vec4(vec3(n), amount * (0.55 + 0.45 * band));
}"""
	return s


func _at(c: Control, pos: Vector2) -> Control:
	c.position = pos
	return c


func _set_mode(mode: String) -> void:
	_mode = mode
	_list.visible = mode == "list"
	_player_view.visible = mode != "list"
	_transcript.visible = mode == "tx"
	_tracking_label.visible = mode == "tracking"
	_tracking_bar.visible = mode == "tracking"
	for b in _tracking_buttons:
		b.visible = mode == "tracking"
	_rec_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mode in ["tracking", "playing", "yard"] else SubViewport.UPDATE_DISABLED
	(_rec_viewport.get_parent() as Control).visible = mode != "tx"   # no frozen frame of the last tape behind a transcript
	_play_t = 0.0
	_hold = 0.0
	_signature = ""
	_tape_voice.stop()
	if mode == "tx":
		_tape_voice.stream = VoiceLines.stream(_tx_prefix() + "_transcript")
		if _tape_voice.stream:
			_tape_voice.play()


## A click on the playback: a transcript shows whole at once (the dub stops, the signal counts as
## heard); a recording jumps to its end only when it was already seen (the first viewing is the clue).
func skip_to_end() -> void:
	var sim := Sim.sim
	if sim == null or not sim.power.is_powered("tape_deck"):
		return
	match _mode:
		"tx":
			var full := StoryText.line(_tx_prefix() + "_transcript")
			var rate := 14.0
			if _tape_voice.stream:
				rate = full.length() / maxf(1.0, _tape_voice.stream.get_length())
			if _play_t * rate >= full.length():
				return
			_play_t = full.length() / rate
			_tape_voice.stop()
			AudioDirector.play_sfx("click", -14.0, 1.4)   # the deck's fast-forward key
		"playing", "yard":
			var tape := "cam01_d1" if _mode == "playing" else "cam02_d3"
			if sim.world.is_flag("tape.%s" % tape) and _play_t < PLAYBACK_SECONDS:
				_play_t = PLAYBACK_SECONDS
				AudioDirector.play_sfx("click", -14.0, 1.4)


func _skippable() -> bool:
	match _mode:
		"tx":
			return true
		"playing":
			return Sim.sim.world.is_flag("tape.cam01_d1")
		"yard":
			return Sim.sim.world.is_flag("tape.cam02_d3")
	return false


func _tx_prefix() -> String:
	return "tapes.tx" if _tx_tape == "tx_d4" else "tapes.%s" % _tx_tape


func _rebuild_list() -> void:
	var sim := Sim.sim
	var tapes: Array = []
	var defs: Dictionary = sim.mission_data().get("tapes", {})
	for id in defs:   # a tape is listed once whatever it needs (a patched line...) is there
		if Condition.evaluate((defs[id] as Dictionary).get("requires", {}), sim):
			tapes.append(str(id))
	var shelf := _shelf(sim)
	var sig := "%s%s%s%s" % [tapes, sim.world.is_flag("tape.cam01_d1"), sim.world.is_flag("tape.tx_d4"), shelf.size()]
	if sig == _signature:
		return
	_signature = sig
	for c in _list.get_children():
		c.queue_free()
	for tape in tapes + shelf:
		var id: String = str(tape["id"]) if tape is Dictionary else str(tape)
		var archived := tape is Dictionary
		var done := bool(tape["played"]) if archived else sim.world.is_flag("tape.%s" % id)
		var b := Button.new()
		b.text = "%s%s%s" % [tr("tapes.%s" % id), "  " + tr("locks.tapes.archived") if archived else "", "  ✓" if done else ""]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(612, 0)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(func() -> void:
			AudioDirector.play_sfx("thunk", -8.0)
			if id == "cam01_d1":
				_show_set(_rec_set)
				_set_mode("playing" if done else "tracking")
			elif id == "cam02_d3":
				_show_set(_yard_set)
				_set_mode("yard")
			else:
				_tx_tape = id
				_set_mode("tx"))
		_list.add_child(b)
	_list.add_child(UiTheme.label(tr("tapes.hint") if shelf.is_empty() else tr("locks.tapes.shelf_hint"), 20, UiTheme.PHOSPHOR_DIM))


## The earlier nights' tapes on the shelf that are not tonight's own: [{"id", "night", "played"}].
func _shelf(sim: Simulation) -> Array:
	var kept: Variant = sim.world.flag("tapes.shelf")
	var defs: Dictionary = sim.mission_data().get("tapes", {})
	return (kept as Array).filter(func(e: Variant) -> bool: return e is Dictionary and not defs.has(str((e as Dictionary).get("id", "")))) if kept is Array else []


## A tape this night defines (its playing records evidence); a shelf tape only plays.
func _tonight(id: String) -> bool:
	return (Sim.sim.mission_data().get("tapes", {}) as Dictionary).has(id)


## What the shelf holds after tonight: the earlier nights' tapes and tonight's found ones (whatever
## it takes to have the reel in hand, a patched line, the robot's trip, held at some point: what
## played is kept as played). A tape never found stays off it.
static func shelf_record(sim: Simulation) -> Array:
	var shelf: Array = []
	var kept: Variant = sim.world.flag("tapes.shelf")
	if kept is Array:
		shelf = (kept as Array).duplicate(true)
	var defs: Dictionary = sim.mission_data().get("tapes", {})
	for id in defs:
		var played := sim.world.is_flag("tape.%s" % id)
		if not played and not Condition.evaluate(_without_power((defs[id] as Dictionary).get("requires", {})), sim):
			continue
		shelf = shelf.filter(func(e: Variant) -> bool: return str((e as Dictionary).get("id", "")) != str(id))
		shelf.append({"id": str(id), "night": sim.mission_id, "played": played})
	return shelf


## A tape's "requires" with the deck's power taken as given (a reel on the shelf is found whether or
## not the deck is switched on as the night ends).
static func _without_power(cond: Variant) -> Variant:
	if cond is Dictionary:
		var c := cond as Dictionary
		if c.has("power_on"):
			return {}
		var out := {}
		for k in c:
			out[k] = _without_power(c[k])
		return out
	if cond is Array:
		return (cond as Array).map(func(sub: Variant) -> Variant: return _without_power(sub))
	return cond


## Only one set lives in the playback world at a time (both own a camera and an environment).
func _show_set(set_node: CitySet) -> void:
	for child in _rec_viewport.get_children():
		_rec_viewport.remove_child(child)
	_rec_viewport.add_child(set_node)
	set_node.visible = true
	set_node.process_mode = Node.PROCESS_MODE_INHERIT
	set_node.camera.make_current()


func focus_input(event: InputEvent) -> bool:
	if _mode != "tracking":
		return false
	if event is InputEventKey and event.pressed:
		if event.is_action("move_left") or event.is_action("ui_left"):
			_tracking = clampf(_tracking - 0.02, 0.0, 1.0)
			return true
		if event.is_action("move_right") or event.is_action("ui_right"):
			_tracking = clampf(_tracking + 0.02, 0.0, 1.0)
			return true
	return false


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var running := sim.power.is_powered("tape_deck") and _mode in ["tracking", "playing", "yard", "tx"]
	if running and not _running:
		_spin_wait = SPIN_DELAY   # (its thunk went with the button: the roller is closing now)
	elif _running and not running and _transport.v > 0.01:
		AudioDirector.play_at("thunk", to_global(Vector3(0, 1.2, 0)), self, -12.0, 1.2)   # the stop key
	_running = running
	_spin_wait = maxf(_spin_wait - delta, 0.0)
	var want := (TAPE_TRACK if _mode == "tracking" else TAPE_PLAY) if running and _spin_wait <= 0.0 else 0.0
	_transport.drive_velocity(want, delta)
	var v := maxf(_transport.v, 0.0)
	# How far through the tape: the playback's share of its length (a transcript, its own pace).
	var p := clampf(_play_t / PLAYBACK_SECONDS, 0.0, 1.0) if _mode in ["playing", "yard"] else fmod(_play_t / 60.0, 1.0)
	var r_left := sqrt(HUB_R * HUB_R + (1.0 - p) * (PACK_R * PACK_R - HUB_R * HUB_R))
	var r_right := sqrt(HUB_R * HUB_R + p * (PACK_R * PACK_R - HUB_R * HUB_R))
	_reels[0].rotate_y(delta * v / r_left)
	_reels[1].rotate_y(delta * v / r_right)
	_reel_speed = v / r_left
	var k := clampf(v / TAPE_TRACK, 0.0, 1.0)   # full hiss once it runs at tracking speed
	_tape_audio.volume_db = -14.0 + linear_to_db(maxf(k, 0.001)) if v > 0.002 else -80.0
	_tape_audio.pitch_scale = lerpf(0.5, 1.0, clampf(v / TAPE_PLAY, 0.0, 1.0))
	if not sim.power.is_powered("tape_deck"):
		return
	_skip_hint.visible = _skippable() and _play_t < _end_t()
	match _mode:
		"list":
			_rebuild_list()
		"tracking":
			var off := absf(_tracking - _target)
			_tracking_bar.value = _tracking
			(_noise.material as ShaderMaterial).set_shader_parameter("amount", clampf(off * 3.0, 0.08, 0.95))
			_rec_set.pose_recording("cam01_d1", 0.0)
			if off < 0.05:
				_hold += delta
				_status.text = tr("tapes.locking") % int(_hold / RECOVER_HOLD * 100.0)
				if _hold >= RECOVER_HOLD:
					var result := Sim.intent({"type": "tape.play", "tape": "cam01_d1"}) if _tonight("cam01_d1") else {"ok": true}
					if result.get("ok", false):
						_status.text = tr("tapes.recovered")
					_set_mode("playing")
			else:
				_hold = maxf(0.0, _hold - delta)
				_status.text = tr("tapes.unstable")
		"playing":
			_play_t = minf(_play_t + delta, PLAYBACK_SECONDS)
			(_noise.material as ShaderMaterial).set_shader_parameter("amount", 0.12 + 0.3 * float(_play_t > 8.0 and _play_t < 9.0))
			_rec_set.pose_recording("cam01_d1", _play_t)
			var t := MissionClock.parse("23:46:00") + _play_t * 9.0
			_status.text = "%s  D1 %s" % [tr("tapes.playing"), MissionClock.format(t, true)]
		"yard":
			_play_t = minf(_play_t + delta, PLAYBACK_SECONDS)
			(_noise.material as ShaderMaterial).set_shader_parameter("amount", 0.1)
			_yard_set.pose_recording("cam02_d3", _play_t)
			var t := MissionClock.parse("02:09:30") + _play_t * 6.0
			_status.text = "%s  D3 %s" % [tr("tapes.playing"), MissionClock.format(t, true)]
			if _play_t >= 14.0 and not sim.world.is_flag("tape.cam02_d3") and _tonight("cam02_d3"):
				Sim.intent({"type": "tape.play", "tape": "cam02_d3"})
		"tx":
			_play_t += delta
			# Transcribed audio tapes: the operator's transmission (tx_d4), the K loop (k_loop).
			var prefix := _tx_prefix()
			var full := StoryText.line(prefix + "_transcript")
			# The words come up as they are said: with the dub, at the recording's own pace.
			var rate := 14.0
			if _tape_voice.stream:
				rate = full.length() / maxf(1.0, _tape_voice.stream.get_length())
			_transcript.text = full.substr(0, int(_play_t * rate))
			(_noise.material as ShaderMaterial).set_shader_parameter("amount", 0.06)
			if _play_t * rate >= full.length() and not sim.world.is_flag("tape.%s" % _tx_tape) and _tonight(_tx_tape):
				Sim.intent({"type": "tape.play", "tape": _tx_tape})
			_status.text = StoryText.line(prefix + "_meta")


## Where the playing tape ends (its _play_t): the transcript's last letter, or the recording's length.
func _end_t() -> float:
	if _mode != "tx":
		return PLAYBACK_SECONDS
	var full := StoryText.line(_tx_prefix() + "_transcript")
	var rate := 14.0
	if _tape_voice.stream:
		rate = full.length() / maxf(1.0, _tape_voice.stream.get_length())
	return full.length() / rate


## The playback set not on screen lives outside the tree: free it with the deck.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for set_node in [_rec_set, _yard_set]:
			if is_instance_valid(set_node) and not (set_node as Node).is_inside_tree():
				(set_node as Node).free()
