class_name RecorderConsole
extends Console
## Load chart recorder (CHAPTER_02 §2.1), in the radio room beside the main radio. Three pens draw
## the current of the station's feeders over the last 40 minutes: A (station), B (city link) and a
## third pen that is on no drawing. The third pen jumps every 40 s, with the CAM-03 refresh.
## It hangs on feeder A itself ("recorder" load): when A or the breaker drops, the chart has a gap.
##
## Watching it records signals: K2 after a minute with the phantom load on the paper, K8 when the
## city link is open and the third pen keeps going.

const WINDOW := 2400.0         # game seconds shown across the chart
const PULSE_PERIOD := 40.0
const PULSE_WIDTH := 2.0
const K2_WATCH := 60.0         # game seconds of watching before K2 is recorded
const K8_WATCH := 10.0

var _chart: StripChart
var _status: Label
var _watch: float = 0.0
var _b_watch: float = 0.0


func _build() -> void:
	power_load = "recorder"
	# A monitor on a narrow electrical cabinet (both CC0, Poly Haven), like the power room's.
	var cabinet := Kit.scene("utility_box_01").instantiate() as Node3D
	add_child(cabinet)
	align_model(cabinet, -0.2, 0.0)
	var screen := add_tv(Vector3(0, 1.12, -0.12))
	add_blocker(Vector3(0.55, 1.55, 0.45), Vector3(0, 0.77, 0.0))
	add_interactable("console.recorder", Vector3(0.6, 0.6, 0.4), Vector3(0, 1.25, 0.2))
	focus.transform = Transform3D(Basis(), screen.position + Vector3(0, 0.03, 0.42)).looking_at(screen.position, Vector3.UP)
	var root := UiTheme.screen_root(screens[0].viewport)
	var title := UiTheme.label(tr("recorder.title"), 24, UiTheme.PHOSPHOR_DIM)
	title.position = Vector2(14, 6)
	root.add_child(title)
	_chart = StripChart.new()
	_chart.position = Vector2(10, 40)
	_chart.size = Vector2(620, 390)
	root.add_child(_chart)
	_status = UiTheme.label("", 20, UiTheme.PHOSPHOR_DIM)
	_status.position = Vector2(14, 440)
	root.add_child(_status)


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var p := sim.power
	_chart.now = p.clock_time
	_chart.history = p.history
	_chart.live = {"A": p.feeder_load("A"), "B": p.feeder_load("B"), "K": p.feeder_load("K")}
	_chart.recording = p.is_powered("recorder")
	_chart.queue_redraw()
	_status.text = "%s  ·  %s" % [MissionClock.format(sim.clock.time_s), tr("recorder.scale")]
	if not focused or not _chart.recording:
		_watch = 0.0
		_b_watch = 0.0
		return
	var game_dt := delta * sim.clock.scale
	_watch += game_dt
	if _watch >= K2_WATCH and sim.is_available("K2") and not sim.signals.is_discovered("K2"):
		Sim.intent({"type": "signal.observe", "id": "K2"})
	_b_watch = _b_watch + game_dt if sim.is_available("K8") else 0.0
	if _b_watch >= K8_WATCH and not sim.signals.is_discovered("K8"):
		Sim.intent({"type": "signal.observe", "id": "K8"})


## True while the third pen is in one of its 40-second jumps (shared with the CAM-03 refresh).
static func pulsing(t: float) -> bool:
	return fmod(t, PULSE_PERIOD) < PULSE_WIDTH


## The paper: three lanes, time running right to left, minute ticks and hh:mm marks.
class StripChart:
	extends Control

	const LANES := ["A", "B", "K"]
	const INK := {"A": Color(0.45, 1.0, 0.62), "B": Color(1.0, 0.7, 0.28), "K": Color(0.82, 0.86, 1.0)}
	const FULL_SCALE := 12.0

	var now: float = 0.0
	var history: Array = []
	var live: Dictionary = {}
	var recording: bool = true

	func _draw() -> void:
		var lane_h := size.y / 3.0
		var grid := Color(0.2, 0.55, 0.32, 0.25)
		for i in 3:
			var top := i * lane_h
			draw_rect(Rect2(Vector2(0, top + 2), Vector2(size.x, lane_h - 4)), Color(0.02, 0.06, 0.04, 0.6))
			for u in [0.25, 0.5, 0.75]:
				var y: float = top + lane_h - 6 - u * (lane_h - 12)
				draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)
		# Minute ticks; hh:mm every 10 minutes.
		var font := UiTheme.mono()
		var minute := floorf(now / 60.0) * 60.0
		while minute > now - WINDOW:
			var x := _x(minute)
			var ten := int(minute / 60.0) % 10 == 0
			draw_line(Vector2(x, 0), Vector2(x, size.y), grid if not ten else Color(0.2, 0.55, 0.32, 0.5), 1.0)
			if ten:
				draw_string(font, Vector2(x + 3, size.y - 4), MissionClock.format(_clock_of(minute)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiTheme.PHOSPHOR_DIM)
			minute -= 60.0
		for i in 3:
			var lane: String = LANES[i]
			var top := i * lane_h
			draw_string(font, Vector2(6, top + 22), tr("recorder.lane_%s" % lane.to_lower()), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK[lane].darkened(0.25))
			_trace(lane, top, lane_h)

	## Clock time of a recorder timestamp (the recorder counts from the mission start).
	func _clock_of(t: float) -> float:
		return Sim.sim.clock.time_s - (now - t) if Sim.sim else t

	func _x(t: float) -> float:
		return size.x - (now - t) / WINDOW * size.x

	func _y(lane_top: float, lane_h: float, units: float) -> float:
		return lane_top + lane_h - 6 - clampf(units / FULL_SCALE, 0.0, 1.0) * (lane_h - 12)

	func _trace(lane: String, top: float, lane_h: float) -> void:
		var points := PackedVector2Array()
		var last_t := -INF
		var segments: Array[PackedVector2Array] = []
		var samples: Array = history.duplicate()
		if recording:
			samples.append({"t": now, lane: live.get(lane, 0)})
		for row in samples:
			var t := float(row["t"])
			if t < now - WINDOW:
				continue
			if t - last_t > 45.0 and not points.is_empty():   # the recorder was dark: a gap
				segments.append(points)
				points = PackedVector2Array()
			var u := float(row.get(lane, 0))
			if not points.is_empty():
				points.append(Vector2(_x(t), points[points.size() - 1].y))   # pen holds, then steps
			points.append(Vector2(_x(t), _y(top, lane_h, u)))
			if lane == "K" and u > 0.0:
				_pulses(points, last_t, t, top, lane_h, u)
			last_t = t
		segments.append(points)
		for seg in segments:
			if seg.size() >= 2:
				draw_polyline(seg, INK[lane], 2.0, true)

	## K's jumps every 40 s between two samples, drawn as narrow spikes over its level.
	func _pulses(points: PackedVector2Array, from_t: float, to_t: float, top: float, lane_h: float, u: float) -> void:
		if from_t == -INF:
			return
		var base := points[points.size() - 1]
		var t := ceilf(from_t / PULSE_PERIOD) * PULSE_PERIOD
		while t < to_t:
			var x := _x(t)
			var peak := _y(top, lane_h, u + 2.5)
			draw_line(Vector2(x, base.y), Vector2(x + 1.5, peak), INK["K"], 1.5, true)
			draw_line(Vector2(x + 1.5, peak), Vector2(x + 3.0, base.y), INK["K"], 1.5, true)
			t += PULSE_PERIOD
