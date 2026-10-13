class_name RailYard
extends CitySet
## CAM-02, the rail yard (MISSION_01 §4). Reliable feed: rain, the tipped freight car across the
## main track and the west gate with a chain. Mara crosses it live if she takes the long route.

# Both lines skirt the tipped freight car (centre (0, −4), lying across the track at 28°) on the
# camera side, so the CCTV sees her pass.
const PATH := [Vector3(9, 0, 4.5), Vector3(3, 0, 4.6), Vector3(-2, 0, 4.2), Vector3(-6, 0, 1.0), Vector3(-7.5, 0, -3.5), Vector3(-8.6, 0, -8.5)]
const OVERPASS_PATH := [Vector3(9, 0, 4), Vector3(9.0, 0, 2.0), Vector3(9.0, 0, 0.5), Vector3(7.0, 3.5, -8.0), Vector3(-10.5, 3.5, -12.6), Vector3(-15.0, 0, -13.6)]


func _build() -> void:
	camera.position = Vector3(6.5, 4.4, 7.0)
	camera.fov = 54.0
	camera.look_at(Vector3(-3.0, 0.4, -0.5), Vector3.UP)
	slab(Vector3(160, 0.2, 160), Vector3(0, -0.1, -6), "ground")
	# Two tracks: rails seated on the sleepers (QA: they were sunk 7 cm into them).
	var track := Node3D.new()
	track.name = "Tracks"
	add_child(track)
	for x in [-3.0, 3.0]:
		for rail in [-0.7, 0.7]:
			StationBuilder.box(track, Vector3(0.1, 0.12, 40), Vector3(x + rail, 0.13, -6), StationBuilder.surface("rust"))
	for z in range(-24, 14, 1):
		for x in [-3.0, 3.0]:
			StationBuilder.box(track, Vector3(2.0, 0.08, 0.22), Vector3(x, 0.03, z), StationBuilder.surface("concrete_old"))
	# Freight car tipped on its side across the main track.
	var car := _prop("res://assets/models/city/freight_car.glb", Vector3(0.0, 1.45, -4.0), 28.0)
	car.rotation_degrees.x = 82.0   # tipped onto its side
	_grime(car)
	# West gate: fence and a chained gate.
	# West fence: CC0 chain-link panels along x = −9 (the chained gate is the Meshy model).
	var fence := Node3D.new()
	fence.name = "WestFence"
	add_child(fence)
	var fz := -21.0
	while fz < -3.0:
		var clear := fz + 1.95 < -9.9 or fz > -7.1   # panels stop at the gate (2.7 m wide at z −8.5)
		if clear:
			Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_double", Vector3(-9.0, 0, fz), 90.0, "city")
		if fz < -9.95 or fz > -7.05:   # the gate has its own posts
			Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_post", Vector3(-9.0, 0, fz), 0.0, "city")
		fz += 1.95
	_prop("res://assets/models/city/yard_gate.glb", Vector3(-9.0, 0, -8.5), 90.0)
	# Footbridge over the tracks (the way around): a ramp up beside the east track, a deck over both
	# tracks and the fence on four piers, a ramp down outside the yard. Mara walks its top.
	var p: Array = OVERPASS_PATH
	var bridge := Node3D.new()
	bridge.name = "Footbridge"
	add_child(bridge)
	for k in [2, 3, 4]:
		var part := span_slab(p[k], p[k + 1], 1.8 if k != 3 else 2.0, 0.3, "concrete_old")
		part.reparent(bridge)
		for side in [-1.0, 1.0]:
			var rail := span_slab(p[k] + Vector3(0, 1.0, 0), p[k + 1] + Vector3(0, 1.0, 0), 0.05, 0.06, "rust")
			rail.position += rail.transform.basis.x.normalized() * side * (0.85 if k != 3 else 0.95)
			rail.reparent(bridge)
	var deck_a: Vector3 = p[3]
	var deck_b: Vector3 = p[4]
	for t in [0.0, 0.4, 0.76, 1.0]:   # piers clear of the rails (x ±2.3..3.7) and of the fence
		var at := deck_a.lerp(deck_b, t)
		StationBuilder.box(bridge, Vector3(0.6, at.y - 0.3, 0.6), Vector3(at.x, (at.y - 0.3) * 0.5, at.z), StationBuilder.surface("concrete_old"))
	# Yard clutter and the catenary poles.
	cc0("covered_car", Vector3(8.5, 0, -11.5), 75.0)
	cc0("Barrel_01", Vector3(-6.5, 0, 5.5), 0.0)
	cc0("Barrel_01", Vector3(-7.1, 0, 5.1), 40.0)
	cc0("old_tyre", Vector3(4.2, 0, 6.2), 0.0)
	cc0("metal_trash_can", Vector3(-7.6, 0, -1.0), 70.0)
	cc0("concrete_road_barrier_02", Vector3(1.5, 0, 8.6), 10.0)
	for z in [-16.0, 1.0]:   # catenary poles clear of the tipped car
		Kit.piece(self, "modular_electricity_poles", "preset_01_pole", Vector3(5.2, 0, z), 0.0, "city")
	# One sodium yard light still working.
	var light := lamp_post(Vector3(11.0, 0, -4.5), 8.0, 180.0)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 3.0
	var near := lamp_post(Vector3(-0.5, 0, 7.6), 6.0, -40.0)
	near.light_energy = 3.2
	# Background: the goods depot with its loading doors closes the yard to the north, a block of
	# flats stands beyond the west fence, and a second car waits on the far track.
	building(Vector3(-16.0, 0.0, -26.5), 8, 2, "modular_factory_facade",
		["wall_door_garage_door_01", "wall_door_garage_double_01", "wall_standard_standard_01", "wall_door_garage_door_02"],
		["wall_window_centered_double_01", "wall_window_tall_small_01", "wall_standard_standard_01"], 0.0, 12.0, 0.08)
	building(Vector3(-22.0, 0.0, 6.0), 6, 4, "modular_urban_apartments_facade",
		["wall_door_centered_large_01", "wall_window_centered_large_01"],
		["wall_window_centered_large_02", "wall_window_centered_double_01", "wall_window_offset_small_03"], 90.0, 9.0, 0.2)
	var dock := lamp_post(Vector3(-3.0, 0, -24.8), 7.0, 0.0)   # a lamp over the loading doors
	dock.light_color = Color(1.0, 0.6, 0.3)
	dock.omni_range = 18.0
	dock.shadow_enabled = false
	var waiting := _prop("res://assets/models/city/freight_car.glb", Vector3(3.0, 0.0, -18.5), 0.0)
	waiting.name = "WaitingCar"
	_grime(waiting)
	add_rain(Vector3(22, 12, 20), Vector3(-2, 10, -6))
	add_rain_ripples(Rect2(-13, -16, 22, 20), 0.012)   # the yard's ground


var _follower: Node3D


## Recording "cam02_d3" (D3 02:09:30 onwards, 6 s per second): Mara crosses the yard looking back
## twice; forty seconds later a second figure with her exact gait follows the same line.
func pose_recording(_recording: String, t: float) -> void:
	set_rain(true)
	place_on_path(PackedVector3Array(PATH), clampf((t - 1.0) / 7.0, 0.0, 1.0))
	var m := mara_figure()
	m.visible = t > 1.0 and t < 8.2
	play_mara("Walk_Slowly_and_Look_Around" if fmod(t, 3.0) < 1.0 else "Walking_Woman")
	if _follower == null:
		_follower = mara_double()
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


## The cars' cream paint under years of soot and rain, and matt: the camera's infrared lamp turned
## the near one into a flat white block (no ribs, no rust), so its own colour goes down and its
## sheen goes away. A copy of each material: the imported one is shared.
func _grime(car: Node3D) -> void:
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var base := mi.get_active_material(i) as BaseMaterial3D
			if base == null:
				continue
			var m := base.duplicate() as BaseMaterial3D
			m.albedo_color = base.albedo_color * Color(0.56, 0.54, 0.5)
			m.roughness = maxf(base.roughness, 0.85)
			m.metallic_specular = 0.25
			mi.set_surface_override_material(i, m)
