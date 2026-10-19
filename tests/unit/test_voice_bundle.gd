extends GutTest
## The server takes the game carries (data/voice_bundle.json, tools/import_server_voices.py): each one
## is in the game, and VoiceSync does not download it again raw over the cleaned one (19/10).


func test_every_bundled_take_is_in_the_game() -> void:
	var bundle: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VoiceSync.BUNDLE))
	assert_gt(bundle.size(), 200)
	for line_id: String in bundle:
		assert_true(ResourceLoader.exists("%s/pt_BR/%s.ogg" % [VoiceLines.ROOT, line_id]), line_id)


func test_the_operator_speaks_in_the_dubbed_voice() -> void:
	var bundle: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VoiceSync.BUNDLE))
	for line_id in ["m05.ensaio.open", "m05.ensaio.eco", "tapes.tx_transcript"]:
		assert_true(bundle.has(line_id), line_id)


func test_a_take_the_game_carries_is_not_downloaded_raw() -> void:
	var vs := VoiceSync
	var bundle := vs._bundle()
	var line_id := "m05.ensaio.eco"
	var path := "%s/%s/%s.wav" % [vs.DIR, vs.LOCALE, line_id]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("raw")
	f.close()
	vs._drop(line_id)
	assert_false(FileAccess.file_exists(path), "the raw copy goes: the bundled take plays")
	assert_true(float(bundle[line_id]) > 0.0)
