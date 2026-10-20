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
const STAY_UP := 12.0   # seconds the game has to stay open before the launcher closes
## A file only the full game has (the launcher's pack leaves the models out).
const PROBE := "res://assets/models/characters/operator.glb"
## update_in_place could not replace the running program (Windows locks the .exe in use): the caller
## should hand off to the launcher instead, which replaces it with the game closed.
const RELAUNCH_NEEDS_LAUNCHER := "relaunch_needs_launcher"

var _http: HTTPRequest
var _updating := false            ## running update_in_place (not the launcher's first ensure)
var _copy_program_blocked := false  ## _copy_program failed because the program file was in use


## The launcher that opened this game (the path it was started with). "" when this copy is the
## whole game (a full build), which has nothing to update in place.
static func launcher_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--launcher="):
			return arg.trim_prefix("--launcher=")
	# The command line did not always carry it (on Windows the session itself did not come either,
	# 18/10): the launcher leaves its path in the handoff it wrote for the game.
	return License.handoff_launcher


## The .app a macOS program lives in (".../X.app/Contents/MacOS/X" -> ".../X.app"); the path as it
## is on the other systems.
static func app_bundle(exe: String) -> String:
	if OS.get_name() != "macOS":
		return exe
	var dir := exe.get_base_dir()
	if dir.get_file() == "MacOS" and dir.get_base_dir().get_file() == "Contents":
		return dir.get_base_dir().get_base_dir()
	return exe


## Starts the launcher again, the way the update asks for: on macOS the .app (so it opens like an
## app, with its icon), elsewhere the program itself. False when it did not start.
static func start_launcher(exe: String) -> bool:
	if exe == "" or not FileAccess.file_exists(exe):
		return false
	if OS.get_name() == "macOS":
		var app := app_bundle(exe)
		if app != exe and DirAccess.dir_exists_absolute(app):
			return OS.execute("open", ["-a", app]) == 0
	return OS.create_process(exe, PackedStringArray()) > 0


## True when the pack on the server is another version than the one running (an empty version on
## the server means there is nothing to download yet).
static func needs_update(have: String, feed: Dictionary) -> bool:
	var v := str(feed.get("version", ""))
	return v != "" and v != have


## The game's files are here already (a full build, or the pack mounted earlier this run).
static func present() -> bool:
	return ResourceLoader.exists(PROBE)


## Makes the game present: asks the server, downloads if needed, then opens it in a new process and
## quits this one. "" when the game is here already (a full build), else why it could not.
func ensure() -> String:
	if present():
		return ""
	status.emit("Procurando o jogo no servidor...")
	var answer := await feed()
	if answer.has("error"):
		return str(answer["error"])
	return await _download_and_open(answer)


## Update in place, without the launcher (Allan, 20/10: update without closing the game and opening
## the launcher again). The game it is running in already downloaded the pack before — so this runs
## the same download-and-reopen as ensure(), but on the running game: it fetches the new pack, copies
## the program next to it, opens the new one and quits the old, all from inside the game. On a full
## build (the whole game in one file, nothing beside it to replace) there is nothing to update here.
## "" means the new game is up and this one is quitting; anything else is why it could not.
func update_in_place(answer: Dictionary) -> String:
	if OS.has_feature("editor"):
		return "update_in_place não roda no editor (é só no jogo exportado)."
	_updating = true
	return await _download_and_open(answer)


## Shared by ensure() and update_in_place(): download the pack this answer points to (when it is not
## already here), copy the program beside it, open it and quit this one.
func _download_and_open(answer: Dictionary) -> String:
	var version := str(answer.get("version", ""))
	var url := str(answer.get("url", ""))
	var size := int(answer.get("size", 0))
	if version == "" or url == "":
		return "O jogo ainda não está disponível no servidor. Tente de novo mais tarde."
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# The game that asked for the update is still closing: on Windows it holds the pack open, so
	# the launcher waits for it to be gone before it touches the file (19/10).
	await _wait_old_game()
	# Windows and Linux: the official export templates refuse --main-pack ("compiled without support
	# for path overrides": the game died at once, with no log; found running the Windows build under
	# Wine, 18/10). There the game is a copy of this program next to a pack of the same name, which
	# Godot always opens by itself: DeadAirGame.exe + DeadAirGame.pck. macOS too (Allan's MacBook,
	# 19/10: "clico em entrar, o launcher fecha e o jogo não abre": its official template aborts on
	# --main-pack as well); there the program inside the .app is copied out with the Steam library
	# from the bundle's Frameworks.
	var by_name := true
	var path := DIR + (GAME + ".pck" if by_name else "DeadAir-%s.pck" % version.validate_filename())
	if by_name and _installed_version() != version:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not _complete(path, size):
		var err := await _download(url, path, size)
		if err != "":
			return err
		status.emit("Conferindo o arquivo...")
		await get_tree().process_frame
		var sha := str(answer.get("sha256", ""))
		if sha != "" and FileAccess.get_sha256(path) != sha:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			return "O download veio corrompido. Tente de novo."
	_forget_others(path)
	var exe := OS.get_executable_path()
	if by_name:
		_set_installed_version(version)
		var err := _copy_program()
		if err != "":
			# Updating in place and the program itself could not be replaced (on Windows the running
			# .exe is locked): fall back to the launcher, which replaces it while the game is closed.
			if _updating and _copy_program_blocked:
				return RELAUNCH_NEEDS_LAUNCHER
			return err
		exe = ProjectSettings.globalize_path(DIR + GAME + "." + OS.get_executable_path().get_extension()) \
			if OS.get_executable_path().get_extension() != "" else ProjectSettings.globalize_path(DIR + GAME)
	# Opened in its own process; the launcher only goes once the game has stayed up a few seconds
	# (Allan, 18/10: on a friend's Windows notebook the launcher closed and no game came). If it dies
	# at start, once more on the other graphics driver, then the reason and where its log is.
	for driver in ["", "d3d12" if OS.get_name() == "Windows" else "opengl3"]:
		status.emit("Abrindo o jogo..." if driver == "" else "Abrindo o jogo de novo, em outro modo de vídeo...")
		# Its own log: on Windows the launcher holds godot.log open and the game wrote nowhere.
		var game_log := ProjectSettings.globalize_path("user://logs/game.log")
		DirAccess.remove_absolute(game_log)
		var args := PackedStringArray(["--log-file", game_log])
		if not by_name:
			args = PackedStringArray(["--main-pack", ProjectSettings.globalize_path(path), "--log-file", game_log])
		if driver != "":
			args.append_array(["--rendering-driver", driver])
		if OS.get_environment("DEAD_AIR_GAME_HEADLESS") == "1":   # (a test of the whole path without a screen)
			args.append("--headless")
		# The session, and the path of the launcher that opened the game: the game asks it to come
		# back when the player updates (19/10).
		args.append_array(["--", "--session=%s:%s:%s" % [License.key, License.session, License.user],
			"--launcher=%s" % OS.get_executable_path()])
		License.write_handoff("game", OS.get_executable_path())
		var pid := OS.create_process(exe, args)
		if pid <= 0:
			continue
		var up := 0.0
		while up < STAY_UP and OS.is_process_running(pid):
			await get_tree().create_timer(0.5).timeout
			up += 0.5
		if OS.is_process_running(pid):
			get_tree().quit()
			return "quit"
		# It died: its own log (the game's run is the newest godot.log) goes to the server.
		ErrorReporter.send("crash", "O jogo fechou %.0f s depois de abrir (driver: %s, código de saída %d)" % [
			up, driver if driver != "" else "padrão", OS.get_process_exit_code(pid)],
			ErrorReporter.log_tail("user://logs/game.log") if FileAccess.file_exists("user://logs/game.log") else "(o jogo não escreveu nenhum registro: não chegou a iniciar)\n\n--- registro do launcher ---\n" + ErrorReporter.log_tail())
	await ErrorReporter.flush()
	return "O jogo fechou ao abrir. O erro já foi enviado para o suporte; vamos corrigir e o launcher atualiza sozinho. Tente de novo mais tarde."


func _complete(path: String, size: int) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and (size <= 0 or f.get_length() == size)


## The server's answer: where the game's pack is (version, url, size, sha256). Only a live
## licence gets it.
func feed() -> Dictionary:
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


## The game that asked for the update is on its way out: the launcher waits for it to be gone
## before it replaces the pack (on Windows the running game holds the file).
func _wait_old_game() -> void:
	var pid: int = License.handoff_pid
	if pid <= 0 or pid == OS.get_process_id():
		return
	var waited := 0.0
	while OS.is_process_running(pid) and waited < 60.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25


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
const GAME := "DeadAirGame"


func _installed_version() -> String:
	var f := FileAccess.open(DIR + "version.txt", FileAccess.READ)
	return f.get_as_text().strip_edges() if f else ""


func _set_installed_version(v: String) -> void:
	var f := FileAccess.open(DIR + "version.txt", FileAccess.WRITE)
	if f:
		f.store_string(v)


## This program (and the libraries beside it) copied as DeadAirGame next to the game's pack, again
## whenever the launcher itself changed (a different size). "" when ready.
func _copy_program() -> String:
	var src_dir := OS.get_executable_path().get_base_dir()
	var ext := OS.get_executable_path().get_extension()
	var files := {OS.get_executable_path(): ProjectSettings.globalize_path(DIR + GAME + ("." + ext if ext != "" else ""))}
	for f in DirAccess.get_files_at(src_dir):
		if f.ends_with(".dll") or f.ends_with(".so"):
			files[src_dir.path_join(f)] = ProjectSettings.globalize_path(DIR + f)
	if OS.get_name() == "macOS":   # (the bundle's Frameworks: the game looks for them beside itself)
		var fw := src_dir.path_join("../Frameworks").simplify_path()
		for rel in _files_under(fw, ""):
			files[fw.path_join(rel)] = ProjectSettings.globalize_path(DIR).path_join(rel)
	for to: String in files.values():
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	_copy_program_blocked = false
	var program_dest: String = files[OS.get_executable_path()]
	for from in files:
		var to: String = files[from]
		var a := FileAccess.open(from, FileAccess.READ)
		var b := FileAccess.open(to, FileAccess.READ)
		if a and b and a.get_length() == b.get_length():
			continue   # same size: already in place, nothing to overwrite (so no lock to hit)
		b = null
		a = null
		if DirAccess.copy_absolute(from, to) != OK:
			# The program itself is locked by this running copy: let the caller fall back to the
			# launcher. Any other file failing is a real error (no space, no permission).
			if to == program_dest:
				_copy_program_blocked = true
			return "Não foi possível preparar o jogo na pasta %s." % ProjectSettings.globalize_path(DIR)
	if OS.get_name() in ["Linux", "macOS"]:
		FileAccess.set_unix_permissions(files[OS.get_executable_path()], 493)   # (rwxr-xr-x)
	return ""


## Every file under `root` (paths relative to it), into its folders.
static func _files_under(root: String, rel: String) -> Array:
	var out := []
	var here := root.path_join(rel)
	for f in DirAccess.get_files_at(here):
		out.append(rel.path_join(f) if rel != "" else f)
	for d in DirAccess.get_directories_at(here):
		out.append_array(_files_under(root, rel.path_join(d) if rel != "" else d))
	return out


func _forget_others(keep: String) -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") or f.ends_with(".part"):
			if DIR + f != keep:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
