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


## A minimal WAV reader (PCM 16-bit, the server's format): enough to play a recorded take.
static func _wav_from_bytes(bytes: PackedByteArray) -> AudioStream:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var channels := bytes.decode_u16(22)
	var rate := bytes.decode_u32(24)
	var bits := bytes.decode_u16(34)
	# find the "data" chunk
	var i := 12
	while i + 8 <= bytes.size():
		var cid := bytes.slice(i, i + 4).get_string_from_ascii()
		var size := bytes.decode_u32(i + 4)
		if cid == "data":
			var wav := AudioStreamWAV.new()
			wav.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
			wav.mix_rate = int(rate)
			wav.stereo = channels >= 2
			wav.data = bytes.slice(i + 8, i + 8 + int(size))
			return wav
		i += 8 + int(size)
	return null


## Seconds the recorded line lasts (0 without a recording).
static func length(key: String) -> float:
	var s := stream(key)
	return s.get_length() if s else 0.0
