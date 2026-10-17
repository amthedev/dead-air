extends GutTest
## The dub (docs/DUBLAGEM.md): a line with a recording plays it as its subtitle comes up, and the
## subtitle stays until the recording ends; a line without one keeps its reading time.

const FIXTURES := "res://tests/fixtures/voice"

var _locale: String = ""


func before_each() -> void:
	VoiceLines.root = FIXTURES
	_locale = TranslationServer.get_locale()


func after_each() -> void:
	VoiceLines.root = VoiceLines.ROOT
	TranslationServer.set_locale(_locale)
	Sim.sim = null


func test_a_line_is_found_by_its_key_in_the_games_language() -> void:
	assert_ne(VoiceLines.path_for("m01.mara.where", "zz"), "")
	assert_ne(VoiceLines.path_for("m01.mara.where", "zz_XX"), "", "a regional locale falls back to its language")
	assert_eq(VoiceLines.path_for("m01.mara.where", "en"), "", "no recording in another language")
	assert_eq(VoiceLines.path_for("m01.mara.contact_1", "zz"), "", "a line not recorded yet")
	TranslationServer.set_locale("zz")
	assert_almost_eq(VoiceLines.length("m01.mara.where"), 4.5, 0.05)


func test_without_a_dub_in_its_language_the_original_voice_plays() -> void:
	VoiceLines.root = VoiceLines.ROOT
	assert_string_contains(VoiceLines.path_for("m01.mara.where", "en"), "/pt_BR/", "English subtitles over the Portuguese voice (R3b)")


func test_the_subtitle_announces_the_line_and_waits_for_the_recording() -> void:
	Sim.new_game("m01")
	TranslationServer.set_locale("zz")
	var subs := Subtitles.new()
	add_child_autofree(subs)
	var started: Array = []
	subs.line_started.connect(func(key: String, heard: bool) -> void: started.append([key, heard]))
	subs.on_radio_line("m01.mara.where", true)
	subs.on_radio_line("m01.mara.contact_1", false)
	subs._process(0.016)
	assert_eq(started, [["m01.mara.where", true]], "the first line starts; the second waits")
	assert_gt(subs._time_left, 4.5, "held until the recording ends")
	subs._process(subs._time_left + 0.01)
	assert_eq(started.size(), 2)
	assert_eq(started[1], ["m01.mara.contact_1", false])
	assert_almost_eq(subs._time_left, 3.0, 0.5, "a line lost to static keeps its reading time")


func test_lines_keep_their_pace_with_subtitles_off() -> void:
	Sim.new_game("m01")
	var was: Variant = Settings.get_value("game/subtitles")
	Settings.set_value("game/subtitles", false)
	var subs := Subtitles.new()
	add_child_autofree(subs)
	var started: Array = []
	subs.line_started.connect(func(key: String, _heard: bool) -> void: started.append(key))
	subs.on_radio_line("m01.mara.where", true)
	subs._process(0.016)
	Settings.set_value("game/subtitles", was)
	assert_eq(started, ["m01.mara.where"], "the voice still plays")
	assert_false(subs._panel.visible, "but nothing is drawn")


func test_a_line_missed_off_frequency_says_where_she_is() -> void:
	Sim.new_game("m01")
	var subs := Subtitles.new()
	add_child_autofree(subs)
	subs.lost_reason = func() -> String: return "[Hellem chamando em 147,30: fora de sintonia]"
	subs.on_radio_line("m01.mara.where", false)
	assert_string_contains(str(subs._queue[0]["text"]), "147,30", "where to tune, not just 'lost'")
	subs.lost_reason = func() -> String: return ""
	subs.on_radio_line("m01.mara.where", false)
	assert_string_contains(str(subs._queue[1]["text"]), tr("radio.lost"), "a set that is off just loses it")
