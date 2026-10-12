class_name RobotConsole
extends Console
## Remote control of the maintenance robot (MISSION_01 §8). The CRT shows the robot's camera in
## the service tunnel; while focused, WASD/left stick drive it, L toggles the headlight, E acts on
## what is in front, R sends it back along its trail. Signal and battery come from RobotModel.

const MODEL := preload("res://assets/models/station/robot_console.glb")

var tunnel: TunnelSet
var _feed: ScreenSurface
var _telemetry: Label
var _hint: Label
var _lost: Label
var _strength: float = 1.0
var _valve_turn: float = 0.0
var _notifier: VisibleOnScreenNotifier3D
var _idle_timer: float = 0.0
var _signal_dial: Gauge
var _battery_dial: Gauge


func _build() -> void:
	var model := instance_model(MODEL)
	add_blocker(Vector3(1.25, 1.2, 0.78), Vector3(0, 0.6, 0))
	add_interactable("console.robot", Vector3(1.2, 0.6, 0.4), Vector3(0, 1.0, 0.3))
	_feed = fit_screen(model, Vector2(-0.059, 1.0), Vector2(0.36, 0.25), Vector2i(640, 444), true)
	var verts := _local_vertices(model)
	_signal_dial = add_gauge(verts, Vector2(-0.436, 1.084), Vector2(0.106, 0.1), Gauge.Style.VU, true)
	_battery_dial = add_gauge(verts, Vector2(-0.436, 0.918), Vector2(0.106, 0.1), Gauge.Style.VU, true)
	focus.transform = Transform3D(Basis(), Vector3(-0.06, 1.3, 0.62)).looking_at(Vector3(-0.06, 1.0, 0.0), Vector3.UP)
	_feed.set_corner_radius.call_deferred(0.12)
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = AABB(Vector3(-0.65, 0, -0.4), Vector3(1.3, 1.3, 0.8))
	add_child(_notifier)
	tunnel = TunnelSet.new()
	_feed.viewport.add_child(tunnel)
	var root := Control.new()
	root.size = Vector2(_feed.viewport.size)
	root.theme = UiTheme.screen_theme()
	_feed.viewport.add_child(root)
	_telemetry = UiTheme.label("", 24, Color(0.95, 0.97, 0.95))
	_telemetry.position = Vector2(14, 8)
	root.add_child(_telemetry)
	_hint = UiTheme.label("", 26, Color(0.95, 0.97, 0.95))
	_hint.position = Vector2(14, 390)
	root.add_child(_hint)
	_lost = UiTheme.label(tr("robot.lost"), 40, Color(0.95, 0.97, 0.95))
	_lost.position = Vector2(0, 200)
	_lost.size = Vector2(640, 50)
	_lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_lost)


## Save/load: where the robot is, its trail home and its headlight.
func get_state() -> Dictionary:
	var r := tunnel.robot
	var trail: Array = []
	for p in r._trail:
		trail.append([p.x, p.y, p.z])
	return {"pos": [r.global_position.x, r.global_position.y, r.global_position.z], "yaw": r.rotation.y,
		"light": r.headlight.visible, "trail": trail}


func set_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var r := tunnel.robot
	var p: Array = state["pos"]
	r.stop()
	r.returning = false
	r.global_position = Vector3(p[0], p[1], p[2])
	r.rotation.y = float(state["yaw"])
	r.headlight.visible = bool(state.get("light", false))
	r._trail = PackedVector3Array()
	for t in state.get("trail", []):
		r._trail.append(Vector3(t[0], t[1], t[2]))
	Sim.intent({"type": "robot.state", "light": r.headlight.visible, "moving": false})


func wants_movement_input() -> bool:
	return true


func focus_input(event: InputEvent) -> bool:
	var robot := tunnel.robot
	if event.is_action_pressed("robot_light"):
		robot.headlight.visible = not robot.headlight.visible
		Sim.intent({"type": "robot.state", "light": robot.headlight.visible})
		AudioDirector.play_sfx("click", -10.0)
		return true
	if event.is_action_pressed("robot_return"):
		robot.start_return()
		return true
	if event.is_action_pressed("interact") and not event is InputEventMouseButton:
		var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
		if target != "" and _strength > 0.05:
			var result := Sim.intent({"type": "robot.interact", "target": target})
			if result.get("ok", false):
				AudioDirector.play_sfx("relay", -6.0, 0.7)
				robot.reach()
				if target == "valve_v3":
					_valve_turn = 2.0
		return true
	return false


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var robot := tunnel.robot
	var info := tunnel.path_info(robot.global_position)
	_strength = RobotModel.signal_strength(float(info[0]), int(info[1]), sim.eco_active)
	var dead := sim.robot.is_dead()
	var docked := robot.global_position.distance_to(TunnelSet.DOCK) < 1.0
	if focused and not dead and _strength > 0.05 and not robot.returning:
		var drive := Input.get_axis("move_back", "move_forward")
		var turn := Input.get_axis("move_left", "move_right")
		robot.command(drive, turn, RobotModel.latency(_strength))
	elif not robot.returning:
		robot.command(0.0, 0.0, 0.0)
	if dead or _strength <= 0.05:
		robot.stop()
	var moving := robot.is_moving()
	if moving != sim.robot.moving or docked != sim.robot.docked:
		Sim.intent({"type": "robot.state", "moving": moving, "docked": docked})
	_feed.set_signal_quality(_strength)
	_signal_dial.value = _strength if not dead else 0.0
	_signal_dial.jitter = 0.05 * (1.0 - _strength)
	_battery_dial.value = sim.robot.battery / 100.0
	_lost.visible = _strength <= 0.05 or dead
	_lost.text = tr("robot.battery_dead") if dead else tr("robot.lost")
	_telemetry.text = "%s  %s %d%%  %s %d%%  %.0f m" % [tr("robot.title"), tr("robot.battery"),
		int(sim.robot.battery), tr("cam.signal"), int(_strength * 100.0), float(info[0])]
	if docked and sim.power.is_powered("robot_charger"):
		_telemetry.text += "  " + tr("robot.charging")
	var target := tunnel.target_near(robot.global_position, -robot.global_transform.basis.z)
	_hint.text = ("%s %s" % [InputHints.verb("interact"), tr("robot.target.%s" % target)]) if target != "" else ""
	if _valve_turn > 0.0:
		_valve_turn -= delta
		tunnel.valve_wheel.rotation_degrees.x = sin(_valve_turn * 40.0) * 1.5 * minf(_valve_turn, 1.0)
	if focused:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif _notifier.is_on_screen():
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_idle_timer = 0.5   # 2 fps standby picture
			_feed.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_feed.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
