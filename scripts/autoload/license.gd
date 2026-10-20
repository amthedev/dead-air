class_name LicenseService
extends Node
## Ativação e sessão única do DEAD AIR (anti-pirataria), falando com o servidor do site.
##
## O jogo abre na tela de licença (LicenseGate). A pessoa ativa a chave que recebeu na compra
## (cria usuário + senha) e depois entra. O servidor garante UMA sessão por vez: se a mesma conta
## entra em outro computador, esta sessão é derrubada — o heartbeat recebe "kick" e o jogo volta
## para a tela de licença. A validação é sempre online (a cada abertura e a cada heartbeat).
##
## A URL do servidor vem de, em ordem: variável de ambiente DEAD_AIR_SERVER, override.cfg
## (res:// ou user://, chave [license] server=...), ou o padrão abaixo.

signal signed_in(user: String)
signal sign_in_failed(message: String)
signal activated(message: String)
signal kicked(message: String)   ## a sessão caiu (outra entrou, ou a chave foi revogada)

const DEFAULT_SERVER := "https://deadair.squareweb.app"

var server: String = DEFAULT_SERVER
var key: String = ""
var user: String = ""
var session: String = ""
var _hb_interval: float = 45.0
var _hb_accum: float = 0.0
var _busy: bool = false

@onready var _http: HTTPRequest = HTTPRequest.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_http)
	server = _resolve_server()
	_load_saved()
	set_process(false)   # o heartbeat só roda depois do login


func _resolve_server() -> String:
	var env := OS.get_environment("DEAD_AIR_SERVER")
	if env.strip_edges() != "":
		return env.strip_edges().rstrip("/")
	for path in ["res://override.cfg", "user://override.cfg"]:
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK:
			var s := str(cfg.get_value("license", "server", ""))
			if s.strip_edges() != "":
				return s.strip_edges().rstrip("/")
	return DEFAULT_SERVER


# ---------------------------------------------------------------- saved key (user://)
func _save_path() -> String:
	return "user://license.cfg"


func _load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_save_path()) == OK:
		key = str(cfg.get_value("license", "key", ""))
		user = str(cfg.get_value("license", "user", ""))


func _store_key() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("license", "key", key)
	cfg.set_value("license", "user", user)
	cfg.save(_save_path())


func forget() -> void:
	session = ""
	set_process(false)
	var cfg := ConfigFile.new()
	cfg.save(_save_path())   # grava vazio
	key = ""
	user = ""


# ---------------------------------------------------------------- requests
func _post(action: String, body: Dictionary) -> Dictionary:
	if _busy:
		return {"ok": false, "error": "Aguarde..."}
	_busy = true
	var url := "%s/api/launcher/%s" % [server, action]
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_busy = false
		return {"ok": false, "error": "Sem conexão com o servidor."}
	var res: Array = await _http.request_completed
	_busy = false
	var code: int = res[1]
	var text := (res[3] as PackedByteArray).get_string_from_utf8()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		if code == 0:
			return {"ok": false, "error": "Sem conexão com o servidor."}
		return {"ok": false, "error": "Resposta inesperada do servidor."}
	data["_code"] = code
	data["ok"] = (code == 200)
	return data


## Our activation key (DEADAIR-…) or the itch.io purchase link (its download key is case-sensitive:
## sent as typed; the server answers with the licence's own key, kept from then on).
static func _typed_key(a_key: String) -> String:
	var k := a_key.strip_edges()
	return k.to_upper() if k.to_upper().begins_with("DEADAIR-") else k


func activate(a_key: String, a_user: String, a_password: String) -> void:
	var d := await _post("activate", {"key": _typed_key(a_key), "user": a_user.strip_edges(), "password": a_password})
	if d.get("ok", false):
		if str(d.get("key", "")) != "":
			key = str(d["key"])
			_store_key()
		activated.emit(str(d.get("message", "Conta criada. Agora é só entrar.")))
	else:
		sign_in_failed.emit(str(d.get("error", "Não foi possível ativar.")))


func sign_in(a_key: String, a_user: String, a_password: String) -> void:
	var d := await _post("login", {"key": _typed_key(a_key), "user": a_user.strip_edges(), "password": a_password, "device": device_id()})
	if d.get("ok", false):
		key = str(d.get("key", _typed_key(a_key)))
		user = str(d.get("user", a_user.strip_edges()))
		session = str(d.get("session", ""))
		_hb_interval = float(d.get("heartbeat", 45))
		_hb_accum = 0.0
		_store_key()
		set_process(true)
		signed_in.emit(user)
	else:
		sign_in_failed.emit(str(d.get("error", "Não foi possível entrar.")))


## This computer, for the server: a login from the same one takes the session over instead of being
## refused as "in use elsewhere" (the launcher opening the game, a crash, a quick restart).
static func device_id() -> String:
	var path := "user://device.id"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		var id := f.get_as_text().strip_edges()
		if id.length() >= 16:
			return id
	var crypto := Crypto.new()
	var fresh := crypto.generate_random_bytes(16).hex_encode()
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w:
		w.store_string(fresh)
	return fresh


## The session handed to the game the launcher opens (ContentPack), in a file: on Windows the
## command line did not carry it (a friend's notebook, 18/10: the game showed the login again and
## the server said the account was in use). Good for HANDOFF_S seconds, read once.
const HANDOFF := "user://handoff.cfg"
const HANDOFF_S := 120.0

## What the handoff is for: "game" (the launcher hands the login to the game it opens) or
## "launcher" (the game asks the launcher to come back and install the update, 19/10).
var handoff_mode: String = ""
## The process that wrote the handoff: the launcher waits for it to be gone before it touches the
## pack (on Windows the running game holds the file).
var handoff_pid: int = 0
## The launcher that wrote it (the game asks it to come back when the player updates). The command
## line did not always carry it (on Windows the session itself did not come either, 18/10), so it
## travels in the handoff as well.
var handoff_launcher: String = ""


func write_handoff(mode: String = "game", launcher: String = "") -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "key", key)
	cfg.set_value("s", "session", session)
	cfg.set_value("s", "user", user)
	cfg.set_value("s", "at", Time.get_unix_time_from_system())
	cfg.set_value("s", "mode", mode)
	cfg.set_value("s", "pid", OS.get_process_id())
	cfg.set_value("s", "launcher", launcher)
	cfg.save(HANDOFF)


## The handoff, read but not taken (the launcher looks before it decides to take it).
func peek_handoff() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(HANDOFF) != OK:
		return {}
	return _handoff_of(cfg)


## The launcher's session, if it just handed one over (then the file is gone).
func take_handoff() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(HANDOFF) != OK:
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HANDOFF))
	var h := _handoff_of(cfg)
	if h.is_empty():
		return false
	adopt(str(h["key"]), str(h["session"]), str(h["user"]))
	handoff_mode = str(h["mode"])
	handoff_pid = int(h["pid"])
	handoff_launcher = str(h["launcher"])
	return session != ""


## What the file holds, or {} when it is old (the session is good for HANDOFF_S seconds only).
func _handoff_of(cfg: ConfigFile) -> Dictionary:
	if Time.get_unix_time_from_system() - float(cfg.get_value("s", "at", 0.0)) > HANDOFF_S:
		return {}
	return {"key": str(cfg.get_value("s", "key", "")),
			"session": str(cfg.get_value("s", "session", "")),
			"user": str(cfg.get_value("s", "user", "")),
			"mode": str(cfg.get_value("s", "mode", "game")),
			"pid": int(cfg.get_value("s", "pid", 0)),
			"launcher": str(cfg.get_value("s", "launcher", ""))}


## The session the launcher signed in with, handed to the game it opened (ContentPack): no second login.
func adopt(a_key: String, a_session: String, a_user: String) -> void:
	key = a_key
	session = a_session
	user = a_user
	_hb_accum = 0.0
	set_process(true)


func sign_out() -> void:
	if session != "":
		await _post("logout", {"key": key, "session": session})
	session = ""
	set_process(false)


# ---------------------------------------------------------------- heartbeat
func _process(delta: float) -> void:
	if session == "":
		return
	_hb_accum += delta
	if _hb_accum >= _hb_interval:
		_hb_accum = 0.0
		_heartbeat()


func _heartbeat() -> void:
	var d := await _post("heartbeat", {"key": key, "session": session})
	if d.get("ok", false):
		return
	if d.get("kick", false) or d.get("_code", 0) in [403, 409]:
		session = ""
		set_process(false)
		kicked.emit(str(d.get("error", "Sua sessão foi encerrada.")))
		_return_to_gate()
	# erro de rede passageiro: ignora, tenta de novo no próximo ciclo


func _return_to_gate() -> void:
	# a sessão caiu durante o jogo: volta para a tela de licença (a não ser que já esteja nela)
	var tree := get_tree()
	if tree == null:
		return
	var cur := tree.current_scene
	if cur != null and cur.scene_file_path == "res://scenes/license_gate.tscn":
		return
	tree.paused = false
	tree.change_scene_to_file("res://scenes/license_gate.tscn")
