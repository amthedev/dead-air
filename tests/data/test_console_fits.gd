extends GutTest
## Every live part laid over a console model has a measured fit (dev/fit_overlays.tscn): found
## where it was looked for, about the size expected, and seated close to the panel.

func test_every_overlay_is_measured() -> void:
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/console_overlays.json"))
	var fits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/console_fits.json"))
	for path in specs:
		if str(path).begins_with("_"):
			continue
		for part in specs[path]:
			var spec: Dictionary = specs[path][part]
			var fit: Dictionary = (fits.get(path, {}) as Dictionary).get(part, {})
			assert_false(fit.is_empty(), "%s %s has no fit: run dev/fit_overlays.tscn" % [path.get_file(), part])
			if fit.is_empty():
				continue
			var size := Vector2(fit["size"][0], fit["size"][1])
			var hint := Vector2(spec["hint"][0], spec["hint"][1])
			assert_between(size.x / hint.x, 0.55, 1.35, "%s %s width" % [path.get_file(), part])
			assert_between(size.y / hint.y, 0.4, 1.35, "%s %s height" % [path.get_file(), part])
			assert_lte(float(fit["clearance"]), 0.0025, "%s %s sits within 2.5 mm of its face" % [path.get_file(), part])
			var seed := Vector2(spec["seed"][0], spec["seed"][1])
			var at := Vector2(fit["origin"][0], fit["origin"][1])
			assert_lt(at.distance_to(seed), maxf(hint.x, hint.y) * 0.6, "%s %s found near where it was looked for" % [path.get_file(), part])
