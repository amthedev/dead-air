extends Node
## Every error the engine or a script raises in a player's game goes to our server (/api/report), with
## the system, the graphics card, who and the last lines of the log, to be read on the admin panel
## (aladim → Erros). Nothing to find in a folder on the player's computer (Allan, 18/10). Each distinct
## error once per run, at most MAX_SENT a run; never from the editor, tests or dev tools.
## The launcher also sends the game's log when the game dies as it opens (ContentPack).

const MAX_SENT := 20
const LOG_TAIL := 60000   # bytes of the log sent along

var _seen := {}
var _sent := 0
var _queue: Array[Dictionary] = []
var _http: HTTPRequest
var _logger: _Catcher


## Godot calls this from any thread on every error: it only notes them; the main thread sends.
class _Catcher extends Logger:
	var owner_ref: WeakRef

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtrace: Array[ScriptBacktrace]) -> void:
		var o: Node = owner_ref.get_ref()
		if o == null:
			return
		var kind := "script" if error_type == ERROR_TYPE_SCRIPT else ("warning" if error_type == ERROR_TYPE_WARNING else "error")
		if kind == "warning":
			return
		var trace := ""
		for bt in script_backtrace:
			trace += bt.format()
		o.call_deferred("_note", "%s: %s %s (%s:%d %s)\n%s" % [kind, rationale if rationale != "" else code, code if rationale != "" else "", file, line, function, trace])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not enabled():
		return
	_logger = _Catcher.new()
	_logger.owner_ref = weakref(self)
	OS.add_logger(_logger)


func _exit_tree() -> void:
	if _logger:
		OS.remove_logger(_logger)


## A player's game (an exported build), not the editor, the tests or a dev tool.
static func enabled() -> bool:
	return not OS.has_feature("editor") and not OS.is_debug_build() or OS.get_environment("DEAD_AIR_REPORT") == "1"


func _note(text: String) -> void:
	var first := text.get_slice("\n", 0)
	if _seen.has(first) or _sent >= MAX_SENT:
		return
	_seen[first] = true
	_sent += 1
	send("error", text)


## Sends one report (also used by the launcher: kind "crash").
func send(kind: String, message: String, log_text: String = "") -> void:
	_queue.append({"kind": kind, "message": message.left(4000),
		"log": log_text if log_text != "" else log_tail(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"gpu": "%s · %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()],
		"user": License.user, "device": License.device_id()})
	if _http == null:
		_pump()


func _pump() -> void:
	while not _queue.is_empty():
		var body: Dictionary = _queue.pop_front()
		_http = HTTPRequest.new()
		_http.timeout = 20.0
		add_child(_http)
		if _http.request(License.server + "/api/report", PackedStringArray(["Content-Type: application/json"]),
				HTTPClient.METHOD_POST, JSON.stringify(body)) == OK:
			await _http.request_completed
		_http.queue_free()
	_http = null


## The last part of this run's log (user://logs/godot.log).
static func log_tail(path: String = "user://logs/godot.log") -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var size := f.get_length()
	f.seek(maxi(0, size - LOG_TAIL))
	return f.get_buffer(mini(size, LOG_TAIL)).get_string_from_utf8()


## Waits (up to `seconds`) for what is queued to reach the server: before the launcher quits.
func flush(seconds: float = 6.0) -> void:
	var t := 0.0
	while (_http != null or not _queue.is_empty()) and t < seconds:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
