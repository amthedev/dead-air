extends Node
## Steam (GodotSteam GDExtension, addons/godotsteam): achievements when a night ends, and rich
## presence ("Night 3 · 03:12"). The saves reach Steam Cloud by Auto-Cloud, set on Steamworks, with
## no code (docs/STEAM.md). Only an exported build with the "steam" feature talks to Steam; the
## editor, the tests and a build started without the Steam client run without it, unchanged.
## data/steam.json: the app id and the achievements (their rules: earned()).

signal achievement_unlocked(id: String)
## The Steam overlay opened (Shift+Tab, or the Deck's Steam button): the night pauses.
signal overlay_opened

const DATA := "res://data/steam.json"
const PRESENCE_EVERY := 30.0   # seconds between rich presence updates (the clock moves on)

var active: bool = false
var _steam: Object
var _achievements: Array = []
var _presence_left: float = 0.0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_achievements = data.get("achievements", [])
	Sim.ended.connect(_on_night_ended)
	if not (OS.has_feature("steam") or OS.get_cmdline_user_args().has("--steam")) or not Engine.has_singleton("Steam"):
		return
	_steam = Engine.get_singleton("Steam")
	var init: Dictionary = _steam.call("steamInitEx", int(data.get("app_id", 480)), true)   # callbacks run by GodotSteam
	active = int(init.get("status", 1)) == 0
	if not active:
		print("steam: off (%s)" % str(init.get("verbal", "")))
		return
	_steam.connect("overlay_toggled", func(shown: bool, _by_user: bool, _app_id: int) -> void:
		if shown:
			overlay_opened.emit())


func _process(delta: float) -> void:
	if not active:
		return
	_presence_left -= delta
	if _presence_left <= 0.0:
		_presence_left = PRESENCE_EVERY
		_steam.call("setRichPresence", "status", presence_text())


## What friends see: the night and its clock, or the menu.
func presence_text() -> String:
	if Sim.sim == null or Sim.sim.ended:
		return tr("presence.menu")
	return tr("presence.night") % [int(Sim.sim.mission_data().get("day", 0)), MissionClock.format(Sim.sim.clock.time_s)]   # (the day, as the game says it)


func _on_night_ended(outcome: String) -> void:
	if Sim.sim == null:
		return
	var results := Sim.sim.campaign_results()
	for id in earned_now(_achievements, str(Sim.sim.mission_id), outcome, results, _unlocked()):
		unlock(id)


func unlock(id: String) -> void:
	achievement_unlocked.emit(id)
	if not active:
		return
	var state: Dictionary = _steam.call("getAchievement", id)
	if not bool(state.get("achieved", false)):
		_steam.call("setAchievement", id)
		_steam.call("storeStats")


## On a Steam Deck a text field has no keyboard: Steam's floating one opens over it when it takes
## the focus, and types into it as a keyboard would.
func keyboard_for(field: LineEdit) -> void:
	field.focus_entered.connect(func() -> void:
		if active and bool(_steam.call("isSteamRunningOnSteamDeck")):
			var r := field.get_global_rect()
			_steam.call("showFloatingGamepadTextInput", 0, int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)))


func _unlocked() -> Array[String]:
	var out: Array[String] = []
	if active:
		for spec: Dictionary in _achievements:
			var state: Dictionary = _steam.call("getAchievement", str(spec["id"]))
			if bool(state.get("achieved", false)):
				out.append(str(spec["id"]))
	return out


## The achievements a night's end earns (rules from data/steam.json): its mission, one of its
## outcomes, campaign results that match; and those whose 'all' list is then complete.
static func earned_now(specs: Array, mission: String, outcome: String, results: Dictionary, unlocked: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for spec: Dictionary in specs:
		if spec.has("all"):
			continue
		if spec.has("mission") and str(spec["mission"]) != mission:
			continue
		if spec.has("outcome") and not (spec["outcome"] as Array).has(outcome):
			continue
		var matches := true
		for key in spec.get("result", {}):
			if not results.has(key) or results[key] != spec["result"][key]:
				matches = false
		if matches:
			out.append(str(spec["id"]))
	var have := unlocked.duplicate()
	have.append_array(out)
	for spec: Dictionary in specs:
		if spec.has("all") and not have.has(str(spec["id"])):
			var complete := true
			for need in spec["all"]:
				if not have.has(str(need)):
					complete = false
			if complete:
				out.append(str(spec["id"]))
	return out
