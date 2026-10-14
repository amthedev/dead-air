extends Node
## Dev-only: puts what the game sounds like into WAV files, because the AI cannot hear
## (docs/PONTOS_CEGOS.md §2). Read them with tools/audio/report.py (loudness, peaks, loop seams,
## reverb time, spectrograms as PNG).
##
## Every sound by name (the old in-code synthesis with --export=synth, which the foundry matches
## for level):
##   $GODOT --headless --path . res://dev/audio_capture.tscn -- --export=synth --out=dev/out/audio/synth
## The game's real mix (Master bus) while a scene runs; runs in real time, also headless:
##   $GODOT --headless --path . res://dev/audio_capture.tscn -- --scene=res://scenes/station/station.tscn
##       --secs=8 [--wait=2] [--impulse] --out=dev/out/audio/station.wav [station args: --view=...]
## --impulse fires a 2 ms burst on the SFX bus after the wait: the room's reverb tail, for RT60
## (every other bus is muted and the game's own one-shots, drips and steps, are silenced meanwhile).

var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if _args.has("export"):
		_export(str(_args["export"]) == "synth", str(_args.get("out", "dev/out/audio/export")))
	elif _args.has("scene"):
		await _record(str(_args["scene"]))
	else:
		push_error("audio_capture: pass --export[=synth] or --scene=res://...")
	get_tree().quit()


func _export(synth: bool, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out))
	for name in AudioDirector.NAMES:
		if AudioDirector.ALIASES.has(name):
			continue
		var s: AudioStream = AudioDirector.synth(name) if synth else AudioDirector.stream(name)
		var wav := s as AudioStreamWAV
		if wav == null or wav.format == AudioStreamWAV.FORMAT_QOA or wav.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
			print("audio_capture: %s is compressed or not a WAV; read its source file instead" % name)
			continue
		wav.save_to_wav(ProjectSettings.globalize_path("res://%s/%s.wav" % [out, name]))
	print("audio_capture: exported to ", out)


func _record(scene_path: String) -> void:
	var record := AudioEffectRecord.new()
	var master := AudioServer.get_bus_index("Master")
	AudioServer.add_bus_effect(master, record)
	var scene := (load(scene_path) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(float(_args.get("wait", "2.0"))).timeout
	if _args.has("impulse"):
		for bus in AudioServer.bus_count:
			if AudioServer.get_bus_name(bus) not in ["Master", "SFX"]:
				AudioServer.set_bus_mute(bus, true)
		AudioDirector.placed.connect(func(p: AudioStreamPlayer3D) -> void: p.volume_db = -80.0)
	record.set_recording_active(true)
	if _args.has("impulse"):
		var burst := PackedFloat32Array()
		burst.resize(int(0.002 * AudioServer.get_mix_rate()))
		burst.fill(0.25)   # under the Master limiter, or it flattens the start of the tail
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = int(AudioServer.get_mix_rate())
		var bytes := PackedByteArray()
		bytes.resize(burst.size() * 2)
		for i in burst.size():
			bytes.encode_s16(i * 2, int(burst[i] * 32000.0))
		wav.data = bytes
		var player := AudioStreamPlayer.new()
		player.stream = wav
		player.bus = "SFX"
		add_child(player)
		player.play()
	await get_tree().create_timer(float(_args.get("secs", "6.0"))).timeout
	record.set_recording_active(false)
	var take := record.get_recording()
	var out := str(_args.get("out", "dev/out/audio/capture.wav"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out.get_base_dir()))
	if take:
		take.save_to_wav(ProjectSettings.globalize_path("res://" + out))
		print("audio_capture: %.1f s recorded to %s" % [take.get_length(), out])
	else:
		push_error("audio_capture: nothing recorded (no audio driver running?)")
