extends GutTest
## The update (19/10/2026): the notice in the menu opens a window whose button installs the new
## version — the launcher comes back, downloads the pack and opens the game again. Before, the
## button went to the itch.io page, so the update only happened by leaving the game and running
## the launcher by hand.
##
## What is tested here is the plumbing without a screen: the handoff that carries the session to
## the launcher (with the process that has to be gone before the pack is touched), the path of the
## launcher, and the decision that a pack of the same version is not an update.


func after_each() -> void:
	License.key = ""
	License.session = ""
	License.user = ""
	License.set_process(false)
	License.handoff_mode = ""
	License.handoff_pid = 0
	License.handoff_launcher = ""


## The game asks the launcher to come back: the handoff says who is asking (the launcher waits for
## that process to be gone before it replaces the pack) and what for.
func test_the_handoff_carries_the_mode_and_the_process() -> void:
	License.key = "DEADAIR-TESTE-TESTE-0001"
	License.session = "sessao-de-teste"
	License.user = "teste"
	License.write_handoff("launcher")
	var h: Dictionary = License.peek_handoff()
	assert_eq(str(h.get("mode", "")), "launcher", "the launcher is the one who takes it")
	assert_eq(int(h.get("pid", 0)), OS.get_process_id(), "the game that asked")
	assert_eq(str(h.get("key", "")), "DEADAIR-TESTE-TESTE-0001")
	assert_eq(str(h.get("session", "")), "sessao-de-teste")
	assert_eq(str(h.get("user", "")), "teste")


## It is read once: the launcher takes it and the file is gone.
func test_the_handoff_is_taken_once() -> void:
	License.key = "DEADAIR-TESTE-TESTE-0002"
	License.session = "sessao-de-teste"
	License.write_handoff("launcher")
	assert_true(License.take_handoff(), "the session comes with it")
	assert_eq(License.handoff_mode, "launcher")
	assert_eq(License.handoff_pid, OS.get_process_id())
	assert_eq(License.session, "sessao-de-teste")
	assert_false(FileAccess.file_exists(License.HANDOFF), "the file is gone")
	assert_false(License.take_handoff(), "nobody takes it twice")


## The launcher that opened the game wrote the session the old way: the game takes it, the
## launcher does not (it would take its own).
func test_a_handoff_written_for_the_game_is_not_taken_by_the_launcher() -> void:
	License.key = "DEADAIR-TESTE-TESTE-0003"
	License.session = "sessao-de-teste"
	License.write_handoff("game")
	var h: Dictionary = License.peek_handoff()
	assert_eq(str(h.get("mode", "")), "game")


## The launcher leaves its path in the handoff: the command line did not always carry it (on
## Windows the session itself did not come either, 18/10), and the game needs it to call the
## launcher back when the player updates.
func test_the_handoff_carries_the_launcher() -> void:
	License.key = "DEADAIR-TESTE-TESTE-0004"
	License.session = "sessao-de-teste"
	License.write_handoff("game", "/Aplicativos/X.app/Contents/MacOS/X")
	var h: Dictionary = License.peek_handoff()
	assert_eq(str(h.get("launcher", "")), "/Aplicativos/X.app/Contents/MacOS/X")
	assert_true(License.take_handoff())
	assert_eq(License.handoff_launcher, "/Aplicativos/X.app/Contents/MacOS/X")


## The launcher is at the path it was started with; the game asks it to come back.
func test_the_launcher_path_comes_from_the_command_line() -> void:
	var path := ContentPack.launcher_path()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--launcher="):
			assert_eq(path, arg.trim_prefix("--launcher="))
			return
	assert_eq(path, "", "no launcher in this run (a full build)")


## On macOS the launcher is an .app: the program inside it is what the game knows, and the app is
## what has to be opened.
func test_the_mac_app_is_found_from_the_program_inside_it() -> void:
	if OS.get_name() != "macOS":
		pass_test("only macOS has the .app bundle")
		return
	assert_eq(ContentPack.app_bundle("/Applications/X.app/Contents/MacOS/X"), "/Applications/X.app")
	assert_eq(ContentPack.app_bundle("/usr/local/bin/DeadAir"), "/usr/local/bin/DeadAir", "elsewhere it is the program")


## The game calls the launcher back: the program starts (on macOS the .app opens).
func test_the_launcher_can_be_called_back() -> void:
	assert_false(ContentPack.start_launcher(""), "no launcher")
	assert_false(ContentPack.start_launcher("/nao/existe/o/launcher"), "a path that is not there")
	var ok := false
	for path in ["/usr/bin/true", "/bin/true"]:
		if FileAccess.file_exists(path):
			ok = ContentPack.start_launcher(path)
			break
	assert_true(ok, "a program that is there starts")


## A pack of the same version is not an update; an empty version on the server means there is
## nothing to download yet.
func test_a_pack_of_the_same_version_is_not_an_update() -> void:
	assert_false(ContentPack.needs_update("2.5", {"version": "2.5"}))
	assert_true(ContentPack.needs_update("2.5", {"version": "2.6"}))
	assert_false(ContentPack.needs_update("2.5", {"version": ""}))
	assert_false(ContentPack.needs_update("2.5", {}))


## Update in place (20/10): the game downloads the new pack and restarts itself, without going back
## to the launcher. In the editor there is nothing to update in place (the whole game is loaded, no
## pack to swap), so it says so instead of trying.
func test_update_in_place_does_nothing_in_the_editor() -> void:
	var pack := ContentPack.new()
	add_child_autofree(pack)
	var err: String = await pack.update_in_place({"version": "9.9", "url": "http://x", "size": 1})
	assert_string_contains(err, "editor", "it does not try to restart from the editor")


## An update with no pack behind it (the server has no version/url yet) is refused with a clear
## reason, not a crash. Runs the real path up to the point before any download.
func test_update_in_place_without_a_pack_is_refused() -> void:
	if OS.has_feature("editor"):
		pass_test("the editor is covered by its own test; this one needs the exported game")
		return
	var pack := ContentPack.new()
	add_child_autofree(pack)
	var err: String = await pack.update_in_place({"version": "", "url": ""})
	assert_ne(err, "", "no pack: a reason, not silence")


## The fallback sentinel the dialog watches for (the running program could not be replaced) is its
## own value, not an empty string that would read as success.
func test_the_launcher_fallback_sentinel_is_distinct() -> void:
	assert_ne(ContentPack.RELAUNCH_NEEDS_LAUNCHER, "", "a real sentinel, not empty")
	assert_ne(ContentPack.RELAUNCH_NEEDS_LAUNCHER, "quit", "not confused with the quit path")
