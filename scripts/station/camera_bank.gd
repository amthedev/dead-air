class_name CameraBank
extends Console
## The three city cameras (MISSION_01 §4). Each CRT shows a CitySet rendered in its own world,
## throttled to CCTV frame rates. Clicking a screen leans in on it. Watching a live feed for a
## couple of seconds records what it shows as a signal on the board.

const MODEL := preload("res://assets/models/articulated/camera_bank.scn")
const STICK_LEAN := 16.0   # degrees the joystick tips forward while leaning in on a feed
## The view leans in (or back out) once the stick is this far through its throw, with a click of
## its detent: the hand moves the stick and the stick moves the view, not the other way round.
const STICK_GATE := 0.7
const STICK_DRIVE := {"vmax": 110.0, "amax": 900.0}   # degrees: a thumb-sized stick, pushed briskly
const STICK_RETURN := {"vmax": 220.0, "amax": 2400.0}  # its centring spring throws it back faster
const FEED_SIZE := Vector2(0.235, 0.188)
const FEEDS := [
	{"id": "cam01", "x": -0.325, "set": "bridge", "label": "CAM-01", "place": "cam.place.cam01", "signal": "S02", "quality": 0.82},
	{"id": "cam02", "x": 0.0, "set": "yard", "label": "CAM-02", "place": "cam.place.cam02", "signal": "S07", "quality": 0.68},
	{"id": "cam03", "x": 0.325, "set": "metro", "label": "CAM-03", "place": "cam.place.cam03", "signal": "", "quality": 0.6},
]
## Chapter 3: the Hospital Central camera on Rua Aurora. Its frames are chosen by the Simulation
## (`feed_frame`): watching one for two seconds records that frame as a clip.
const CAM04 := {"id": "cam04", "x": -0.325, "set": "aurora", "label": "CAM-04", "place": "cam.place.cam04", "signal": "", "quality": 0.74}
const GLITCH := 0.35   # seconds of torn picture when the feed jumps between versions
## Chapter 5: CAM-03 shows the radio room itself, from the security camera in its corner (station
## coordinates), live, through line K: the operator sees himself from behind.
const STATION_EYE := {"id": "cam03", "x": 0.325, "set": "station_eye", "label": "CAM-03", "place": "cam.place.station", "signal": "", "quality": 0.7}
const EYE_AT := Vector3(3.48, 2.36, -1.7)
const EYE_LOOK := Vector3(-0.4, 0.9, -6.6)

var _feeds: Array[Dictionary] = []
var _zoom: int = -1
var _want: int = -1     # the feed clicked: the view goes there once the stick has been pushed over
var _meters: Array[Gauge] = []
var _watch: Array[float] = [0.0, 0.0, 0.0]
var _watch_frame: Array[String] = ["", "", ""]
var _notifier: VisibleOnScreenNotifier3D
var _sync_timer: float = 0.0
var _stick: Node3D
var _anomaly_cue: bool = false   # CAM-03's picture just went wrong: show it, tear, click and say so


func _build() -> void:
	var model := instance_model(MODEL, Vector3(0, 0, 0.011))   # back kept on the wall
	_stick = joint(model, "joystick")
	add_blocker(Vector3(1.07, 1.4, 0.78), Vector3(0, 0.7, 0))
	add_interactable("console.cameras", Vector3(1.1, 0.5, 0.4), Vector3(0, 1.1, 0.35))
	focus.transform = Transform3D(Basis(), Vector3(0, 1.22, 0.95)).looking_at(Vector3(0, 1.08, 0.0), Vector3.UP)
	var feeds := feed_list(Sim.sim.mission_data() if Sim.sim else {})
	for i in feeds.size():
		var def: Dictionary = feeds[i]
		var eye: bool = def["set"] == "station_eye"
		var screen := add_fitted_screen(model, "screen_%d" % i, Vector2i(640, 480), true, eye)
		var set: CitySet
		match def["set"]:
			"station_eye":
				set = null
			"bridge":
				set = BridgeEast.new()
			"yard":
				set = RailYard.new()
			"aurora":
				set = AuroraStreet.new()
			_:
				set = LinhaNorte.new()
		if set:
			screen.viewport.add_child(set)
		else:   # the station's own world, from its corner camera, the operator's whole body in shot
			var cam := Camera3D.new()
			cam.fov = 64.0
			cam.cull_mask = PlayerBody.others_mask()
			cam.current = true
			screen.viewport.add_child(cam)
			cam.look_at_from_position(EYE_AT, EYE_LOOK, Vector3.UP)
		var overlay := _make_overlay(screen.viewport, def, i)
		var zoom := Marker3D.new()
		add_child(zoom)
		zoom.transform = Transform3D(Basis(), screen.position + screen.transform.basis.z * 0.27).looking_at(screen.position, Vector3.UP)
		_feeds.append({"def": def, "screen": screen, "set": set, "overlay": overlay, "zoom": zoom, "timer": 0.0})
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = AABB(Vector3(-0.6, 0, -0.4), Vector3(1.2, 1.5, 0.8))
	add_child(_notifier)
	# One live signal meter over each screen, two on the desk (feeds up, station load).
	for part in ["feed_0", "feed_1", "feed_2", "feeds_up", "load"]:
		_meters.append(add_fitted_gauge(model, part, Gauge.Style.VU))
	Sim.event_emitted.connect(_on_sim_event)


## When CAM-03's picture goes wrong (chapter 1's anomaly, event "cam03_anomaly_start") the bank's
## relay clicks and a note says so: its 20 seconds were missed from across the room (playtest 13/10).
## Only with the feed powered: a dark CAM-03 shows nothing, and the board's relay log is all there is.
## The cue waits for this frame's _refresh, which first puts the new picture on the screen.
func _on_sim_event(event_name: String) -> void:
	if event_name == "cam03_anomaly_start" and Sim.sim != null and Sim.sim.power.is_powered("cam03"):
		_anomaly_cue = true


## The anomaly reaches CAM-03's screen in this very frame (its city synced and drawn now, not at the
## next 0.2 s sync or CCTV frame), torn for a moment like CAM-04's jumps; then the relay behind the
## tube clicks and the note comes, never ahead of the picture (finishing inspector 14/10).
func _cue_anomaly(f: Dictionary) -> void:
	_anomaly_cue = false
	if f["set"] != null:
		(f["set"] as CitySet).sync(Sim.sim)
	f["timer"] = 0.0
	f["glitch"] = GLITCH
	AudioDirector.play_at("relay", to_global(Vector3(0.325, 1.1, -0.15)), self, 5.0, 0.85)   # heard across the room
	var station := get_tree().get_first_node_in_group("station")
	if station:
		station.note(tr("note.cam03_irregular"), 5.0)


## The three feeds on the bank this chapter (mission.json "cameras", default CAM-01..03).
static func feed_list(mission: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array = mission.get("cameras", ["cam01", "cam02", "cam03"])
	for id in ids:
		if id == "cam04":
			out.append(CAM04)
		elif id == "cam03" and bool(mission.get("cam03_station", false)):
			out.append(STATION_EYE)
			continue
		for def in FEEDS:
			if def["id"] == id:
				out.append(def)
	return out


func _make_overlay(viewport: SubViewport, def: Dictionary, index: int) -> Dictionary:
	var root := Control.new()
	root.size = Vector2(viewport.size)
	root.theme = UiTheme.screen_theme()
	viewport.add_child(root)
	var stamp := UiTheme.label("", 26, Color(0.95, 0.97, 0.95))
	stamp.position = Vector2(18, 12)
	root.add_child(stamp)
	var status := UiTheme.label("", 26, Color(0.95, 0.97, 0.95))
	status.position = Vector2(400, 12)
	status.size = Vector2(222, 40)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(status)
	var nosignal := UiTheme.label(tr("cam.no_signal"), 44, Color(0.95, 0.97, 0.95))
	nosignal.position = Vector2(0, 210)
	nosignal.size = Vector2(640, 60)
	nosignal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(nosignal)
	var click := Button.new()
	click.flat = true
	click.size = Vector2(viewport.size)
	click.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		click.add_theme_stylebox_override(state, empty)
	click.pressed.connect(func() -> void: _toggle_zoom(index))
	root.add_child(click)
	return {"stamp": stamp, "status": status, "nosignal": nosignal}


func _toggle_zoom(index: int) -> void:
	_want = -1 if _want == index else index
	reach("left", _stick, 0.9)   # the camera joystick: the view moves when it does (_step_stick)


## The stick, under the hand: pushed over (or let back to centre by its spring), and past
## STICK_GATE of its throw the detent clicks and the view goes where it was sent.
func _step_stick(delta: float) -> void:
	if _stick == null:
		_set_zoom(_want)
		return
	var leaning := _want >= 0
	# (it waits for the hand on it: Console.part_free, from the hands' own work, once it is there)
	if not has_method("part_free") or bool(call("part_free", "left", _stick)):
		_stick.set_meta("drive", STICK_DRIVE if leaning else STICK_RETURN)
		var d: Variant = (_stick.get_meta("drive_m") if _stick.has_meta("drive_m") else null)
		if d is Motion.Drive:
			var prof: Dictionary = STICK_DRIVE if leaning else STICK_RETURN
			(d as Motion.Drive).vmax = float(prof["vmax"])
			(d as Motion.Drive).amax = float(prof["amax"])
			(d as Motion.Drive).brake = float(prof["amax"])
			_stick.set_meta("drive_vmax", float(prof["vmax"]))
		drive_joint(_stick, -STICK_LEAN if leaning else 0.0, delta, 10.0)
	var through := -float(_stick.get_meta("angle", 0.0)) / STICK_LEAN
	if _want != _zoom and (through >= STICK_GATE if leaning else through <= 1.0 - STICK_GATE):
		AudioDirector.play_at("click", grip_point(_stick), self, -14.0, 1.3)
		_set_zoom(_want)


func _set_zoom(index: int) -> void:
	if index == _zoom:
		return
	_zoom = index
	var target: Marker3D = focus if _zoom < 0 else _feeds[_zoom]["zoom"]
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.refocus(target.global_transform)
		p.refresh_controls_hint()


func is_zoomed() -> bool:
	return _zoom >= 0


func controls_hint() -> String:
	return InputHints.format(tr("ui.zoom_out_feed" if _zoom >= 0 else "ui.zoom_in_feed"))


## Zoomed on a feed: its stamp (camera, day and time) and its status line are the clue, and a note
## kept off them ("NOVO SINAL" sat on the zoomed CAM-04's stamp: playtest 15/10).
const STAMP_BAND := Rect2(0, 0, 640, 84)
func hud_keep_clear() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if focused and _zoom >= 0:
		out.append(screen_rect_on_hud(_feeds[_zoom]["screen"], STAMP_BAND))
	return out


func on_focus_exited() -> void:
	_zoom = -1
	_want = -1
	super.on_focus_exited()


## {focus_exit} leaning in on a feed leans back first, as at the board and the walls.
func back_out() -> bool:
	if _zoom >= 0:
		_toggle_zoom(_zoom)
		return true
	return false


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	_step_stick(delta)
	var visible_now := _notifier.is_on_screen() or focused
	_sync_timer -= delta
	var do_sync := _sync_timer <= 0.0
	if do_sync:
		_sync_timer = 0.2
	for i in _feeds.size():
		var f: Dictionary = _feeds[i]
		var def: Dictionary = f["def"]
		var screen: ScreenSurface = f["screen"]
		var powered := sim.power.is_powered(def["id"])
		if _anomaly_cue and def["id"] == "cam03":
			_cue_anomaly(f)
		# Chapter 2: CAM-03 really hangs on feeder K (own cells): it ignores the panel and the
		# city link, refreshes only on K's 40-second pulses, and dies when K is cut.
		var k_cam: bool = def["id"] == "cam03" and bool(sim.mission_data().get("cam03_on_k", false)) and def["set"] != "station_eye"
		if k_cam:   # the monitor needs the station; the picture only needs K
			powered = sim.power.breaker_ok and sim.power.generator_on and sim.power.feeder_on["A"] \
				and not sim.world.is_flag("k.cut")
		screen.set_powered(powered)
		var quality: float = 0.0 if sim.eco_active else float(def["quality"])
		var hold: Variant = sim.world.flag("ensaio.hold")
		if sim.eco_active and def["id"] == "cam01" and hold != null and int(hold) <= 0:
			quality = float(def["quality"])   # chapter 5: during the Eco the D1 frame is the one thing on the air
		if def["id"] == "cam02":
			quality -= 0.15 * maxf(0.0, sin(Time.get_ticks_msec() / 2300.0))
		# CAM-04: no address until Teo says where he is; a burst of tearing when it jumps versions.
		var frame := sim.feed_frame(def["id"]) if def["id"] == "cam04" else ""
		if def["id"] == "cam04":
			if frame == "":
				quality = 0.0
			if frame != str(f.get("frame", "")):
				f["frame"] = frame
				f["glitch"] = GLITCH
		f["glitch"] = maxf(0.0, float(f.get("glitch", 0.0)) - delta)
		if float(f["glitch"]) > 0.0:
			quality *= 0.25
		screen.set_signal_quality(quality)
		var overlay: Dictionary = f["overlay"]
		(overlay["nosignal"] as Label).visible = quality < 0.08 and float(f.get("glitch", 0.0)) <= 0.0
		var t := sim.clock.time_s
		if f["set"] is LinhaNorte:
			t = (f["set"] as LinhaNorte).stamp_time(sim)
		if f["set"] == null and sim.world.flag("ensaio.hold") != null:
			t = sim.clock.time_s + 34.0 * 60.0   # its clock runs where the rehearsal does: ahead
		var day := int(sim.mission_data().get("day", 3)) + (1 if k_cam else 0)   # one night ahead
		var stamp := "%s %d  %s" % [tr("cam.day"), day, MissionClock.format(t, true)]
		var clip_def := sim.signals.definition(frame) if frame != "" else {}
		if clip_def.has("stamp"):   # a frame of the other version carries the stamp it arrived with
			stamp = "%s %d  %s" % [tr("cam.day"), day, str(clip_def["stamp"])]
		(overlay["stamp"] as Label).text = "%s  %s\n%s" % [def["label"], tr(def["place"]), stamp]
		(overlay["status"] as Label).text = "● REC\n%s %d%%" % [tr("cam.signal"), int(quality * 100.0)]
		if do_sync and f["set"] != null:
			(f["set"] as CitySet).sync(sim)
		# CCTV frame rate: 15 fps when leaned in, 5 fps otherwise, nothing when out of sight.
		var fps := 15.0 if _zoom == i else 5.0
		f["timer"] = float(f["timer"]) - delta
		var pulse := RecorderConsole.pulsing(sim.power.clock_time)
		if not powered or not visible_now:
			screen.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		elif k_cam:   # a held frame that jumps on each pulse
			var jump := pulse and not bool(f.get("pulse", false))
			screen.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if jump or not f.has("pulse") else SubViewport.UPDATE_DISABLED
			f["pulse"] = pulse
		elif float(f["timer"]) <= 0.0:
			f["timer"] = 1.0 / fps
			screen.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_observe(i, def, powered, delta, frame)
		_meters[i].value = quality if powered else 0.0
		_meters[i].jitter = 0.06 if powered else 0.0
	var up := 0
	for f in _feeds:
		up += 1 if sim.power.is_powered((f["def"] as Dictionary)["id"]) else 0
	_meters[3].value = float(up) / _feeds.size()
	_meters[4].value = float(sim.power.demand()) / float(sim.power.capacity) if sim.power.breaker_ok else 0.0


## Watching a feed in focus mode for two seconds records its signal (on CAM-04, the frame it shows).
func _observe(i: int, def: Dictionary, powered: bool, delta: float, frame: String = "") -> void:
	var watching := focused and powered and (_zoom == -1 or _zoom == i)
	if frame != _watch_frame[i]:
		_watch_frame[i] = frame
		_watch[i] = 0.0
	_watch[i] = _watch[i] + delta if watching else 0.0
	if _watch[i] < 2.0:
		return
	var sim := Sim.sim
	if frame != "" and sim.signals.is_defined(frame) and not sim.signals.is_discovered(frame) and sim.is_available(frame):
		Sim.intent({"type": "signal.observe", "id": frame})
	var feed_signal := str((sim.mission_data().get("camera_signals", {}) as Dictionary).get(def["id"], def["signal"]))
	if feed_signal != "" and sim.signals.is_defined(feed_signal) and not sim.signals.is_discovered(feed_signal):
		Sim.intent({"type": "signal.observe", "id": feed_signal})
	if def["id"] == "cam03" and sim.signals.is_defined("K8") and sim.is_available("K8") and not sim.signals.is_discovered("K8"):
		Sim.intent({"type": "signal.observe", "id": "K8"})   # the city link is open and CAM-03 is still on
	if def["id"] == "cam03" and sim.world.is_flag("cam03.anomaly") and sim.is_available("S13") and not sim.signals.is_discovered("S13"):
		Sim.intent({"type": "signal.observe", "id": "S13"})
