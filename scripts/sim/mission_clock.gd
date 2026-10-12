class_name MissionClock
extends RefCounted
## Mission time in game seconds since midnight of the mission day. Real time is multiplied by
## `scale`; long actions jump ahead through Simulation.advance().

var time_s: float = 0.0
var scale: float = 2.0


static func parse(hhmm: String) -> float:
	var parts := hhmm.strip_edges().split(":")
	var seconds := int(parts[0]) * 3600 + int(parts[1]) * 60
	if parts.size() > 2:
		seconds += int(parts[2])
	return float(seconds)


static func format(t: float, with_seconds: bool = false) -> String:
	var total := int(floor(t))
	var h := (total / 3600) % 24
	var m := (total / 60) % 60
	if with_seconds:
		return "%02d:%02d:%02d" % [h, m, total % 60]
	return "%02d:%02d" % [h, m]


func is_after(hhmm: String) -> bool:
	return time_s >= parse(hhmm)


func to_dict() -> Dictionary:
	return {"time_s": time_s, "scale": scale}


func from_dict(d: Dictionary) -> void:
	time_s = float(d.get("time_s", 0.0))
	scale = float(d.get("scale", 2.0))
