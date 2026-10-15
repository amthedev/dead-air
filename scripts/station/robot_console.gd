class_name RobotConsole
extends Console
## Remote control of the maintenance robot (MISSION_01 §8). The CRT shows the robot's camera in
## the service tunnel; while focused, WASD/left stick drive it, L cycles the lamp beside its lens
## (headlight, infrared with the feed in night vision, off), E acts on
## what is in front, R sends it back along its trail. Signal and battery come from RobotModel.

const MODEL := preload("res://assets/models/articulated/robot_console.scn")   # drive levers move (dev/articulate)
const LIFT_SECONDS := 6.0
const LEVER_THROW := 24.0   # degrees each drive lever travels

var tunnel: TunnelSet
var lift: AnimatableBody3D
## "up" (robot home in the workshop), "lowering", "down" (at the tunnel dock), "raising".
var lift_state: String = "up"
var _feed_cam: Camera3D
var _levers: Array[Node3D] = []
var _lift_motor: AudioStreamPlayer3D   # the lift's winch: one loop that follows the platform's speed
var _lift_last_y: float = NAN
var _feed: ScreenSurface
var _telemetry: Label
var _hint: Label
var _lost: Label
var _strength: float = 1.0
var _notifier: VisibleOnScreenNotifier3D
var _idle_timer: float = 0.0
var _beacon_t: float = 0.0
var _lever_input: Vector2 = Vector2.ZERO   # left/right lever positions, −1..1 (for the hands)
var _signal_dial: Gauge
var _battery_dial: Gauge
## Chapter 4 (CHAPTER_04): where the robot was last reported to the Simulation, the automatic back-up
## when the gallery link dies, and the map drawn in the corner of the feed.
var _reported := Vector2(1e6, 1e6)
var _backtracking: bool = false
var _lost_time: float = 0.0
var _map: Control
const MAP_SIZE := Vector2(132, 170)   # a corner of the feed: the picture is what matters
## The service tunnel's plan, drawn as the robot finds it (DIVERSAO §4.3, Duskers; playtest 03: the
## K duct could not be found in the dark): what it has been near or had in its lamp, where it is and
## which way it faces, the duct and the K cable once seen. In the feed's right-hand corner under the
## telemetry, inside the CRT's curve; no panel behind it, only its lines (each with a dark edge, over
## the picture); it fits what has been found (never less than PLAN_MIN metres across), so the first
## metres are drawn large. With the link down it keeps the robot where the feed last put it.
var plan: TunnelPlan
var _plan_view: Control
var _plan_scale: float = 0.0
var _plan_centre := Vector2.ZERO
const PLAN_SIZE := Vector2(200, 236)   # ~120 px tall at 1280×720 (the feed shows at about half size)
const PLAN_MIN := 8.0
const PLAN_SCALE_MIN := 16.0   # px a metre, at the feed's 640×480
var _plan_left: float = 0.0     # the drawn plan's left edge (px), for the north mark
var _plan_robot := Vector2.INF   # where the feed last put the robot (x/z), and its two headings
var _plan_dirs_seen: Array[Vector2] = [Vector2.UP, Vector2.UP]
const PLAN_PAD := 12.0
## The robot's microphone through a small speaker in the console under its screen: what the robot
## does, in the frame it does it, and its motors' whine rising and falling with their effort
## (RobotBody.noise, motor_level). Lost with the link.
const SPEAKER_DB := 2.0
var _speaker: Node3D
var _motor: AudioStreamPlayer3D
## Targets the robot has worked this session (their prompt no longer shows).
var _worked := {}
var _pending: String = ""   # the work under way, until it takes effect (given up: E may try again)
## The telemetry in short lines at the top-left: the robot's state (name, battery, signal), where it
## is and what it carries, and a third only while something passes (charging, the lift moving). At
## 24 px in one line it read ~13 px tall at 1280×720 (finishing 15/10); short lines let it be bigger,
## inside the CRT's curve (~600 px), and keep to the ceiling of the picture. The map sits under it.
const TELEMETRY_FONT := 38
const TELEMETRY_POS := Vector2(40, 12)


func _build() -> void:
	var model := instance_model(MODEL, Vector3(0, 0, 0.032))   # back kept on the wall
	_levers = [joint(model, "left_lever"), joint(model, "right_lever")]
	add_blocker(Vector3(1.25, 1.2, 0.78), Vector3(0, 0.6, 0))
	add_interactable("console.robot", Vector3(1.2, 0.6, 0.4), Vector3(0, 1.0, 0.3))
	_feed = add_fitted_screen(model, "screen", Vector2i(640, 480), true, true)
	_feed.scale = Vector3(1.02, 1.06, 1.0)   # the glass is printed green right up to its rim
	_signal_dial = add_fitted_gauge(model, "signal", Gauge.Style.VU)
	_battery_dial = add_fitted_gauge(model, "battery", Gauge.Style.VU)
	focus.transform = Transform3D(Basis(), Vector3(-0.06, 1.3, 0.62)).looking_at(Vector3(-0.06, 1.0, 0.0), Vector3.UP)
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = AABB(Vector3(-0.65, 0, -0.4), Vector3(1.3, 1.3, 0.8))
	add_child(_notifier)
	var root := Control.new()
	root.size = Vector2(_feed.viewport.size)
	root.theme = UiTheme.screen_theme()
	_feed.viewport.add_child(root)
	_telemetry = UiTheme.label("", TELEMETRY_FONT, Color(0.95, 0.97, 0.95))
	_telemetry.position = TELEMETRY_POS   # inside the CRT's curve (finishing 15/10: "ROBÔ" lost its R under the bezel)
	_telemetry.add_theme_constant_override("line_spacing", -4)
	_telemetry.add_theme_color_override("font_outline_color", Color(0, 0.02, 0.01, 0.85))
	_telemetry.add_theme_constant_override("outline_size", 5)
	root.add_child(_telemetry)
	# The prompt on a dark plate with a black outline: it reads over a lit floor as over the dark.
	_hint = UiTheme.label("", 26, Color(0.95, 0.97, 0.95))
	_hint.position = Vector2(14, 390)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.0, 0.02, 0.01, 0.66)
	plate.set_content_margin_all(5.0)
	plate.content_margin_left = 10.0
	plate.content_margin_right = 10.0
	plate.set_corner_radius_all(3)
	_hint.add_theme_stylebox_override("normal", plate)
	_hint.visible = false
	root.add_child(_hint)
	_lost = UiTheme.label(tr("robot.lost"), 40, Color(0.95, 0.97, 0.95))
	_lost.position = Vector2(0, 200)
	_lost.size = Vector2(640, 50)
	_lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_lost)
	_map = Control.new()
	_map.position = Vector2(640 - MAP_SIZE.x - 10, 100)   # under the telemetry (follows its lines)
	_map.size = MAP_SIZE
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.visible = false
	_map.draw.connect(_draw_map)
	root.add_child(_map)
	_plan_view = Control.new()
	_plan_view.name = "TunnelPlan"
	_plan_view.position = Vector2(640 - PLAN_SIZE.x - 30, 100)   # under the telemetry (follows its lines)
	_plan_view.size = PLAN_SIZE
	_plan_view.clip_contents = true
	_plan_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan_view.visible = false
	_plan_view.draw.connect(_draw_plan)
	root.add_child(_plan_view)
	_speaker = Node3D.new()
	_speaker.name = "Speaker"
	_speaker.position = _feed.position + Vector3(0.0, -0.12, 0.03)   # under the screen, in the console's face
	add_child(_speaker)
	_motor = _loop_player("motor", _speaker)
	_motor.name = "RobotMotor"
	_motor.unit_size = 2.0


## A looping sound on `parent`, silent and stopped until it is started (AudioDirector.loop_3d plays
## the moment it enters the tree).
func _loop_player(sound: String, parent: Node3D) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = AudioDirector.stream(sound)
	player.bus = "SFX"
	player.volume_db = -80.0
	player.unit_size = 4.0
	parent.add_child(player)
	return player


## Called by the station once the tunnel, the lift and the robot exist: the feed (sharing the
## station's world) renders it from the robot's camera mount.
func attach(p_tunnel: TunnelSet, p_lift: AnimatableBody3D) -> void:
	tunnel = p_tunnel
	lift = p_lift
	plan = TunnelPlan.new(tunnel._has_sala_k())
	_feed_cam = Camera3D.new()
	_feed_cam.cull_mask = PlayerBody.others_mask()   # it sees the operator whole, head and all
	_feed_cam.fov = 70.0
	_feed_cam.near = 0.05
	_feed_cam.current = true
	_feed.viewport.add_child(_feed_cam)
	tunnel.robot.noise.connect(_on_robot_noise)
	for arg in OS.get_cmdline_user_args():   # dev: --robotdo=repeater|interact after 2 s (captures)
		if arg.begins_with("--robotdo="):
			var what := arg.trim_prefix("--robotdo=")
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				if what == "repeater":
					_repeater_action()
				else:
					_interact_action())


## Robot on the lift deck (horizontally), whatever height the deck is at.
func robot_on_lift() -> bool:
	var d := tunnel.robot.global_position - lift.global_position
	return Vector2(d.x, d.z).length() < 0.42


func on_focus_entered() -> void:
	super.on_focus_entered()
	# The mouse looks round through the robot's camera (captured once the player's glide has set it
	# free for the screens: it is set visible on entering focus).
	(func() -> void:
		if focused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED).call_deferred()
	if lift_state == "up" and robot_on_lift():
		_move_lift("lowering")


func on_focus_exited() -> void:
	super.on_focus_exited()
	tunnel.robot.operator_looking = false
	tunnel.robot.operator_look = Vector2.ZERO
	if lift_state == "down" and robot_on_lift() and not tunnel.robot.returning:
		_move_lift("raising")


func _move_lift(state: String) -> void:
	lift_state = state
	var robot := tunnel.robot
	robot.stop()
	robot.carried = true
	var station := get_tree().get_first_node_in_group("station") as Station
	var depth := Station.TUNNEL_DEPTH if station else 4.0
	var to_y := -depth if state == "lowering" else 0.0
	AudioDirector.play_at("relay", lift.global_position, self, -2.0, 0.6)   # the winch's contactor
	if _lift_motor == null:
		_lift_motor = _loop_player("motor", lift)
	_lift_last_y = lift.position.y
	_lift_motor.volume_db = -80.0
	_lift_motor.play()
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(lift, "position:y", to_y, LIFT_SECONDS)
	t.tween_callback(func() -> void:
		lift_state = "down" if state == "lowering" else "up"
		robot.carried = false
		_lift_motor.stop()   # (the winch had already wound down with the platform)
		AudioDirector.play_at("thunk", lift.global_position, self, -2.0, 0.7))


## While the lift moves, the robot rides it and the two cables pay out from the shaft top.
func _update_lift() -> void:
	if lift == null:
		return
	var robot := tunnel.robot
	if robot.carried:
		robot.global_position.y = lift.global_position.y + 0.02
		# The winch whines with the platform's speed: it winds up as the lift eases away and down
		# as it eases in (it was a looping hum started anew every 0.45 s: each copy looped for ever).
		var dt := get_process_delta_time()
		if _lift_motor and _lift_motor.playing and dt > 0.0 and not is_nan(_lift_last_y):
			var depth := absf(Station.TUNNEL_DEPTH)
			var peak := depth * PI / (2.0 * LIFT_SECONDS)   # the sine ease's top speed
			var level := clampf(absf(lift.position.y - _lift_last_y) / dt / maxf(peak, 0.01), 0.0, 1.0)
			_lift_motor.volume_db = linear_to_db(maxf(level, 0.001)) - 8.0
			_lift_motor.pitch_scale = 0.55 + 0.35 * level
		_lift_last_y = lift.position.y
	var station := get_tree().get_first_node_in_group("station")
	if station:
		_turn_beacon(station.get_node_or_null("LiftBeacon") as Node3D)
		var top := -0.2
		for cable in station.find_children("LiftCable", "MeshInstance3D", false, false):
			var c := cable as MeshInstance3D
			var length := top - (lift.global_position.y - 0.04)
			c.visible = length > 0.05
			if c.visible:
				(c.mesh as CylinderMesh).height = length
				c.global_position.y = lift.global_position.y - 0.04 + length * 0.5


## The amber beacon in the shaft sweeps (a turning reflector) while the lift is moving.
func _turn_beacon(beacon: Node3D) -> void:
	if beacon == null:
		return
	var moving := lift_state in ["lowering", "raising"]
	_beacon_t = _beacon_t + get_process_delta_time() if moving else 0.0
	var sweep := pow(maxf(0.0, sin(_beacon_t * TAU * 1.4)), 3.0) if moving else 0.0
	(beacon.get_node("Flash") as OmniLight3D).light_energy = 4.0 * sweep
	var glass := beacon.get_node("Glass") as MeshInstance3D
	(glass.material_override as StandardMaterial3D).emission_energy_multiplier = 0.4 + 5.0 * sweep if moving else 0.0


## Save/load: where the robot is, its trail home and its lamp.
func get_state() -> Dictionary:
	var r := tunnel.robot
	var trail: Array = []
	for p in r._trail:
		trail.append([p.x, p.y, p.z])
	return {"pos": [r.global_position.x, r.global_position.y, r.global_position.z], "yaw": r.rotation.y,
		"light": r.light_mode == "lamp", "light_mode": r.light_mode, "trail": trail, "lift": "down" if lift_state in ["down", "lowering"] else "up", "plan": plan.get_state()}


func set_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var r := tunnel.robot
	var p: Array = state["pos"]
	r.stop()
	r.returning = false
	r.global_position = Vector3(p[0], p[1], p[2])
	r.rotation.y = float(state["yaw"])
	r.set_light(str(state.get("light_mode", "lamp" if state.get("light", false) else "off")))
	lift_state = str(state.get("lift", "up"))
	r.carried = false
	if lift:
		var station := get_tree().get_first_node_in_group("station")
		lift.position.y = -Station.TUNNEL_DEPTH if lift_state == "down" else 0.0
	r._trail = PackedVector3Array()
	for t in state.get("trail", []):
		r._trail.append(Vector3(t[0], t[1], t[2]))
	plan.set_state(state.get("plan", []))
	Sim.intent({"type": "robot.state", "light": r.light_mode == "lamp", "infrared": r.light_mode == "ir", "moving": false})


# ---------------------------------------------------------------- chapter 4: the Line K gallery

## Tells the Simulation where the robot is (tunnel x/z metres) whenever it has moved half a metre.
func _report_position(robot: RobotBody) -> void:
	var local := tunnel.to_local(robot.global_position)
	var p := Vector2(local.x, local.z)
	if p.distance_to(_reported) >= 0.5:
		_reported = p
		Sim.intent({"type": "robot.at", "x": snappedf(p.x, 0.01), "z": snappedf(p.y, 0.01)})


## Out of reach in the gallery: after a moment the robot backs up along its own trail until it
## hears a relay again, then waits there.
func _auto_backtrack(robot: RobotBody, delta: float) -> void:
	if not Sim.sim.robot_in_k or Sim.sim.robot.is_dead():
		_lost_time = 0.0
		return
	if _backtracking:
		if _strength > 0.15:
			_backtracking = false
			robot.returning = false
			robot.stop()
		return
	_lost_time = _lost_time + delta if _strength <= 0.05 else 0.0
	if _lost_time > 1.5:
		_lost_time = 0.0
		_backtracking = true
		robot.start_return()


func _near_repeater() -> bool:
	for r in Sim.sim.repeaters:
		if r.distance_to(Sim.sim.robot_pos) < 2.0:
			return true
	return false


## The gallery map in the corner of the feed: the 2048 plan dashed, the tunnels the robot has been
## through solid, every repeater with its reach, the robot as an arrow.
func _draw_map() -> void:
	var sim := Sim.sim
	var k: Dictionary = sim.mission_data().get("k_network", {})
	var plan: Dictionary = k.get("plan", {})
	var pts := {}
	for id in sim.knet.nodes:
		pts[id] = sim.knet.nodes[id]
	for id in plan.get("nodes", {}):
		pts[id] = Vector2(float(plan["nodes"][id][0]), float(plan["nodes"][id][1]))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for id in pts:
		lo = lo.min(pts[id])
		hi = hi.max(pts[id])
	var span := hi - lo
	var scale := minf((MAP_SIZE.x - 20) / maxf(span.x, 1.0), (MAP_SIZE.y - 20) / maxf(span.y, 1.0))
	var to_px := func(p: Vector2) -> Vector2: return Vector2(10, 10) + (p - lo) * scale
	_map.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(0.0, 0.02, 0.01, 0.55))
	_map.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), UiTheme.PHOSPHOR_DIM, false, 1.0)
	for e in plan.get("edges", []):
		_map.draw_dashed_line(to_px.call(pts[e[0]]), to_px.call(pts[e[1]]), Color(0.55, 0.6, 0.55, 0.8), 1.5, 5.0)
	var known := bool(k.get("known", false))   # chapter 5: mapped the night before
	for i in sim.knet.edges.size():
		if known or sim.k_explored.has(i):
			var e: Dictionary = sim.knet.edges[i]
			_map.draw_line(to_px.call(pts[e["a"]]), to_px.call(pts[e["b"]]), UiTheme.PHOSPHOR, 3.0)
	var base := sim.k_base()
	_map.draw_rect(Rect2(to_px.call(base["pos"]) - Vector2(4, 4), Vector2(8, 8)), UiTheme.AMBER)
	var q := sim.repeater_qualities()
	for i in sim.repeaters.size():
		var c: Vector2 = to_px.call(sim.repeaters[i])
		var linked := q[i] >= 0.0
		# Roughly how far (straight along a tunnel) this repeater can pass the link on.
		var reach := sim.knet.range_m * pow(1.0 - sim.knet.connect_min, 1.0 / 1.6)
		_map.draw_arc(c, reach * scale, 0, TAU, 32, Color(UiTheme.PHOSPHOR, 0.12 + 0.3 * q[i]) if linked else Color(UiTheme.ALERT, 0.3), 1.0)
		_map.draw_circle(c, 4.0, UiTheme.PHOSPHOR if linked else UiTheme.ALERT)
	if sim.robot_in_k:
		var r: Vector2 = to_px.call(sim.robot_pos)
		var fwd3 := tunnel.global_basis.inverse() * (-tunnel.robot.global_transform.basis.z)
		var fwd := Vector2(fwd3.x, fwd3.z).normalized()
		var side := Vector2(-fwd.y, fwd.x)
		_map.draw_colored_polygon(PackedVector2Array([r + fwd * 7.0, r - fwd * 4.0 + side * 4.0, r - fwd * 4.0 - side * 4.0]), Color(1, 1, 1))
	_map.draw_string(UiTheme.mono(), Vector2(6, MAP_SIZE.y - 5), tr("robot.map"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiTheme.PHOSPHOR_DIM)


# ---------------------------------------------------------------- the service tunnel's plan

## In the service tunnel (not up in the workshop on the lift, not down in the K gallery).
func _in_tunnel(robot: RobotBody) -> bool:
	var y := tunnel.to_local(robot.global_position).y
	return y < 1.5 and y > -1.5 and not (lift_state == "up" and robot_on_lift())


## The robot's heading (tracks) and the way its camera head looks, in the tunnel's x/z.
func _plan_dirs(robot: RobotBody) -> Array[Vector2]:
	var inv := tunnel.global_basis.inverse()
	var body := inv * (-robot.global_transform.basis.z)
	var head := inv * (-robot.camera.global_transform.basis.z)
	return [Vector2(body.x, body.z).normalized(), Vector2(head.x, head.z).normalized()]


## Maps what the robot is near or lights (while the link holds: the console only knows what the feed
## brings), and eases the plan's frame onto what has been found, the robot in it.
func _update_plan(robot: RobotBody, delta: float) -> void:
	var show := _in_tunnel(robot) and not _map.visible
	_plan_view.visible = show
	if not show:
		return
	var local := tunnel.to_local(robot.global_position)
	var p := Vector2(local.x, local.z)
	if (_strength > 0.05 and not Sim.sim.robot.is_dead()) or _plan_robot == Vector2.INF:
		_plan_dirs_seen = _plan_dirs(robot)
		_plan_robot = p
		plan.reveal(p, _plan_dirs_seen[1], robot.light_mode != "off")
	p = _plan_robot
	var box := plan.bounds(p).grow(1.5)
	box = box.grow_individual(maxf(0.0, (PLAN_MIN - box.size.x) * 0.5), maxf(0.0, (PLAN_MIN - box.size.y) * 0.5),
		maxf(0.0, (PLAN_MIN - box.size.x) * 0.5), maxf(0.0, (PLAN_MIN - box.size.y) * 0.5))
	var room := PLAN_SIZE - Vector2(PLAN_PAD, PLAN_PAD) * 2.0
	# Never smaller than PLAN_SCALE_MIN (the tunnel's 3 m stay ~50 px wide, the robot's dot inside it):
	# past that the plan follows the robot, what is far from it off the edge.
	var want := maxf(minf(room.x / box.size.x, room.y / box.size.y), PLAN_SCALE_MIN)
	var view := room / want
	var centre := box.get_center()
	for axis in 2:
		if box.size[axis] > view[axis]:
			centre[axis] = clampf(p[axis], box.position[axis] + view[axis] * 0.5, box.end[axis] - view[axis] * 0.5)
	# Right-aligned: what is drawn keeps to the feed's right edge (the spare width is left of it, the
	# picture's).
	centre.x -= maxf(0.0, room.x - box.size.x * want) * 0.5 / want
	_plan_left = PLAN_SIZE.x * 0.5 + (box.position.x - centre.x) * want
	if _plan_scale <= 0.0:
		_plan_scale = want
		_plan_centre = centre
	var k := 1.0 - exp(-3.0 * delta)
	_plan_scale = lerpf(_plan_scale, want, k)
	_plan_centre = _plan_centre.lerp(centre, k)
	_plan_view.queue_redraw()


## Tunnel x/z metres to the plan's pixels (north, −z, up).
func _plan_px(v: Vector2) -> Vector2:
	return PLAN_SIZE * 0.5 + (v - _plan_centre) * _plan_scale


## The plan: the cells found, their walls (and, dashed and dim, their open sides onto what is not found
## yet), the K cable along its wall (amber dashes), its tags, the duct's K once seen, the dock (BASE:
## a crossed square) and the robot as a dot with a nose the way it faces, its camera head's lamp a
## faint wedge. Every line has a dark edge under it: there is no panel behind, the picture shows.
func _draw_plan() -> void:
	var v := _plan_view
	var dark := Color(0, 0, 0, 0.85)
	var floor_col := Color(UiTheme.PHOSPHOR, 0.1)
	var wall_col := UiTheme.PHOSPHOR
	var sides := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	var walls: Array = []   # [a, b]
	var open: Array = []    # [a, b]: onto a cell not found yet
	for c in plan.revealed:
		var r: Rect2 = plan.cells[c]
		var a := _plan_px(r.position)
		var b := _plan_px(r.end)
		v.draw_rect(Rect2(a, b - a), floor_col)
		var corners := {Vector2i(-1, 0): [Vector2(a.x, a.y), Vector2(a.x, b.y)], Vector2i(1, 0): [Vector2(b.x, a.y), Vector2(b.x, b.y)],
			Vector2i(0, -1): [Vector2(a.x, a.y), Vector2(b.x, a.y)], Vector2i(0, 1): [Vector2(a.x, b.y), Vector2(b.x, b.y)]}
		for side in sides:
			if plan.wall(c, side):
				walls.append(corners[side])
			elif not plan.revealed.has(c + side):
				open.append(corners[side])
	for w in walls:
		v.draw_line(w[0], w[1], dark, 7.0)
	for w in walls:
		v.draw_line(w[0], w[1], wall_col, 4.0)
	for o in open:
		_dashes(v, PackedVector2Array([o[0], o[1]]), UiTheme.PHOSPHOR_DIM, 2.0, 4.0, 4.0, dark)
	# The cable dashed just inside its wall (the CRT is all one colour: it differs by its pattern), its
	# tags as squares on it.
	var cable := PackedVector2Array()
	var inset := minf(6.0, 0.25 * _plan_scale)
	for piece in plan.cable_seen():
		var off: Vector2 = (piece[2] as Vector2) * inset
		var a := _plan_px(piece[0]) + off
		var b := _plan_px(piece[1]) + off
		if cable.is_empty() or cable[cable.size() - 1].distance_to(a) > 0.5:
			_dashes(v, cable, UiTheme.AMBER, 4.5, 12.0, 8.0, dark)
			cable = PackedVector2Array([a])
		cable.append(b)
	_dashes(v, cable, UiTheme.AMBER, 4.5, 12.0, 8.0, dark)
	for t in KCable.tags():
		var tp: Vector3 = t[0]
		var tn: Vector3 = t[1]
		if plan.is_revealed(Vector2(tp.x, tp.z)):
			var c := _plan_px(Vector2(tp.x, tp.z)) + Vector2(tn.x, tn.z) * inset
			v.draw_rect(Rect2(c - Vector2(6.5, 6.5), Vector2(13, 13)), dark)
			v.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), UiTheme.AMBER)
	var font := UiTheme.mono()
	if plan.duct_known():
		var at := _plan_px(Vector2(plan.duct.end.x - 1.2, plan.duct.position.y)) + Vector2(-14, -8)
		v.draw_string_outline(font, at, "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 7, dark)
		v.draw_string(font, at, "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiTheme.AMBER)
	# The dock: a crossed square, over the cable that starts by it.
	var dock := _plan_px(Vector2(TunnelSet.DOCK.x, TunnelSet.DOCK.z))
	var half := 8.0
	v.draw_rect(Rect2(dock - Vector2(half + 2, half + 2), Vector2(half + 2, half + 2) * 2.0), dark)
	v.draw_rect(Rect2(dock - Vector2(half, half), Vector2(half, half) * 2.0), UiTheme.PHOSPHOR, false, 2.5)
	v.draw_line(dock + Vector2(-half, -half), dock + Vector2(half, half), UiTheme.PHOSPHOR, 2.5)
	v.draw_line(dock + Vector2(-half, half), dock + Vector2(half, -half), UiTheme.PHOSPHOR, 2.5)
	var at := _plan_px(_plan_robot)
	var head := _plan_dirs_seen[1]
	if tunnel.robot.light_mode != "off":
		var reach := TunnelPlan.LAMP_REACH * _plan_scale
		v.draw_colored_polygon(PackedVector2Array([at, at + head.rotated(-TunnelPlan.LAMP_HALF) * reach, at + head.rotated(TunnelPlan.LAMP_HALF) * reach]), Color(1, 1, 1, 0.08))
	var fwd := _plan_dirs_seen[0]
	var side := Vector2(-fwd.y, fwd.x)
	# You are here: a dot, its nose the way the tracks face.
	var nose := PackedVector2Array([at + fwd * 20.0, at + side * 7.5, at - side * 7.5])
	v.draw_polyline(PackedVector2Array([nose[1], nose[0], nose[2], nose[1]]), dark, 3.0)
	v.draw_colored_polygon(nose, Color(1, 1, 1))
	v.draw_circle(at, 10.5, dark)
	v.draw_circle(at, 9.0, Color(1, 1, 1))
	# North, just left of the plan's top (it keeps right).
	var n_at := Vector2(clampf(_plan_left - 30.0, PLAN_PAD + 14.0, PLAN_SIZE.x - 30.0), 30)
	v.draw_line(n_at + Vector2(8, 4), n_at + Vector2(8, -20), dark, 5.5)
	v.draw_line(n_at + Vector2(8, 4), n_at + Vector2(8, -20), UiTheme.PHOSPHOR_DIM, 2.5)
	v.draw_string_outline(font, n_at + Vector2(-14, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, dark)
	v.draw_string(font, n_at + Vector2(-14, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiTheme.PHOSPHOR_DIM)


## A dashed line along a polyline, the dashes carried on round its corners (`on` px drawn, `off`
## px left), each dash over a dark edge.
func _dashes(v: Control, line: PackedVector2Array, color: Color, width: float, on: float, off: float, edge: Color) -> void:
	for pass_ in 2:
		var run := 0.0
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var length := a.distance_to(b)
			var t := 0.0
			while t < length:
				var phase := fmod(run, on + off)
				var step := minf(length - t, (on - phase) if phase < on else (on + off - phase))
				if phase < on and step > 0.0:
					var p0 := a.lerp(b, t / length)
					var p1 := a.lerp(b, (t + step) / length)
					if pass_ == 0:
						v.draw_line(p0, p1, edge, width + 3.0)
					else:
						v.draw_line(p0, p1, color, width)
				t += maxf(step, 0.0001)
				run += maxf(step, 0.0001)


## Both hands on the drive levers, which move with the sticks (tank steering).
func hand_targets(_cam: Transform3D) -> Dictionary:
	if _levers.size() < 2 or _levers[0] == null or _levers[1] == null:
		return {}
	return {"left": grip_point(_levers[0]), "right": grip_point(_levers[1])}


func wants_movement_input() -> bool:
	return true


func focus_input(event: InputEvent) -> bool:
	var robot := tunnel.robot
	# The mouse turns the robot's camera head (and its lamp) to look round; WASD drives the tracks.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not robot.is_working():
			var sens := float(Settings.get_value("controls/mouse_sensitivity"))
			robot.operator_looking = true
			robot.operator_look.x = clampf(robot.operator_look.x - event.relative.x * sens, -RobotBody.LOOK_PAN, RobotBody.LOOK_PAN)
			robot.operator_look.y = clampf(robot.operator_look.y - event.relative.y * sens, deg_to_rad(-30.0), deg_to_rad(18.0))
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		robot.operator_look = Vector2.ZERO   # middle button: the head back to straight ahead
		return true
	if event.is_action_pressed("robot_light"):
		# Headlight → infrared (night vision on the feed) → off.
		robot.set_light({"off": "lamp", "lamp": "ir", "ir": "off"}[robot.light_mode])
		Sim.intent({"type": "robot.state", "light": robot.light_mode == "lamp", "infrared": robot.light_mode == "ir"})
		AudioDirector.play_sfx("click", -10.0)
		return true
	if event.is_action_pressed("robot_return"):
		# R again cancels the trip home (Allan: when it got stuck there was no way to stop it).
		if robot.is_working():
			return true   # the arm finishes first
		if robot.returning:
			robot.cancel_return()
		else:
			robot.start_return()
		return true
	if event.is_action_pressed("robot_repeater") and Sim.sim.robot_in_k:
		_repeater_action()
		return true
	if event.is_action_pressed("interact") and not event is InputEventMouseButton:
		_interact_action()
		return true
	return false


## G: put a repeater down beside the robot, or pick up the one near it (the arm does it).
func _repeater_action() -> void:
	var robot := tunnel.robot
	var near := _near_repeater()
	var k := tunnel.line_k
	if k:   # the props wait for the arm (a repeater shows when the jaws let go of it)
		if near:
			k.expect_pick()
		else:
			k.expect_drop()
	var result := Sim.intent({"type": "robot.pick_repeater" if near else "robot.drop_repeater"})
	if result.get("ok", false):
		if near:
			robot.pick("repeater", func() -> void:
				AudioDirector.play_sfx("thunk", -10.0, 1.4)
				if k:
					k.picked())
		else:
			robot.place("repeater", func(at: Vector3) -> void:
				AudioDirector.play_sfx("thunk", -10.0, 1.0)
				if k:
					k.dropped(at))
	elif k:
		k.picked()
		k.dropped(Vector3.ZERO)


## E: work what is in front. The night's lock and the Simulation's own checks are asked first,
## without doing anything (a lock answers with its line and its sound: nothing moves); then the robot
## drives up and the arm does the work you see (TunnelSet.work), and the Simulation hears of it only
## in the frame it takes effect (the wheel's last pull, the cover open, the shutter up, the tape shut
## in the jaws): what it marks done, a new signal's note and its blip come then, not when E is
## pressed. The robot busy, or the thing worked already: nothing happens.
func _interact_action() -> void:
	var robot := tunnel.robot
	var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
	if target == "" or _strength <= 0.05 or robot.is_working():
		return
	var lock := Sim.sim.locks.try(target)
	if not lock["ok"]:   # locked, or done on another night (data/locks.json): nothing moves
		if str(lock.get("line", "")) != "":
			_refuse(target, lock)
		return
	if _is_done(target) or not _accepts(target):
		return
	AudioDirector.play_sfx("relay", -6.0, 0.7)
	_worked[target] = true   # (taken: E again does nothing while it is done)
	_pending = target
	tunnel.work(robot, target, func() -> void:
		_pending = ""
		var result := Sim.intent({"type": "robot.interact", "target": target})
		if not result.get("ok", false):
			_worked.erase(target))


## Whether the Simulation takes `target` now, asked without doing it (_robot_interact's checks
## past the lock): the night has that target, the robot is alive and no echo holds the link.
func _accepts(target: String) -> bool:
	var sim := Sim.sim
	return (sim.mission_data().get("robot_targets", {}) as Dictionary).has(target) and not sim.robot.is_dead() and not sim.eco_active


## Done already: the fixture stands open (the arm or the Simulation opened it), or the robot has
## worked it this session; the projector again once its film has run.
func _is_done(target: String) -> bool:
	if tunnel.fixture_done(target):
		return true
	if target == "lab_projector":
		return Sim.sim.world.is_flag("lab.playing")
	return _worked.has(target)


## One of the robot's sounds, through the console's speaker (RobotBody.noise), in that frame.
func _on_robot_noise(sound: String, volume_db: float, pitch: float) -> void:
	if _strength <= 0.05 or Sim.sim.robot.is_dead() or not is_inside_tree():
		return
	AudioDirector.play_at(sound, _speaker.global_position, self, volume_db + SPEAKER_DB, pitch)


## The motors' whine through the speaker, as loud and as high as they work (one loop).
func _motor_sound(robot: RobotBody, dead: bool) -> void:
	var level := robot.motor_level if _strength > 0.05 and not dead else 0.0
	if level > 0.02:
		_motor.volume_db = linear_to_db(level) - 12.0 + SPEAKER_DB
		_motor.pitch_scale = 0.8 + 0.8 * level
		if not _motor.playing:
			_motor.play()
	elif _motor.playing:
		_motor.stop()


## A lock answers: the jaws knock against it (its rattle or clank, heard over the feed) and
## its line comes up as a note. The arm does not move, so nothing snaps back.
func _refuse(_target: String, result: Dictionary) -> void:
	AudioDirector.play_sfx(str(result.get("sfx", "thunk")), -6.0, 1.25 if result.get("reason") == "locked" else 1.0)
	var station := get_tree().get_first_node_in_group("station") as Station
	if station:
		station.note(tr(str(result["line"])), 4.0)


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var robot := tunnel.robot
	var info := tunnel.path_info(robot.global_position)
	_strength = RobotModel.signal_strength(float(info[0]), int(info[1]), sim.eco_active)
	if not sim.knet.is_empty():
		_report_position(robot)
		var k_link := sim.k_signal()
		if k_link >= 0.0:   # in the Line K gallery: the repeater chain decides
			_strength = k_link
		_auto_backtrack(robot, delta)
	var dead := sim.robot.is_dead()
	_update_lift()
	var docked := lift_state == "up" and robot_on_lift()
	var drive := 0.0
	var turn := 0.0
	# Driving takes the levers back from the trip home.
	if focused and robot.returning and (absf(Input.get_axis("move_back", "move_forward")) > 0.3 or absf(Input.get_axis("move_left", "move_right")) > 0.3):
		robot.cancel_return()
	# While the arm works (driving up to it, turning, opening, holding) the tracks wait for it to finish.
	if focused and not dead and _strength > 0.05 and not robot.returning and not robot.carried and not robot.is_working():
		drive = Input.get_axis("move_back", "move_forward")
		turn = Input.get_axis("move_left", "move_right")
		robot.command(drive, turn, RobotModel.latency(_strength))
	elif not robot.returning:
		robot.command(0.0, 0.0, 0.0)
	# Tank steering on the two levers: left = drive + turn, right = drive − turn.
	drive_joint(_levers[0], -LEVER_THROW * clampf(drive + turn, -1.0, 1.0), delta, 12.0)
	drive_joint(_levers[1], -LEVER_THROW * clampf(drive - turn, -1.0, 1.0), delta, 12.0)
	_lever_input = Vector2(drive + turn, drive - turn).clamp(Vector2(-1, -1), Vector2(1, 1))
	# Came home on its own (return command): ride the lift up.
	if lift_state == "down" and robot_on_lift() and not focused and not robot.is_moving():
		_move_lift("raising")
	if _feed_cam:
		_feed_cam.global_transform = robot.camera.global_transform
		var underground := robot.global_position.y < -1.0
		_feed_cam.environment = tunnel.environment if underground else null
		_feed.material.set_shader_parameter("night", robot.light_mode == "ir")
	if dead or _strength <= 0.05:
		robot.stop()
	var moving := robot.is_moving()
	if moving != sim.robot.moving or docked != sim.robot.docked:
		Sim.intent({"type": "robot.state", "moving": moving, "docked": docked})
	_feed.set_signal_quality(_strength)
	_signal_dial.value = _strength if not dead else 0.0
	_signal_dial.jitter = 0.05 * (1.0 - _strength)
	_battery_dial.value = sim.robot.battery / 100.0
	_lost.visible = _strength <= 0.05 or dead or _backtracking
	_lost.text = tr("robot.battery_dead") if dead else (tr("robot.backtrack") if _backtracking else tr("robot.lost"))
	if sim.world.is_flag("robot.lost") and dead:   # chapter 5: it never came back from line K
		_lost.text = tr("robot.gone")
		robot.visible = false
	var metres := float(info[0])
	if sim.robot_in_k:   # along the gallery from its base relay, as the radio travels
		var base := sim.k_base()
		metres = float(sim.knet.path(base["pos"], sim.robot_pos)["dist"])
	# how far it is from its base, along the way it went ("BASE 12 m"; playtest 03: a bare "12 m" was
	# taken for an odometer)
	var where := tr("robot.from_base") % roundi(metres)
	if not sim.knet.is_empty():
		where += "  " + tr("robot.repeaters") % sim.repeaters_left
		if sim.world.is_flag("robot.has_tape"):
			where += "  " + tr("robot.tape")
	var passing: Array[String] = []
	if docked and sim.power.is_powered("robot_charger"):
		passing.append(tr("robot.charging"))
	if lift_state in ["lowering", "raising"]:
		passing.append(tr("robot.lift_" + ("down" if lift_state == "lowering" else "up")))
	var text := "%s  %s %d%%  %s %d%%\n%s" % [tr("robot.title"), tr("robot.battery"),
		int(sim.robot.battery), tr("cam.signal"), int(_strength * 100.0), where]
	if not passing.is_empty():
		text += "\n" + "  ".join(passing)
	if text != _telemetry.text:
		_telemetry.text = text
		_telemetry.reset_size()
		_map.position.y = _telemetry.position.y + _telemetry.get_minimum_size().y + 8.0
		_plan_view.position.y = _map.position.y
	var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
	var busy := robot.is_working()
	if _pending != "" and not busy:   # the arm gave up before it took effect (blocked, missed its hold)
		_worked.erase(_pending)
		_pending = ""
	if not busy:   # (at work, the arm's work keeps the head on it)
		robot.aim = tunnel.to_global(tunnel.target_point(target)) if target != "" else Vector3.INF
	robot.carry("tape" if sim.world.is_flag("robot.has_tape") else "")
	# No prompt while the arm works, nor for what is done (a locked thing keeps it: E gets its line).
	var hint := ""
	if target != "" and not busy and not _is_done(target) and sim.locks.state(target) != Locks.DONE:
		hint = "%s %s" % [InputHints.verb("interact"), tr("robot.target.%s" % target)]
	if sim.robot_in_k and hint == "" and not busy and (sim.repeaters_left > 0 or _near_repeater()):
		hint = InputHints.format(tr("robot.repeater_pick" if _near_repeater() else "robot.repeater_drop"))
	if sim.world.is_flag("lab.playing"):
		var needs := float((sim.mission_data()["k_network"]["video"] as Dictionary).get("needs", 90.0))
		var got := float(sim.world.flag("lab.received")) if sim.world.flag("lab.received") != null else 0.0
		var steady := _strength >= float(sim.mission_data()["k_network"]["video"].get("min_signal", 0.35))
		hint = tr("robot.video") % int(clampf(got / needs, 0.0, 1.0) * 100.0) if steady else tr("robot.video_weak")
	if hint != _hint.text:
		_hint.text = hint
		_hint.size = Vector2.ZERO   # (the plate fits the words)
	_hint.visible = hint != ""
	_motor_sound(robot, dead)
	if _map:
		_map.visible = (sim.robot_in_k or (not sim.knet.is_empty() and robot.global_position.y < tunnel.global_position.y - 1.0)) \
			and not Condition.evaluate(sim.mission_data().get("map_hidden_when", false), sim)   # (a slide on the wall: PLAYTEST 03 n4 #5)
		if _map.visible:
			_map.queue_redraw()
	_update_plan(robot, delta)
	if focused:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif _notifier.is_on_screen():
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_idle_timer = 0.5   # 2 fps standby picture
			_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Its keys at the foot of the screen (playtest 03: a new driver had only "[Q] leave" to go on).
func controls_hint() -> String:
	return InputHints.format(tr("ui.robot_controls"))
