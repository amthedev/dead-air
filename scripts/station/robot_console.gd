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
	_hint = UiTheme.label("", 26, Color(0.95, 0.97, 0.95))
	_hint.position = Vector2(14, 390)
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


## Called by the station once the tunnel, the lift and the robot exist: the feed (sharing the
## station's world) renders it from the robot's camera mount.
func attach(p_tunnel: TunnelSet, p_lift: AnimatableBody3D) -> void:
	tunnel = p_tunnel
	lift = p_lift
	_feed_cam = Camera3D.new()
	_feed_cam.cull_mask = PlayerBody.others_mask()   # it sees the operator whole, head and all
	_feed_cam.fov = 70.0
	_feed_cam.near = 0.05
	_feed_cam.current = true
	_feed.viewport.add_child(_feed_cam)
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
	if lift_state == "up" and robot_on_lift():
		_move_lift("lowering")


func on_focus_exited() -> void:
	super.on_focus_exited()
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
		_lift_motor = AudioDirector.loop_3d("motor", lift, "SFX", -80.0)
		_lift_motor.autoplay = false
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
		"light": r.light_mode == "lamp", "light_mode": r.light_mode, "trail": trail, "lift": "down" if lift_state in ["down", "lowering"] else "up"}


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


## Both hands on the drive levers, which move with the sticks (tank steering).
func hand_targets(_cam: Transform3D) -> Dictionary:
	if _levers.size() < 2 or _levers[0] == null or _levers[1] == null:
		return {}
	return {"left": grip_point(_levers[0]), "right": grip_point(_levers[1])}


func wants_movement_input() -> bool:
	return true


func focus_input(event: InputEvent) -> bool:
	var robot := tunnel.robot
	if event.is_action_pressed("robot_light"):
		# Headlight → infrared (night vision on the feed) → off.
		robot.set_light({"off": "lamp", "lamp": "ir", "ir": "off"}[robot.light_mode])
		Sim.intent({"type": "robot.state", "light": robot.light_mode == "lamp", "infrared": robot.light_mode == "ir"})
		AudioDirector.play_sfx("click", -10.0)
		return true
	if event.is_action_pressed("robot_return"):
		# R again cancels the trip home (Allan: when it got stuck there was no way to stop it).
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


## The arm does the work you see (Allan): the robot drives up to the thing, then the jaws turn the
## valve's wheel, swing VS-N1's cover open, lift the inspection shutter, take the master tape.
func _work(target: String) -> void:
	var robot := tunnel.robot
	var t := tunnel
	match target:
		"valve_v3":
			robot.approach(t.wheel_centre(), func() -> void:
				robot.crank(t.wheel_centre(), t.wheel_axis(), 0.15, 4, 120.0, func(deg: float) -> void: t.wheel_angle += deg))
		"junction_vs_n1":
			robot.approach(t.cover_latch(0.0), func() -> void:
				robot.pull(func(k: float) -> Vector3: return t.cover_latch(TunnelSet.COVER_OPEN * k),
					func(k: float) -> void: t.cover_angle = TunnelSet.COVER_OPEN * k, 1.3))
		"inspection_port":
			robot.approach(t.shutter_handle(0.0), func() -> void:
				robot.pull(func(k: float) -> Vector3: return t.shutter_handle(TunnelSet.SHUTTER_PULLED * k),
					func(k: float) -> void: t.shutter_lift = TunnelSet.SHUTTER_PULLED * k, 0.9))
		"lab_tape":   # the jaws take the master tape off the desk and keep it
			robot.approach(tunnel.to_global(_target_point(target)), func() -> void: robot.pick("tape", Callable(), true))
		_:
			robot.approach(tunnel.to_global(_target_point(target)), robot.reach)


## E: work what is in front (the arm reaches for it; the master tape it takes and keeps).
func _interact_action() -> void:
	var robot := tunnel.robot
	var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
	if target != "" and _strength > 0.05:
		var result := Sim.intent({"type": "robot.interact", "target": target})
		if result.get("ok", false):
			AudioDirector.play_sfx("relay", -6.0, 0.7)
			_work(target)
		elif str(result.get("line", "")) != "":   # locked or already done (data/locks.json): nothing moves
			_refuse(target, result)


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
	if focused and not dead and _strength > 0.05 and not robot.returning and not robot.carried:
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
	var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
	robot.aim = tunnel.to_global(_target_point(target)) if target != "" else Vector3.INF
	robot.carry("tape" if sim.world.is_flag("robot.has_tape") else "")
	_hint.text = ("%s %s" % [InputHints.verb("interact"), tr("robot.target.%s" % target)]) if target != "" else ""
	if sim.robot_in_k and _hint.text == "" and (sim.repeaters_left > 0 or _near_repeater()):
		_hint.text = InputHints.format(tr("robot.repeater_pick" if _near_repeater() else "robot.repeater_drop"))
	if sim.world.is_flag("lab.playing"):
		var needs := float((sim.mission_data()["k_network"]["video"] as Dictionary).get("needs", 90.0))
		var got := float(sim.world.flag("lab.received")) if sim.world.flag("lab.received") != null else 0.0
		var steady := _strength >= float(sim.mission_data()["k_network"]["video"].get("min_signal", 0.35))
		_hint.text = tr("robot.video") % int(clampf(got / needs, 0.0, 1.0) * 100.0) if steady else tr("robot.video_weak")
	if _map:
		_map.visible = sim.robot_in_k or (not sim.knet.is_empty() and robot.global_position.y < tunnel.global_position.y - 1.0)
		if _map.visible:
			_map.queue_redraw()
	if focused:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif _notifier.is_on_screen():
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_idle_timer = 0.5   # 2 fps standby picture
			_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Where a robot target is, in the tunnel's space (the head tilts to look at it).
func _target_point(id: String) -> Vector3:
	match id:
		"valve_v3":   # the handwheel, standing out from the wall
			return TunnelSet.VALVE
		"junction_vs_n1":
			return TunnelSet.JUNCTION
		"inspection_port":
			return TunnelSet.PORT
		"sala_k_rack":
			return TunnelSet.K_RACK
		"sala_k_fuse":   # the fuse box on Sala K's south wall (0.7–1.26 m), not the interaction point
			return Vector3(TunnelSet.K_FUSE.x, 0.98, -14.8)
		"k_duct_grate":
			return TunnelSet.GRATE_POINT
		"k_ramp_gate":
			return TunnelSet.RAMP_GATE_POINT
	if tunnel.line_k:
		var t: Array = (tunnel.line_k.data.get("targets", {}) as Dictionary).get(id, [])
		if t.size() == 3:
			return Vector3(float(t[0]), float(t[1]), float(t[2]))
	return Vector3.INF


## Its keys at the foot of the screen (playtest 03: a new driver had only "[Q] leave" to go on).
func controls_hint() -> String:
	return InputHints.format(tr("ui.robot_controls"))
