class_name ContentPack
extends Node
## The game itself, downloaded by the launcher (Allan, 17/10: itch.io takes 1 GB a file and the game
## is 1.6 GB). What itch.io sells is the launcher: the engine and a small pack with the licence
## screen. After login it asks the server where the game's pack is (/api/content, only for a live
## licence), downloads it once into user://content/, checks its size and hash, and opens the game:
## the same program again with the downloaded pack as its main pack (--main-pack), the licence
## session handed over so nobody logs in twice. (Mounting the pack into the launcher itself does not
## work: its autoloads compile the station's scripts at start, whose models are only in the pack.)
## A new version on the server is downloaded again: that is how the game is updated. A full build
## (the editor, tests, a build with everything inside) already has the game and skips all this.

signal progress(done: int, total: int)
signal status(text: String)

const DIR := "user://content/"
## A file only the full game has (the launcher's pack leaves the models out).
const PROBE := "res://assets/models/characters/operator.glb"

var _http: HTTPRequest


## The game's files are here already (a full build, or the pack mounted earlier this run).
static func present() -> bool:
	return ResourceLoader.exists(PROBE)


## Makes the game present: asks the server, downloads if needed, then opens it in a new process and
## quits this one. "" when the game is here already (a full build), else why it could not.
func ensure() -> String:
	if present():
		return ""
	status.emit("Procurando o jogo no servidor...")
	var feed := await _feed()
	if feed.has("error"):
		return str(feed["error"])
	var version := str(feed.get("version", ""))
	var url := str(feed.get("url", ""))
	var size := int(feed.get("size", 0))
	if version == "" or url == "":
		return "O jogo ainda não está disponível no servidor. Tente de novo mais tarde."
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var path := DIR + "DeadAir-%s.pck" % version.validate_filename()
	if not _complete(path, size):
		var err := await _download(url, path, size)
		if err != "":
			return err
		status.emit("Conferindo o arquivo...")
		await get_tree().process_frame
		var sha := str(feed.get("sha256", ""))
		if sha != "" and FileAccess.get_sha256(path) != sha:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			return "O download veio corrompido. Tente de novo."
	_forget_others(path)
	status.emit("Abrindo o jogo...")
	var args := PackedStringArray(["--main-pack", ProjectSettings.globalize_path(path), "--",
		"--session=%s:%s:%s" % [License.key, License.session, License.user]])
	if OS.create_process(OS.get_executable_path(), args) <= 0:
		return "Não foi possível abrir o jogo baixado. Tente de novo."
	get_tree().quit()
	return "quit"


func _complete(path: String, size: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and (size <= 0 or f.get_length() == size)


func _feed() -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var headers := PackedStringArray(["X-Key: " + License.key, "X-Session: " + License.session])
	if http.request(License.server + "/api/content", headers) != OK:
		http.queue_free()
		return {"error": "Sem conexão com o servidor."}
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"error": "Sem conexão com o servidor."}
	if int(res[1]) == 403:
		return {"error": "Sua sessão expirou. Entre de novo."}
	var data: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return data if data is Dictionary else {"error": "Resposta inválida do servidor."}


func _download(url: String, path: String, size: int) -> String:
	var part := path + ".part"
	_http = HTTPRequest.new()
	_http.download_file = part
	_http.download_chunk_size = 1 << 20
	_http.max_redirects = 10   # (GitHub's release links redirect to its file storage)
	add_child(_http)
	if _http.request(url) != OK:
		_http.queue_free()
		return "Não foi possível começar o download."
	status.emit("Baixando o jogo...")
	var state := {"done": false, "result": [0, 0]}   # (a lambda cannot assign the locals it captured)
	_http.request_completed.connect(func(r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		state["result"] = [r, code]
		state["done"] = true)
	while not bool(state["done"]):
		var total := _http.get_body_size()
		progress.emit(_http.get_downloaded_bytes(), total if total > 0 else size)
		await get_tree().create_timer(0.25).timeout
	_http.queue_free()
	_http = null
	var result: Array = state["result"]
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS or int(result[1]) != 200:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(part))
		if int(result[0]) == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
			return "Sem espaço no disco para o jogo (precisa de uns 2 GB livres)."
		return "O download falhou (erro %d/%d). Confira a internet e tente de novo." % [result[0], result[1]]
	if size > 0 and not _complete(part, size):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(part))
		return "O download veio incompleto. Tente de novo."
	DirAccess.rename_absolute(ProjectSettings.globalize_path(part), ProjectSettings.globalize_path(path))
	return ""


## Older versions of the game, left from an earlier download: removed (only the current one stays).
func _forget_others(keep: String) -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") or f.ends_with(".part"):
			if DIR + f != keep:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
