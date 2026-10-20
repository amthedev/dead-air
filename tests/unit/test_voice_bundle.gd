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


## The server's takes are 24-bit WAV: read as 8-bit they played as noise, three times too long (19/10).
func _wav(bits: int, seconds: float, rate: int = 48000) -> PackedByteArray:
	var n := int(seconds * rate)
	var step := bits / 8
	var b := PackedByteArray()
	b.resize(44 + n * step)
	b.encode_u32(0, 0x46464952)   # RIFF
	b.encode_u32(4, 36 + n * step)
	b.encode_u32(8, 0x45564157)   # WAVE
	b.encode_u32(12, 0x20746d66)  # "fmt "
	b.encode_u32(16, 16)
	b.encode_u16(20, 1)
	b.encode_u16(22, 1)
	b.encode_u32(24, rate)
	b.encode_u32(28, rate * step)
	b.encode_u16(32, step)
	b.encode_u16(34, bits)
	b.encode_u32(36, 0x61746164)  # data
	b.encode_u32(40, n * step)
	for k in n:
		var v := int(sin(k * TAU * 440.0 / rate) * 0.5 * (1 << (bits - 1)))
		for j in step:
			b[44 + k * step + j] = (v >> (8 * j)) & 0xFF
	return b


func test_a_24_bit_take_plays_at_its_length() -> void:
	for bits in [16, 24]:
		var s := VoiceLines._wav_from_bytes(_wav(bits, 1.5))
		assert_not_null(s, "%d-bit" % bits)
		assert_almost_eq(s.get_length(), 1.5, 0.02, "%d-bit lasts what it lasts" % bits)


func test_a_downloaded_copy_of_a_bundled_take_goes_at_start() -> void:
	var vs := VoiceSync
	var line_id := "m01.mara.contact_1"
	var path := "%s/%s/%s.wav" % [vs.DIR, vs.LOCALE, line_id]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(_wav(24, 0.2))
	f.close()
	vs._drop_bundled()
	assert_false(FileAccess.file_exists(path), "no stamp of its own: the bundled take plays, not the raw copy")
