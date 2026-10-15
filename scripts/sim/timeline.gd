class_name Timeline
extends RefCounted
## Chapter 3 (CHAPTER_03 §2.2): rebuilding what happened from clips, by cause and effect rather
## than by their stamps. Each thread (a place, e.g. "aurora") gathers clips (signals) on two
## strings: "tonight" and "other" (does not fit tonight). The player orders them; a check says only
## whether the montage holds and how many pieces are out of place. A montage that holds yields the
## deductions whose clips it contains.
##
## signals.json "timeline": {thread: {
##     "tonight": [ids], "other": [ids],            # the true string of every clip
##     "links": [[cause, effect], ...],              # cause must come before effect on its string
##     "check_seconds": 120,                         # game time one check costs
##     "deductions": [{"needs": [ids], "produces": id}, ...]}}

var _threads: Dictionary = {}       # thread -> definition
## The player's current montage per thread: {"tonight": [ids], "other": [ids]}.
var arrangement: Dictionary = {}
var checks: Dictionary = {}         # thread -> number of checks made
var last_result: Dictionary = {}    # thread -> {ok, errors}
## Threads the player has begun arranging (a move, an arrangement or a check): from then on a new
## clip goes to the end of tonight's string, so nothing already pinned shifts under the pointer.
var touched: Dictionary = {}        # thread -> true


func setup(data: Dictionary) -> void:
	_threads = data.duplicate(true)
	for thread in _threads:
		arrangement[thread] = {"tonight": [], "other": []}


func threads() -> Array:
	return _threads.keys()


func has_thread(thread: String) -> bool:
	return _threads.has(thread)


func definition(thread: String) -> Dictionary:
	return _threads.get(thread, {})


## Which thread a clip belongs to ("" when it is not a clip).
func thread_of(clip: String) -> String:
	for thread in _threads:
		var def: Dictionary = _threads[thread]
		if (def.get("tonight", []) as Array).has(clip) or (def.get("other", []) as Array).has(clip):
			return str(thread)
	return ""


func check_seconds(thread: String) -> float:
	return float((_threads.get(thread, {}) as Dictionary).get("check_seconds", 120.0))


## A newly discovered clip goes on the "tonight" string, placed by its stamp among the others
## (the player's first, naive montage is the clock's). Once the player has begun arranging the
## thread it goes to the end of that string instead: a clip slipped into the middle shifted every
## card after it, and a click meant for one landed on its neighbour (playtest 15/10: A3 came in at
## place 2 while the player was at the radio, and his next ↕ sent it down).
func add_clip(clip: String, stamp_s: float, stamp_of: Callable) -> void:
	var thread := thread_of(clip)
	if thread == "":
		return
	var row: Array = arrangement[thread]["tonight"]
	if row.has(clip) or (arrangement[thread]["other"] as Array).has(clip):
		return
	var at := row.size()
	for i in (0 if touched.has(thread) else row.size()):
		if float(stamp_of.call(str(row[i]))) > stamp_s:
			at = i
			break
	row.insert(at, clip)


## Replaces the montage of a thread. Only clips already on it are kept (no new ones smuggled in),
## and every clip already on it must still be there.
func arrange(thread: String, tonight: Array, other: Array) -> bool:
	if not arrangement.has(thread):
		return false
	var before: Array = (arrangement[thread]["tonight"] as Array) + (arrangement[thread]["other"] as Array)
	var after: Array = tonight + other
	if before.size() != after.size():
		return false
	for id in after:
		if not before.has(id) or after.count(id) != 1:
			return false
	arrangement[thread] = {"tonight": tonight.duplicate(), "other": other.duplicate()}
	touched[thread] = true
	return true


## Moves one clip: by `step` places along its string, or to the other string (`swap`).
func move(thread: String, clip: String, step: int, swap: bool) -> bool:
	if not arrangement.has(thread):
		return false
	var rows: Dictionary = arrangement[thread]
	for row_name in ["tonight", "other"]:
		var row: Array = rows[row_name]
		var i := row.find(clip)
		if i < 0:
			continue
		touched[thread] = true
		if swap:
			row.remove_at(i)
			var dest: Array = rows["other" if row_name == "tonight" else "tonight"]
			dest.append(clip)
		else:
			var j := clampi(i + step, 0, row.size() - 1)
			row.remove_at(i)
			row.insert(j, clip)
		return true
	return false


## Pieces out of place in the current montage: clips on the wrong string, plus causes placed after
## their effects among the clips that are on their right string (a misplaced clip counts once).
func errors(thread: String) -> int:
	var def: Dictionary = _threads.get(thread, {})
	var rows: Dictionary = arrangement.get(thread, {"tonight": [], "other": []})
	var count := 0
	for row_name in ["tonight", "other"]:
		for clip in rows[row_name]:
			if not (def.get(row_name, []) as Array).has(clip):
				count += 1
	for link in def.get("links", []):
		for row_name in ["tonight", "other"]:
			var truth: Array = def.get(row_name, [])
			if not (truth.has(link[0]) and truth.has(link[1])):
				continue
			var row: Array = rows[row_name]
			var a := row.find(link[0])
			var b := row.find(link[1])
			if a >= 0 and b >= 0 and a > b:
				count += 1
	return count


## Checks the montage. Returns {"ok", "errors", "deductions": [ids that the montage now proves]}.
func check(thread: String) -> Dictionary:
	checks[thread] = int(checks.get(thread, 0)) + 1
	touched[thread] = true
	var n := errors(thread)
	var proven: Array[String] = []
	if n == 0:
		var placed: Array = (arrangement[thread]["tonight"] as Array) + (arrangement[thread]["other"] as Array)
		for d in (_threads[thread] as Dictionary).get("deductions", []):
			var ready := true
			for id in d.get("needs", []):
				ready = ready and placed.has(id)
			if ready:
				proven.append(str(d["produces"]))
	last_result[thread] = {"ok": n == 0, "errors": n}
	return {"ok": n == 0, "errors": n, "deductions": proven}


func to_dict() -> Dictionary:
	return {"arrangement": arrangement.duplicate(true), "checks": checks.duplicate(), "last": last_result.duplicate(true)}


## `stamp_of` (clip -> its stamp's time): tonight's string out of stamp order was being arranged.
func from_dict(d: Dictionary, stamp_of: Callable = Callable()) -> void:
	for thread in d.get("arrangement", {}):
		var rows: Dictionary = d["arrangement"][thread]
		arrangement[str(thread)] = {"tonight": (rows["tonight"] as Array).duplicate(), "other": (rows["other"] as Array).duplicate()}
	checks = (d.get("checks", {}) as Dictionary).duplicate()
	last_result = (d.get("last", {}) as Dictionary).duplicate(true)
	# Not saved (the save keeps its shape): a thread checked, with a clip on the other string, or
	# with tonight's string out of stamp order, was being arranged.
	touched.clear()
	for thread in arrangement:
		var tonight: Array = arrangement[thread]["tonight"]
		var by_stamp := tonight.duplicate()
		if stamp_of.is_valid():
			by_stamp.sort_custom(func(a: Variant, b: Variant) -> bool: return float(stamp_of.call(str(a))) < float(stamp_of.call(str(b))))
		if int(checks.get(thread, 0)) > 0 or not (arrangement[thread]["other"] as Array).is_empty() or by_stamp != tonight:
			touched[str(thread)] = true
