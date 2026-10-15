class_name UserDir
extends RefCounted
## Where saves, the campaign, settings and playtest records live. A player's game uses user:// itself;
## a development run (tests, headless tools, captures with arguments after "--", Movie Maker) gets a
## folder of its own, user://_dev/<process id>/, empty at start and removed at exit. Before this,
## every test run wrote Allan's real profile: it deleted his saves and rewrote his campaign with test
## results (14/10/2026), and chapter 4's test then failed on what the profile happened to hold.

const DEV := "user://_dev/"

static var _root: String = ""


## A file or folder under the right root: path("saves/") → "user://saves/" in the game.
static func path(relative: String) -> String:
	return root() + relative


static func root() -> String:
	if _root == "":
		_root = "user://"
		if is_dev_run():
			_prune()
			_root = DEV + "%d/" % OS.get_process_id()
			_remove(_root)
			DirAccess.make_dir_recursive_absolute(_root)
	return _root


## An exported game is always the player's. In the editor build: no window (tests, tools), a run
## with arguments of its own (captures, dev flags) or Movie Maker.
static func is_dev_run() -> bool:
	if OS.has_feature("template"):
		return false
	return DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty() \
		or OS.has_feature("movie")


## At exit: this run's own folder goes.
static func cleanup() -> void:
	if _root.begins_with(DEV):
		_remove(_root)


## Folders left by runs that crashed or were killed.
static func _prune() -> void:
	for name in DirAccess.get_directories_at(DEV):
		if name.is_valid_int() and not _alive(name.to_int()):
			_remove(DEV + name + "/")


## Any process, not only this one's children (OS.is_process_running only waits on children).
static func _alive(pid: int) -> bool:
	if pid == OS.get_process_id():
		return true
	if OS.get_name() == "Windows":
		return true   # dev runs are on the Mac; a leftover folder there costs nothing
	return OS.execute("kill", ["-0", str(pid)], [], false) == 0


static func _remove(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	for d in DirAccess.get_directories_at(dir):
		_remove(dir + d + "/")
	DirAccess.remove_absolute(dir)
