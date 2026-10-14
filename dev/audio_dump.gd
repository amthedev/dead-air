extends Node
## Dev tool: dump every AudioDirector stream to a WAV on disk so we can inspect
## the sound design (duration, peak, spectrum) before/after reworking it.
## Run: $GODOT --headless --path . res://dev/audio_dump.tscn -- --out=dev/out/audio

func _ready() -> void:
	var out_dir := "dev/out/audio"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var streams: Dictionary = AudioDirector.get("_streams")
	var count := 0
	for name in streams:
		var wav: AudioStreamWAV = streams[name]
		if wav == null:
			continue
		var path := "%s/%s.wav" % [out_dir, name]
		var err := wav.save_to_wav(path)
		if err == OK:
			var secs := float(wav.data.size() / 2) / float(wav.mix_rate)
			print("%-10s %6.3fs  loop=%s" % [name, secs, wav.loop_mode != AudioStreamWAV.LOOP_DISABLED])
			count += 1
		else:
			push_error("failed to save %s: %d" % [name, err])
	print("dumped %d streams to %s" % [count, out_dir])
	get_tree().quit(0)
