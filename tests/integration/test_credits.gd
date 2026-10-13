extends GutTest
## The credits screen carries the notices of what ships inside the game (CreditsScreen): Godot's
## MIT text and its components, the plugins' MIT texts, the fonts' OFL; the main menu opens it.


func test_the_credits_carry_every_notice() -> void:
	var credits := CreditsScreen.new()
	add_child_autofree(credits)
	await wait_frames(2)
	var text := credits._body.get_parsed_text()
	assert_string_contains(text, Engine.get_license_text().substr(0, 60), "Godot's licence")
	assert_string_contains(text, "Permission is hereby granted", "the MIT texts")
	assert_string_contains(text, "SIL OPEN FONT LICENSE", "the font licence")
	for name in ["GodotSteam", "Dialogue Manager", "VT323", "IBM Plex", "Barlow", "FreeType"]:
		assert_string_contains(text, name)


func test_the_main_menu_offers_the_credits() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	add_child_autofree(menu)
	await wait_frames(2)
	var labels: Array = (menu as MainMenu)._entries.map(func(b: Button) -> String: return b.text)
	assert_has(labels, tr("menu.credits").to_upper())
