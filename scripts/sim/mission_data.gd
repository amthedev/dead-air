class_name MissionData
extends RefCounted
## Loads a mission folder (data/missions/<id>/) into plain dictionaries.

var mission: Dictionary = {}
var power: Dictionary = {}
var signals: Dictionary = {}
var events: Dictionary = {}
var routes: Dictionary = {}
var errors: Array[String] = []


static func load_mission(id: String) -> MissionData:
	var data := MissionData.new()
	var dir := "res://data/missions/%s/" % id
	data.mission = data._read(dir + "mission.json")
	data.power = data._read(dir + "power.json")
	data.signals = data._read(dir + "signals.json")
	data.events = data._read(dir + "events.json")
	data.routes = data._read(dir + "routes.json")
	return data


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("missing file %s" % path)
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s:%d %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s: root must be an object" % path)
		return {}
	return json.data
