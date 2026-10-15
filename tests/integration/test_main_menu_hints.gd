extends GutTest
## The main menu's first-start question about the objective line (MainMenu._ask_hints).


## The objective is asked once, at the first start. Enter takes the help (playtest 13/10: the
## focused button was "No, thanks", and Enter declined it).
func test_the_first_start_question_focuses_show() -> void:
	var asked: Variant = Settings.get_value("game/asked_objective")
	Settings._cfg.set_value("game", "asked_objective", false)
	var menu := load("res://scenes/main_menu.tscn").instantiate() as MainMenu
	add_child_autofree(menu)
	await wait_frames(2)
	menu._ask_hints(func() -> void: pass)
	await wait_frames(2)
	Settings.set_value("game/asked_objective", asked)   # (asking saved it: as it was)
	var focused := menu.get_viewport().gui_get_focus_owner() as Button
	assert_not_null(focused)
	if focused:
		assert_eq(focused.text, tr("menu.hints_yes"))


## Playtest 03: whoever came in through "Continue" never saw the question. It is asked there too,
## before the night is loaded, and only once.
func test_continue_asks_the_objective_question_once() -> void:
	var asked: Variant = Settings.get_value("game/asked_objective")
	var name: Variant = Settings.get_value("player/name")
	Settings._cfg.set_value("game", "asked_objective", false)
	Settings._cfg.set_value("player", "name", "Teste")   # (no name question first)
	var menu := load("res://scenes/main_menu.tscn").instantiate() as MainMenu
	add_child_autofree(menu)
	await wait_frames(2)
	menu._continue({"mission": "m02"})
	await wait_frames(2)
	assert_true(bool(Settings.get_value("game/asked_objective")), "asked on the way in")
	var focused := menu.get_viewport().gui_get_focus_owner() as Button
	assert_not_null(focused, "the question is on screen, the night not loaded yet")
	if focused:
		assert_eq(focused.text, tr("menu.hints_yes"))
	var called := [false]
	menu._ask_hints(func() -> void: called[0] = true)
	assert_true(called[0], "asked once: the next start goes straight on")
	Settings._cfg.set_value("player", "name", name)
	Settings.set_value("game/asked_objective", asked)   # (asking saved it: as it was)
