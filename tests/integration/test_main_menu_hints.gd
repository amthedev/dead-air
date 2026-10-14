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
