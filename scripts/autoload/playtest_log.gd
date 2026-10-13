class_name PlaytestLog
extends Node
## A record of each night played, for the people who test the game (nobody else watches them play):
## what they did and when (real and mission time), what the game refused and why, where they paused
## or left the window, the night's events and how it ended, and how the machine ran it (frame times,
## video memory, GPU, resolution, preset). One JSON per night in user://playtests/, rewritten every
## minute (so a crash keeps its last minute) and at the end. Local only: nothing is sent anywhere; the
## tester sends the files. tools/playtest_report.py reads them. Off in dev runs and headless.

const DIR := "user://playtests/"
const KEEP := 40                  # newest files kept
const WRITE_EVERY := 60.0         # seconds of real time

var _rec: Dictionary = {}
var _path: String = ""
var _start_ms: int = 0
var _since_write: float = 0.0
var _paused: bool = false
var _frames: Dictionary = {}      # frame time in ms (rounded) -> count, while the night runs
var _vram_max: float = 0.0
var _vram_left: float = 0.0
var _clock_now: float = 0.0     # the mission clock, kept here: at exit the Simulation may be gone


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not enabled():
		return
	Sim.started.connect(_begin)
	Sim.ended.connect(func(outcome: String) -> void:
		if not _rec.is_empty():
			_rec["outcome"] = outcome
			_event("ended", outcome)
			_write())
	Sim.event_emitted.connect(func(event_name: String) -> void: _event("event", event_name))


static func enabled() -> bool:
	return DisplayServer.get_name() != "headless" and not PauseMenu.dev_run()


## Called by Sim.intent with what the Simulation answered.
func intent(data: Dictionary, result: Dictionary) -> void:
	if _rec.is_empty():
		return
	var row := {"r": _real(), "t": snappedf(_clock_now, 0.1), "i": data, "ok": bool(result.get("ok", false))}
	if result.has("reason"):
		row["why"] = str(result["reason"])
	(_rec["intents"] as Array).append(row)


func _begin(sim: Simulation) -> void:
	if not _rec.is_empty():
		close("left")   # a night replaced by another (a load, a restart)
	_start_ms = Time.get_ticks_msec()
	_clock_now = sim.clock.time_s
	_frames = {}
	_vram_max = 0.0
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	_path = DIR + "%s_%s.json" % [stamp, sim.mission_id]
	var root := get_tree().root
	_rec = {
		"mission": sim.mission_id,
		"started": Time.get_datetime_string_from_system(),
		"from_save": not sim.intent_log.is_empty(),   # a night resumed from a save already has a past
		"clock_start": snappedf(sim.clock.time_s, 0.1),
		"machine": {
			"os": OS.get_name(), "os_version": OS.get_version(), "cpu": OS.get_processor_name(),
			"gpu": RenderingServer.get_video_adapter_name(), "gpu_vendor": RenderingServer.get_video_adapter_vendor(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y], "window": [root.size.x, root.size.y],
			"quality": str(Settings.get_value("video/quality")), "render_scale": float(Settings.get_value("video/render_scale")),
			"vsync": bool(Settings.get_value("video/vsync")), "fullscreen": bool(Settings.get_value("video/fullscreen")),
			"locale": TranslationServer.get_locale(), "steam_deck": OS.get_environment("SteamDeck") == "1",
		},
		"intents": [], "events": [], "outcome": "",
	}
	_write()


func _process(delta: float) -> void:
	if _rec.is_empty():
		return
	if Sim.sim:
		_clock_now = Sim.sim.clock.time_s
	var paused := get_tree().paused
	if paused != _paused:
		_paused = paused
		_event("pause" if paused else "resume", "")
	if not paused:
		var ms := int(round(delta * 1000.0))
		_frames[ms] = int(_frames.get(ms, 0)) + 1
		_vram_left -= delta
		if _vram_left <= 0.0:
			_vram_left = 5.0
			_vram_max = maxf(_vram_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6)
	_since_write += delta
	if _since_write >= WRITE_EVERY:
		_write()


func _notification(what: int) -> void:
	if _rec.is_empty():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_event("focus_out", "")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_event("focus_in", "")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		close("quit")


## The night is left unfinished (back to the menu, the game closed, another night begun).
func close(how: String) -> void:
	if _rec.is_empty():
		return
	if str(_rec["outcome"]) == "":
		_event(how, "")
	_write()
	_rec = {}


func _event(kind: String, what: String) -> void:
	if not _rec.is_empty():
		(_rec["events"] as Array).append({"r": _real(), "t": snappedf(_clock_now, 0.1), "e": kind, "v": what})


func _real() -> float:
	return snappedf((Time.get_ticks_msec() - _start_ms) / 1000.0, 0.1)


func _write() -> void:
	_since_write = 0.0
	var n := 0
	var total := 0.0
	var worst := 0
	for ms in _frames:
		n += int(_frames[ms])
		total += float(ms) * int(_frames[ms])
		worst = maxi(worst, int(ms))
	var slow := 0   # frames slower than 33 ms (under 30 fps)
	for ms in _frames:
		if int(ms) > 33:
			slow += int(_frames[ms])
	_rec["real_seconds"] = _real()
	_rec["clock_end"] = snappedf(_clock_now, 0.1)
	_rec["perf"] = {"frames": n, "avg_ms": snappedf(total / maxf(n, 1), 0.01), "worst_ms": worst,
		"slow_frames": slow, "video_mem_max_mb": roundf(_vram_max), "frame_ms_counts": _frames}
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_rec, "\t"))
		f.close()
	_prune()


func _prune() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.ends_with(".json"))
	files.sort()
	while files.size() > KEEP:
		DirAccess.remove_absolute(DIR + str(files.pop_front()))
