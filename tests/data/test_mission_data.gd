extends GutTest
## Validates every reference in mission data so content mistakes fail in CI, not in play.

const MISSIONS := ["m01", "m02", "m03", "m04", "m05"]

var _translations: Dictionary = {}   # key -> {en, pt_BR}


func before_all() -> void:
	for file in DirAccess.get_files_at("res://data/i18n/"):
		if file.get_extension() == "csv":
			_load_csv("res://data/i18n/" + file)


func _load_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < header.size() or row[0] == "":
			continue
		var entry := {}
		for i in range(1, header.size()):
			entry[header[i]] = row[i]
		_translations[row[0]] = entry


func test_files_parse() -> void:
	for id in MISSIONS:
		var data := MissionData.load_mission(id)
		assert_eq(data.errors, [] as Array[String], "mission %s" % id)


func test_every_line_key_is_translated() -> void:
	for id in MISSIONS:
		var data := MissionData.load_mission(id)
		var keys: Array[String] = []
		_collect_line_keys(data.events, keys)
		_collect_line_keys(data.routes, keys)
		_collect_line_keys(data.mission, keys)
		var direct := ["m01.mara.contact_2", "m01.mara.where", "m01.mara.how_know", "m01.mara.trust_me_ok",
				"m01.mara.trust_me_no", "m01.mara.voice_q", "m01.mara.overpass_ok", "m01.mara.arrive",
				"m01.mara.recorder", "m01.mara.last", "m02.mara.busy", "m02.mara.sleepy", "m02.mara.on_it", "m02.mara.no"]
		for key in direct:
			if key.begins_with(id):
				keys.append(key)   # lines the Simulation says directly
		assert_gt(keys.size(), 10)
		for key in keys:
			assert_true(_translations.has(key), "missing translation key %s" % key)
			if _translations.has(key):
				for lang in ["en", "pt_BR"]:
					assert_ne(str(_translations[key].get(lang, "")), "", "%s has no %s text" % [key, lang])


## mission.json "report_variants" (EndingCard.report_variant): every variant names lines that exist,
## in both languages, for an outcome the chapter has.
func test_report_variants_have_lines() -> void:
	for id in MISSIONS:
		var data := MissionData.load_mission(id)
		var variants: Dictionary = data.mission.get("report_variants", {})
		for outcome in variants:
			assert_true(_translations.has("end.%s.title" % outcome), "%s: report variants for unknown outcome %s" % [id, outcome])
			for rule: Dictionary in variants[outcome]:
				assert_true(rule.has("variant") and rule.has("when"), "%s/%s: a variant needs 'when' and 'variant'" % [id, outcome])
				var found := 0
				for part in ["decided", "other"]:
					var key := "end.%s.%s.%s" % [outcome, part, rule.get("variant", "")]
					if _translations.has(key):
						found += 1
						for lang in ["en", "pt_BR"]:
							assert_ne(str(_translations[key].get(lang, "")), "", "%s has no %s text" % [key, lang])
				assert_gt(found, 0, "%s/%s: variant %s has no lines" % [id, outcome, rule.get("variant", "")])


func test_conditions_and_effects_use_known_keys() -> void:
	for id in MISSIONS:
		var data := MissionData.load_mission(id)
		var problems: Array[String] = []
		for doc in [data.mission, data.power, data.signals, data.events, data.routes]:
			_check_node(doc, "", problems)
		assert_eq(problems, [] as Array[String])


func test_references_resolve() -> void:
	for id in MISSIONS:
		var sim := Simulation.create(id)
		var data := MissionData.load_mission(id)
		var loads := sim.power.ids()
		var problems: Array[String] = []
		for sig in data.signals["signals"]:
			if not data.signals["sources"].has(sig["source"]):
				problems.append("%s: unknown source %s" % [sig["id"], sig["source"]])
			for dep in sig.get("depends_on", []):
				if not sim.signals.is_defined(dep):
					problems.append("%s: unknown dependency %s" % [sig["id"], dep])
			for claim in sig.get("claims", []):
				if not data.mission["facts"].has(claim["fact"]):
					problems.append("%s: claim about unknown fact %s" % [sig["id"], claim["fact"]])
		_check_refs(data, loads, sim, problems)
		for route in data.routes["persuasion"]:
			if not sim.mara.has_route(route):
				problems.append("persuasion for unknown route %s" % route)
			for ev in data.routes["persuasion"][route].get("evidence", []):
				if not sim.signals.is_defined(ev):
					problems.append("persuasion %s: unknown evidence %s" % [route, ev])
		assert_eq(problems, [] as Array[String])


# ---------------------------------------------------------------- walkers

func _collect_line_keys(node: Variant, out: Array[String]) -> void:
	if node is Dictionary:
		for k in node:
			if k in ["mara_say", "radio_say", "teo_say", "ensaio_say", "start_line", "refuse_line", "done_line", "wait_line", "mid_line", "counter",
					"line", "accept_line", "title_key", "trust_line", "not_ready_line", "burn_line", "dodge_line"] and node[k] is String:
				out.append(node[k])
			elif k == "counters" and node[k] is Dictionary:
				for v in node[k].values():
					out.append(str(v))
			elif k in ["analysis_hints", "focus_lines"] and node[k] is Dictionary:
				for v in node[k].values():
					out.append(str(v))
			else:
				_collect_line_keys(node[k], out)
	elif node is Array:
		for v in node:
			_collect_line_keys(v, out)


## Conditions live under these keys; effects under these.
const CONDITION_KEYS := ["when", "requires", "available_when", "gain_when", "accept_when",
	"progress_when", "extra_unless", "if", "steady_when", "refuse_when", "settled_when", "live_when", "idle_when", "map_hidden_when"]
const EFFECT_KEYS := ["do", "then", "else", "on_complete", "on_pulse_done", "teo_answer", "on_accept",
	"on_start", "on_arrive", "on_received", "after_carry", "on_won"]


func _check_node(node: Variant, path: String, problems: Array[String]) -> void:
	if node is Dictionary:
		for k in node:
			var child_path := "%s/%s" % [path, k]
			if k == "node_events":   # chapter 4: {node id: effects}
				for id in node[k]:
					_check_effects(node[k][id], "%s/%s" % [child_path, id], problems)
			elif k in CONDITION_KEYS:
				_check_condition(node[k], child_path, problems)
			elif k in EFFECT_KEYS:
				_check_effects(node[k], child_path, problems)
			else:
				_check_node(node[k], child_path, problems)
	elif node is Array:
		for i in node.size():
			_check_node(node[i], "%s[%d]" % [path, i], problems)


func _check_condition(cond: Variant, path: String, problems: Array[String]) -> void:
	if not cond is Dictionary:
		problems.append("%s: condition is not an object" % path)
		return
	for k in cond:
		if not Condition.known_keys().has(k):
			problems.append("%s: unknown condition key '%s'" % [path, k])
	for k in ["all", "any"]:
		if cond.has(k):
			for sub in cond[k]:
				_check_condition(sub, path + "/" + k, problems)
	if cond.has("not"):
		_check_condition(cond["not"], path + "/not", problems)


func _check_effects(effects: Variant, path: String, problems: Array[String]) -> void:
	if not effects is Array:
		problems.append("%s: effects must be a list" % path)
		return
	for e in effects:
		for k in e:
			if not Simulation.known_effects().has(k):
				problems.append("%s: unknown effect '%s'" % [path, k])
		if e.has("if"):
			_check_condition(e["if"], path + "/if", problems)
			_check_effects(e.get("then", []), path + "/then", problems)
			_check_effects(e.get("else", []), path + "/else", problems)


func _check_refs(data: MissionData, loads: Array, sim: Simulation, problems: Array[String]) -> void:
	var stack: Array = [data.mission, data.signals, data.events, data.routes, data.power]
	while not stack.is_empty():
		var node: Variant = stack.pop_back()
		if node is Dictionary:
			for k in node:
				var v: Variant = node[k]
				if k in ["power_on", "power_ready"] and not loads.has(v):
					problems.append("unknown load %s" % v)
				elif k in ["discovered", "discover"] and not sim.signals.is_defined(str(v)):
					problems.append("unknown signal %s" % v)
				elif k == "mara_route" and not sim.mara.has_route(str(v)):
					problems.append("unknown route %s" % v)
				elif k == "fact" and v is String and not data.mission["facts"].has(v) and node.has("eq"):
					problems.append("condition on unknown fact %s" % v)
				else:
					stack.append(v)
		elif node is Array:
			stack.append_array(node)
