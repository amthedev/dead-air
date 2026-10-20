extends Node
## Keeps the recorded voices up to date from the server, so a take the admin chose (DEAD AIR
## dublagem server) plays in the game without anyone downloading an update (Allan). After the player
## logs in, this asks the server which chosen lines exist and when each changed (/api/voices),
## downloads the ones that are new or newer than what is on disk (/api/voices/<line_id>) into
## user://voice/<locale>/, and remembers what it has in a small manifest. VoiceLines looks there
## first, then in the build.
##
## Only a logged-in buyer can pull them (the request carries the licence key + session; the server
## checks it). Nothing here blocks the game: it runs in the background and each take starts playing
## the moment it has arrived.

const DIR := "user://voice"
const MANIFEST := "user://voice/manifest.json"
const STAMP_SLACK := 1.0   # s: the server rounds a take's stamp (to the ms) where the bundle keeps it whole
const BUNDLE := "res://data/voice_bundle.json"   # the takes the game carries (tools/import_server_voices.py)
const LOCALE := "pt_BR"   # the recorded language (VoiceLines.ORIGINAL)

var _have: Dictionary = {}   # line_id -> the `updated` stamp of the file on disk
var _busy: bool = false
const RESYNC := 120.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/" + LOCALE)
	_have = _read_manifest()
	_drop_bundled()   # (offline too: no sign-in needed to stop a raw copy playing over a cleaned one)
	# Sync once the player is signed in (the licence session is what the server checks).
	if License.session != "":
		sync()
	License.signed_in.connect(func(_user: String) -> void: sync())
	# And again every RESYNC seconds while playing: a take the admin picks ("usar" on the panel)
	# reaches the game in a couple of minutes, without leaving it (Allan, 18/10).
	var timer := Timer.new()
	timer.wait_time = RESYNC
	timer.autostart = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(sync)
	add_child(timer)


## Pull the manifest and download any chosen line that is new or has changed. Safe to call again; it
## does nothing while a sync is already running.
func sync() -> void:
	if _busy or License.session == "":
		return
	_busy = true
	_run_sync()


func _run_sync() -> void:
	var manifest: Variant = await _get_json("/api/voices")
	if manifest is Dictionary and (manifest as Dictionary).has("lines"):
		var lines: Dictionary = manifest["lines"]
		var bundle := _bundle()
		for line_id: String in lines:
			var stamp := float(lines[line_id])
			if float(bundle.get(line_id, -1.0)) + STAMP_SLACK >= stamp:
				# The game carries this very take, cleaned and levelled (tools/import_server_voices.py):
				# a raw download would play over it, quiet; one fetched before the update goes.
				_drop(line_id)
				continue
			if float(_have.get(line_id, -1.0)) >= stamp:
				continue   # already have this take (or a newer one)
			if await _download(line_id):
				_have[line_id] = stamp
				_write_manifest()   # saved per file: a sync cut short keeps what it already got
	_busy = false


## The server takes the game was built with ({line_id: the take's stamp}).
func _bundle() -> Dictionary:
	if not FileAccess.file_exists(BUNDLE):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLE))
	return d if d is Dictionary else {}


## The downloaded copies of takes the game already carries cleaned up (a copy no newer than the
## bundled take, or one whose stamp was never recorded): gone, so the bundled one plays.
func _drop_bundled() -> void:
	var bundle := _bundle()
	var dir := DirAccess.open(DIR + "/" + LOCALE)
	if dir == null:
		return
	for file in dir.get_files():
		var line_id := file.get_basename()
		if bundle.has(line_id) and float(_have.get(line_id, -1.0)) <= float(bundle[line_id]) + STAMP_SLACK:
			_drop(line_id)


## Forgets a downloaded take (the bundled one is that take, treated).
func _drop(line_id: String) -> void:
	var path := "%s/%s/%s.wav" % [DIR, LOCALE, line_id]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if _have.has(line_id):
		_have.erase(line_id)
		_write_manifest()


## Downloads one chosen take to user://voice/<locale>/<line_id>.wav; true when it lands.
func _download(line_id: String) -> bool:
	var http := HTTPRequest.new()
	add_child(http)
	var ok := false
	var err := http.request(_url("/api/voices/" + line_id))
	if err == OK:
		var res: Array = await http.request_completed
		var code := int(res[1])
		var body: PackedByteArray = res[3]
		if code == 200 and not body.is_empty():
			var path := "%s/%s/%s.wav" % [DIR, LOCALE, line_id]
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f:
				f.store_buffer(body)
				f.close()
				ok = true
	http.queue_free()
	return ok


## The newest build the admin published (version, notes, url), or {} — for the update screen.
func latest_update() -> Dictionary:
	var feed: Variant = await _get_json("/api/update")
	return feed if feed is Dictionary else {}


# ---------------------------------------------------------------- http / disk
func _url(path: String) -> String:
	# the licence key + session go in the query, as the server's _licensed expects
	return "%s%s?key=%s&session=%s" % [License.server, path,
		License.key.uri_encode(), License.session.uri_encode()]


func _get_json(path: String) -> Variant:
	var http := HTTPRequest.new()
	add_child(http)
	var out: Variant = null
	if http.request(_url(path)) == OK:
		var res: Array = await http.request_completed
		if int(res[1]) == 200:
			var body := (res[3] as PackedByteArray).get_string_from_utf8()
			out = JSON.parse_string(body)
	http.queue_free()
	return out


func _read_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return d if d is Dictionary else {}


func _write_manifest() -> void:
	var f := FileAccess.open(MANIFEST, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_have))
		f.close()
