class_name Anomalies
extends Node
## Small wrong things in the station from one night to the next, never explained (data/anomalies.json;
## Allan, 15/10): the radio room's chair turned to face somewhere else, its clock stopped at 23:47, a
## note on the desk in the operator's own handwriting he does not remember writing. And once a
## night, the room goes quiet and three knocks come from behind a wall; again from behind the other
## one; and a last three from inside the room. Nothing follows them.

const DATA := "res://data/anomalies.json"
const KNOCK_GAPS := [0.0, 7.0, 16.0]   # seconds from the first set to each of the three
const SILENCE_DB := -40.0

var station: Station
var _night: Dictionary = {}
var _played_for := 0.0
var _knocks_done := false
var _knocks: Array = []   # [[time, position]] still to come
var _t := 0.0
var _ambience_db := 0.0


func _init(p_station: Station) -> void:
	station = p_station


func _ready() -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_night = all.get(Sim.sim.mission_id, {})
	_apply.call_deferred()


func _apply() -> void:
	if _night.has("chair_turn"):
		var chair := station.get_node_or_null("RadioChair") as Node3D
		if chair:
			chair.rotation_degrees.y += float(_night["chair_turn"])
	if _night.has("stopped_clock") and not station._clocks.is_empty():
		station._clocks[0]["stopped"] = float(MissionClock.parse(str(_night["stopped_clock"])))
	if _night.has("note"):
		_desk_note(tr(str(_night["note"])))


## A square of yellow paper on the radio desk, a few words in pencil.
func _desk_note(text: String) -> void:
	var paper := StationBuilder.box(station, Vector3(0.075, 0.002, 0.075), Vector3(0.42, 0.736, -7.62), StationBuilder.paint(Color(0.95, 0.85, 0.42), 0.9))
	paper.name = "AnomalyNote"
	paper.rotation_degrees.y = 17.0
	var ink := Label3D.new()
	ink.text = text
	ink.font_size = 20
	ink.pixel_size = 0.0007
	ink.modulate = Color(0.15, 0.15, 0.2)
	ink.outline_size = 0
	ink.width = 95.0
	ink.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ink.rotation_degrees = Vector3(-90, 17, 0)
	ink.position = Vector3(0.42, 0.7385, -7.62)
	station.add_child(ink)
	var read := Interactable.new("anomaly.note", Vector3(0.12, 0.08, 0.12))
	read.position = Vector3(0.42, 0.75, -7.62)
	station.add_child(read)
	read.used.connect(func(_p: Node) -> void: station.note("\"%s\"" % text, 4.0))


func _process(delta: float) -> void:
	_t += delta
	if not _night.has("knocks"):
		return
	if not _knocks_done and _t >= float(_night["knocks"].get("at", 240.0)) and station.player.console == null \
			and not Sim.sim.fire.burning():
		_start_knocks()
	while not _knocks.is_empty() and _t >= float(_knocks[0][0]):
		var k: Array = _knocks.pop_front()
		_knock_at(k[1])
		if _knocks.is_empty():
			_fade_ambience(_ambience_db, 3.5, 3.0)   # (back to where the player's settings had it)


## Quiet first; then behind one wall, behind the opposite one, and last inside the room.
func _start_knocks() -> void:
	_knocks_done = true
	var p := station.player
	var right := p.global_basis.x
	var ahead := -p.global_basis.z
	var at := p.global_position + Vector3(0, 1.2, 0)
	var bus := AudioServer.get_bus_index("Ambience")
	_ambience_db = AudioServer.get_bus_volume_db(bus) if bus >= 0 else 0.0
	_fade_ambience(_ambience_db + SILENCE_DB, 1.5, 0.0)
	var start := _t + 2.5
	_knocks = [[start + KNOCK_GAPS[0], at - right * 3.0], [start + KNOCK_GAPS[1], at + right * 3.0],
		[start + KNOCK_GAPS[2], at + ahead * 1.3]]


## Three knocks a beat apart, the last a little late.
func _knock_at(pos: Vector3) -> void:
	for i in 3:
		get_tree().create_timer(0.0 + i * 0.42 + (0.12 if i == 2 else 0.0)).timeout.connect(func() -> void:
			AudioDirector.play_at("knock", pos, station, -4.0, randf_range(0.95, 1.03)))


## Leaving the night mid-silence (a load, the menu, the end): the room tone back as it was (it
## stayed muted until the game was closed; R2 review).
func _exit_tree() -> void:
	if _knocks_done and _ambience_db != 0.0 or _knocks_done:
		var bus := AudioServer.get_bus_index("Ambience")
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, _ambience_db)


func _fade_ambience(to_db: float, seconds: float, delay: float) -> void:
	var bus := AudioServer.get_bus_index("Ambience")
	if bus < 0:
		return
	var from := AudioServer.get_bus_volume_db(bus)
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(bus, v), from, to_db, seconds)
