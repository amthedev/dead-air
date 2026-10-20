class_name VoiceLines
extends RefCounted
## Recorded voice for a story line, when the dub has it (docs/DUBLAGEM.md): one file per line key,
## res://assets/audio/voice/<locale>/<key>.ogg (or .wav/.mp3), e.g. voice/pt_BR/m01.mara.contact_1.ogg.
## A line without a file keeps the radio's babble under its subtitle, so the dub can arrive in parts.

const ROOT := "res://assets/audio/voice"
## Voices the game downloaded from the server (VoiceSync), outside the build so a new take plays
## without an update. These are loaded by hand (a user:// file is not an imported resource).
const DOWNLOADED := "user://voice"
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
## Where the files are looked for (tests point it at their own fixtures).
static var root: String = ROOT
## The subtitle stays a little past the last word.
const TAIL := 0.35


## The file for this line in the game's language ("pt_BR" falls back to "pt"), or "". With no dub
## in that language the Portuguese voice plays under the language's own subtitles (R3b review: the
## English game had only babble), as a foreign film would.
const ORIGINAL := "pt_BR"


static func path_for(key: String, locale: String = "") -> String:
	var loc := locale if locale != "" else TranslationServer.get_locale()
	var folders: Array[String] = [loc]
	if loc.contains("_"):
		folders.append(loc.get_slice("_", 0))
	if not folders.has(ORIGINAL):
		folders.append(ORIGINAL)
	# Voices downloaded from the server (VoiceSync -> user://voice/) come first, so a new take the
	# admin chose plays without a game update; then the ones shipped in the build.
	for base in [DOWNLOADED, root]:
		for folder in folders:
			for ext in EXTENSIONS:
				var path := "%s/%s/%s.%s" % [base, folder, key, ext]
				if (base == DOWNLOADED and FileAccess.file_exists(path)) or ResourceLoader.exists(path):
					return path
	return ""


static func has(key: String) -> bool:
	return path_for(key) != ""


static func stream(key: String) -> AudioStream:
	var path := path_for(key)
	if path == "":
		return null
	if path.begins_with("user://"):
		return _load_file(path)   # downloaded: not a resource, read its bytes
	return load(path) as AudioStream


## Load an audio file from disk (user://) into a stream by its extension. The server sends wav; ogg
## and mp3 are handled too, in case a take is sent compressed.
static func _load_file(path: String) -> AudioStream:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	match path.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3
		_:
			return _wav_from_bytes(bytes)


## A WAV from the server: its takes are 24-bit PCM (19/10: read as 8-bit they played as loud noise
## three times too slow, "a voz da Hellem bugada"). Godot's own reader first; else 16-bit as is,
## 24-bit and 32-bit (int or float) brought down to 16.
static func _wav_from_bytes(bytes: PackedByteArray) -> AudioStream:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var native := AudioStreamWAV.load_from_buffer(bytes)
	if native != null and native.data.size() > 0:
		return native
	var fmt := bytes.decode_u16(20)   # 1 PCM, 3 float
	var channels := bytes.decode_u16(22)
	var rate := bytes.decode_u32(24)
	var bits := bytes.decode_u16(34)
	var i := 12
	while i + 8 <= bytes.size():
		var cid := bytes.slice(i, i + 4).get_string_from_ascii()
		var size := bytes.decode_u32(i + 4)
		if cid == "data":
			var raw := bytes.slice(i + 8, mini(i + 8 + int(size), bytes.size()))
			var wav := AudioStreamWAV.new()
			wav.mix_rate = int(rate)
			wav.stereo = channels >= 2
			if bits == 8:
				wav.format = AudioStreamWAV.FORMAT_8_BITS
				wav.data = raw
			else:
				wav.format = AudioStreamWAV.FORMAT_16_BITS
				wav.data = raw if bits == 16 else _to_16_bits(raw, bits, fmt == 3)
			return wav
		i += 8 + int(size) + (int(size) & 1)
	return null


## 24- or 32-bit samples (little-endian; 32 may be float) as 16-bit PCM.
static func _to_16_bits(raw: PackedByteArray, bits: int, is_float: bool) -> PackedByteArray:
	var step := bits / 8
	var n := raw.size() / step
	var out := PackedByteArray()
	out.resize(n * 2)
	for k in n:
		var v: int
		if is_float and bits == 32:
			v = int(clampf(raw.decode_float(k * 4), -1.0, 1.0) * 32767.0)
		else:
			v = raw.decode_s16(k * step + step - 2)   # (the top two bytes of each sample)
		out.encode_s16(k * 2, v)
	return out


## Seconds the recorded line lasts (0 without a recording).
static func length(key: String) -> float:
	var s := stream(key)
	return s.get_length() if s else 0.0
