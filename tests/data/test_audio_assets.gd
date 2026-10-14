extends GutTest
## The sound files (tools/audio/foundry.py), measured as docs/PONTOS_CEGOS.md §2 asks: the AI
## cannot hear them, so every one is checked for what an ear would catch first.

const LOOPS := ["tape", "hum", "hum_load", "lift", "static", "drone", "motor", "babble", "vent", "torch"]
const CEILING := 0.891   # -1 dBFS


func _takes() -> Dictionary:
	var out := {}
	for name in AudioDirector.NAMES:
		if not AudioDirector.ALIASES.has(name):
			out[name] = AudioDirector.takes_of(name)
	return out


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var data := wav.data
	var out := PackedFloat32Array()
	out.resize(data.size() / 2)
	for i in out.size():
		out[i] = data.decode_s16(i * 2) / 32768.0
	return out


func test_every_sound_the_game_plays_has_a_file() -> void:
	for name in _takes():
		assert_gt((_takes()[name] as Array).size(), 0, "%s has no file in %s" % [name, AudioDirector.SFX_DIR])


func test_whatever_repeats_has_several_takes() -> void:
	var takes := _takes()
	for name in ["click", "button", "relay", "thunk", "drip", "step_concrete", "step_wet", "step_puddle", "step_metal"]:
		assert_gte((takes[name] as Array).size(), 3, "%s: the same sample every time is heard at once" % name)


func test_files_are_full_band_pcm_and_loop_only_when_they_should() -> void:
	var takes := _takes()
	for name in takes:
		for s in takes[name]:
			var wav := s as AudioStreamWAV
			assert_not_null(wav, name)
			assert_eq(wav.mix_rate, 44100, "%s: 44.1 kHz (22 kHz cuts everything above 11 kHz)" % name)
			assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS, "%s: PCM (project importer default)" % name)
			var looping := wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
			assert_eq(looping, name in LOOPS, "%s: loops only if it is a loop" % name)
			if looping:
				assert_eq(wav.loop_end, wav.data.size() / 2, "%s: the loop is the whole file" % name)


func test_no_peak_over_minus_one_dbfs_and_no_dc() -> void:
	var takes := _takes()
	for name in takes:
		for s in takes[name]:
			var x := _samples(s as AudioStreamWAV)
			var peak := 0.0
			var sum := 0.0
			for v in x:
				peak = maxf(peak, absf(v))
				sum += v
			assert_lt(peak, CEILING, "%s peaks at %.1f dBFS" % [name, linear_to_db(peak)])
			assert_lt(absf(sum / x.size()), 0.005, "%s: DC offset" % name)


func test_loops_join_without_a_click() -> void:
	var takes := _takes()
	for name in LOOPS:
		var x := _samples(takes[name][0] as AudioStreamWAV)
		var steps := PackedFloat32Array()
		steps.resize(x.size() - 1)
		for i in steps.size():
			steps[i] = absf(x[i + 1] - x[i])
		steps.sort()
		var typical := steps[int(steps.size() * 0.99)]
		var seam := absf(x[0] - x[x.size() - 1])
		assert_lte(seam, typical, "%s: the wrap jumps %.4f, the sound's own steps %.4f" % [name, seam, typical])


func test_every_name_in_the_code_is_a_known_sound() -> void:
	# A whole literal name as the first argument ("step_" + surface is built at run time).
	var calls := RegEx.create_from_string("AudioDirector\\.(?:play_sfx|play_at|loop_3d|set_loop|stream)\\(\"([a-z_0-9]+)\"\\s*[,)]")
	var dirs := ["res://scripts"]
	var unknown: Array[String] = []
	while not dirs.is_empty():
		var dir := str(dirs.pop_back())
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				for m in calls.search_all(FileAccess.get_file_as_string(dir.path_join(file))):
					if m.get_string(1) not in AudioDirector.NAMES:
						unknown.append("%s: %s" % [file, m.get_string(1)])
	assert_eq(unknown, [] as Array[String], "sounds played by name that AudioDirector does not know")
