class_name StoryText
extends RefCounted
## Story text with the player's own name in it (Allan: "the player chooses the character's name").
## Lines, documents and tapes may carry {operator}; it becomes the name typed at the start.

const MAX_NAME := 18


static func operator_name() -> String:
	var name := str(Settings.get_value("player/name")).strip_edges()
	return name if name != "" else TranslationServer.translate("player.default_name")


static func line(key: String) -> String:
	return fill(TranslationServer.translate(key))


static func fill(text: String) -> String:
	return text.replace("{operator}", operator_name())
