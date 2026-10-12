extends GutTest
## Tutorial data (data/tutorial/<mission>.json): every text exists in both languages, every step
## condition is one the tutorial understands, every objective rule evaluates on a fresh mission.

const UI_CONDITIONS := ["looked", "unfocused", "waited"]
const UI_PREFIXES := ["near:", "focus:"]


func _texts(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for step in data.get("orientation", []):
		out.append(str(step["text"]))
	for rule in data.get("objectives", []):
		out.append(str(rule["text"]))
	if data.has("release"):
		out.append(str(data["release"]))
	return out


func test_every_tutorial_file() -> void:
	for mission in ["m01", "m02"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tutorial/%s.json" % mission))
		var sim := Simulation.create(mission)
		for locale in ["en", "pt_BR"]:
			TranslationServer.set_locale(locale)
			for key in _texts(data):
				assert_ne(tr(key), key, "%s: %s missing in %s" % [mission, key, locale])
		Settings.apply_all()
		for step in data["orientation"]:
			var done: Dictionary = step["done"]
			if done.has("ui"):
				var ui := str(done["ui"])
				var ok := UI_CONDITIONS.has(ui)
				for prefix in UI_PREFIXES:
					ok = ok or ui.begins_with(prefix)
				assert_true(ok, "%s: unknown ui condition %s" % [mission, ui])
			else:
				Condition.evaluate(done, sim)
		for rule in data["objectives"]:
			Condition.evaluate(rule["when"], sim)
		assert_true(Condition.evaluate((data["objectives"] as Array).back()["when"], sim), "%s: the last rule is the fallback" % mission)
