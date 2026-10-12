class_name RailYard
extends CitySet
## CAM-02, the rail yard (MISSION_01 §4). Reliable feed: rain, the tipped freight car across the
## main track and the west gate with a chain. Mara crosses it live if she takes the long route.

const PATH := [Vector3(9, 0, 4), Vector3(4, 0, -2), Vector3(-1, 0, -6), Vector3(-5, 0, -9), Vector3(-12, 0, -14)]
const OVERPASS_PATH := [Vector3(9, 0, 4), Vector3(6, 0, -3), Vector3(4, 3.5, -10), Vector3(-6, 3.5, -12), Vector3(-12, 0, -14)]


func _build() -> void:
	camera.position = Vector3(10.0, 6.5, 9.0)
	camera.look_at(Vector3(-2.0, 0.5, -8.0), Vector3.UP)
	block(Vector3(40, 0.2, 40), Vector3(0, -0.1, -6), Color(0.13, 0.12, 0.11))
	for x in [-3.0, 3.0]:
		for rail in [-0.7, 0.7]:
			block(Vector3(0.1, 0.12, 40), Vector3(x + rail, 0.06, -6), Color(0.35, 0.33, 0.3))
	for z in range(-24, 14, 1):
		for x in [-3.0, 3.0]:
			block(Vector3(2.0, 0.08, 0.22), Vector3(x, 0.03, z), Color(0.2, 0.17, 0.14))
	# Freight car tipped on its side across the main track.
	block(Vector3(12.0, 2.6, 3.0), Vector3(0.0, 1.3, -4.0), Color(0.3, 0.18, 0.12), Vector3(0, 28, 82))
	# West gate: fence and a chained gate.
	block(Vector3(0.1, 2.2, 14.0), Vector3(-9.0, 1.1, -12.0), Color(0.3, 0.32, 0.3))
	block(Vector3(0.15, 2.0, 3.0), Vector3(-9.0, 1.0, -8.5), Color(0.38, 0.4, 0.38))
	block(Vector3(0.25, 0.08, 0.6), Vector3(-9.0, 1.1, -8.5), Color(0.6, 0.6, 0.55))
	# Overpass (the way around).
	block(Vector3(3.0, 0.4, 18.0), Vector3(2.0, 3.6, -11.0), Color(0.25, 0.25, 0.24), Vector3(0, 70, 0))
	for p in [Vector3(6.0, 1.8, -8.0), Vector3(-2.0, 1.8, -13.5)]:
		block(Vector3(0.6, 3.6, 0.6), p, Color(0.25, 0.25, 0.24))
	# One sodium yard light still working.
	var light := lamp_post(Vector3(6.0, 0, -1.0), 8.0)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 3.0
	add_rain(Vector3(22, 12, 20), Vector3(-2, 10, -10))


var _follower: Node3D


## Recording "cam02_d3" (D3 02:09:30 onwards, 6 s per second): Mara crosses the yard looking back
## twice; forty seconds later a second figure with her exact gait follows the same line.
func pose_recording(_recording: String, t: float) -> void:
	set_rain(true)
	place_on_path(PackedVector3Array(PATH), clampf((t - 1.0) / 7.0, 0.0, 1.0))
	var m := mara_figure()
	m.visible = t > 1.0 and t < 8.2
	if fmod(t, 3.0) < 0.5 and m.visible:
		m.rotate_y(PI * 0.8)   # glancing back
	if _follower == null:
		_follower = mara_figure().duplicate() as Node3D
		add_child(_follower)
	var f := clampf((t - 7.6) / 7.0, 0.0, 1.0)
	_follower.visible = t > 7.6 and t < 14.8
	var path := PackedVector3Array(PATH)
	var idx := mini(int(f * (path.size() - 1)), path.size() - 2)
	var local := f * (path.size() - 1) - idx
	_follower.position = path[idx].lerp(path[idx + 1], local)
	var dir := path[idx + 1] - path[idx]
	_follower.look_at(_follower.position + Vector3(dir.x, 0, dir.z), Vector3.UP)


func sync(sim: Simulation) -> void:
	set_rain(true)
	var m := mara_figure()
	m.visible = false
	if sim.mara.state != MaraAgent.EN_ROUTE or sim.mara.route_id != "long":
		return
	var seg := sim.mara.current_segment()
	var minutes := float(seg.get("minutes", 1.0))
	if seg.get("id", "") == "yard_street":
		var progress := sim.mara.segment_elapsed / (minutes * 60.0)
		if progress > 0.7:
			place_on_path(PackedVector3Array([PATH[0], PATH[0] + Vector3(0, 0, 2)]), 1.0 - (progress - 0.7) / 0.3)
	elif seg.get("id", "") == "yard_cross":
		var extra := 0.0 if sim.world.is_flag("mara.knows_overpass") else float(seg.get("extra_minutes", 0.0))
		var progress := sim.mara.segment_elapsed / ((minutes + extra) * 60.0)
		var path: Array = OVERPASS_PATH if sim.world.is_flag("mara.knows_overpass") else PATH
		place_on_path(PackedVector3Array(path), progress)
