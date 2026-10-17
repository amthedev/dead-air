extends GutTest
## The objective line (Allan, 15/10): on by default, never asked about, and its notes hint at what
## matters without naming the button or the answer.


func test_the_objective_line_is_on_by_default() -> void:
	assert_true(bool(Settings.DEFAULTS["game/objective"]))


func test_a_night_starts_without_a_question() -> void:
	var menu := load("res://scenes/main_menu.tscn").instantiate() as MainMenu
	add_child_autofree(menu)
	await wait_frames(2)
	var called := [false]
	menu._ask_hints(func() -> void: called[0] = true)
	assert_true(called[0], "straight on")


## The notes are the operator's own thoughts: they never spell out a control or a solution.
func test_the_notes_do_not_give_the_answer_away() -> void:
	TranslationServer.set_locale("pt_BR")
	for key in ["obj.m01.route", "obj.m02.experiment", "obj.m02.decide", "obj.m03.decide", "obj.m04.wait"]:
		var text := tr(key)
		for spoiler in ["aperte", "PROPONHA", "S-49", "fusível", "Desarme", "elevador da oficina"]:
			assert_false(text.contains(spoiler), "%s names '%s'" % [key, spoiler])
