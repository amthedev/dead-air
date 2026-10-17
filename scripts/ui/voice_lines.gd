class_name VoiceLines
extends RefCounted
## Recorded voice for a story line, when the dub has it (docs/DUBLAGEM.md): one file per line key,
## res://assets/audio/voice/<locale>/<key>.ogg (or .wav/.mp3), e.g. voice/pt_BR/m01.mara.contact_1.ogg.
## A line without a file keeps the radio's babble under its subtitle, so the dub can arrive in parts.

const ROOT := "res://assets/audio/voice"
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
	for folder in folders:
		for ext in EXTENSIONS:
			var path := "%s/%s/%s.%s" % [root, folder, key, ext]
			if ResourceLoader.exists(path):
				return path
	return ""


static func has(key: String) -> bool:
	return path_for(key) != ""


static func stream(key: String) -> AudioStream:
	var path := path_for(key)
	return load(path) as AudioStream if path != "" else null


## Seconds the recorded line lasts (0 without a recording).
static func length(key: String) -> float:
	var s := stream(key)
	return s.get_length() if s else 0.0
