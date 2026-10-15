class_name LinhaNorte
extends CitySet
## CAM-03, the Linha Norte metro entrance (MISSION_01 §4): the maintenance elevator whose lamp
## shows whether the station is powering it. At 03:24 the feed shows Mara at the elevator with a
## source stamp of 03:58 — thirty-four minutes ahead of the station clock.

var _lamp: MeshInstance3D
var _door: Node3D
var _leaf: Node3D
var _open_until: int = 0   # ms: the door stays open a little after she has gone in
var _synced_at: int = -1   # ms of the last sync (it runs ~5×/s: the leaf moves by the time between)
## The door operator: it sets off gently, runs, and slows over the last part of its travel onto
## its stop (metres along its slide).
const LEAF_DRIVE := {"vmax": 0.32, "amax": 0.55}


func _build() -> void:
	camera.position = Vector3(4.5, 4.2, 6.5)
	camera.look_at(Vector3(-0.5, 1.2, -2.0), Vector3.UP)
	slab(Vector3(120, 0.2, 120), Vector3(0, -0.1, 0), "sidewalk")
	# Station building: CC0 apartment facade around the maintenance elevator.
	var plain := ["wall_standard_standard_01"]
	var windows := ["wall_window_centered_large_01", "wall_window_offset_small_01", "wall_window_centered_double_01"]
	building(Vector3(-9.0, 0, -3.0), 2, 3, "modular_urban_apartments_facade", plain, windows, 0.0, 6.0)
	building(Vector3(0.0, 0, -3.0), 3, 3, "modular_urban_apartments_facade", ["wall_door_window_small_01", "wall_standard_standard_01"], windows, 0.0, 6.0)
	# The elevator shaft: a solid concrete block between the two fronts; two floors of flats sit on it.
	slab(Vector3(3.0, 3.0, 6.8), Vector3(-1.5, 1.5, -6.6), "concrete_old")
	building(Vector3(-3.0, 3.0, -3.0), 1, 2, "modular_urban_apartments_facade", windows, windows, 0.0, 6.0)
	_door = _prop("res://assets/models/articulated/elevator_door.scn", Vector3(-1.5, 0, -2.96), 0.0)   # flush on the shaft
	_door.set_meta("qa_embed_ok", true)
	_leaf = Console.joint(_door, "leaf")
	# The dark car behind the leaf, seen when it slides open.
	var car := StationBuilder.box(self, Vector3(0.62, 1.85, 0.04), Vector3(-1.31, 1.03, -3.26), StationBuilder.paint(Color(0.03, 0.03, 0.035), 0.9))
	car.set_meta("qa_attach", _door)
	# Call lamp on the shaft wall, right of the door frame.
	_lamp = StationBuilder.box(self, Vector3(0.12, 0.12, 0.05), Vector3(-0.2, 1.25, -3.175), StationBuilder.emissive(Color(1.0, 0.6, 0.2), 0.0))
	cc0("metal_trash_can", Vector3(-4.2, 0, 1.5), 15.0)
	cc0("concrete_road_barrier", Vector3(3.2, 0, 1.2), -20.0)
	cc0("utility_box_01", Vector3(1.4, 0, -2.6), 0.0)
	var light := lamp_post(Vector3(-4.5, 0, 0.5), 5.0, 90.0)
	light.light_energy = 1.2
	var over := OmniLight3D.new()
	over.light_color = Color(1.0, 0.5, 0.2)
	over.light_energy = 1.6
	over.omni_range = 5.0
	over.position = Vector3(-1.5, 2.75, -2.6)
	add_child(over)
	StationBuilder.box(self, Vector3(0.3, 0.1, 0.1), Vector3(-1.5, 2.85, -3.15), StationBuilder.emissive(Color(1.0, 0.5, 0.2), 5.0))
	add_rain(Vector3(10, 10, 8), Vector3(-1, 8, -1))


func sync(sim: Simulation) -> void:
	set_rain(true)
	var lamp := _lamp.material_override as StandardMaterial3D
	lamp.emission_energy_multiplier = 5.0 if sim.power.is_powered("elevator") else 0.0
	var m := mara_figure()
	var seg_id := str(sim.mara.current_segment().get("id", ""))
	var at_elevator := sim.mara.state == MaraAgent.EN_ROUTE and seg_id == "elevator_wait"
	# The car comes when the station powers it: the leaf slides open for her (sync runs ~5×/s).
	if at_elevator and sim.power.is_powered("elevator"):
		_open_until = Time.get_ticks_msec() + 6000
	# The right leaf slides behind the left one.
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _synced_at) / 1000.0, 0.0, 0.5) if _synced_at >= 0 else 0.0
	_synced_at = now
	_leaf.set_meta("drive", LEAF_DRIVE)
	Console.drive_joint(_leaf, -0.6 if now < _open_until else 0.0, dt, 2.5)
	if sim.world.is_flag("cam03.anomaly") or at_elevator:
		m.visible = true
		m.position = Vector3(-1.5, 0, -1.6)
		# Facing the elevator door, back to the camera; while the car has no power she turns to the
		# camera now and then and waves for help (she knows someone is watching).
		var waving := not sim.power.is_powered("elevator") and fmod(Time.get_ticks_msec() / 1000.0, 14.0) < 5.0
		m.rotation_degrees.y = 216.9 if waving else 0.0
		play_mara("y/Wave_for_Help" if waving else "Short_Breathe_and_Look_Around")
	elif sim.mara.state == MaraAgent.EN_ROUTE and seg_id in ["west_to_metro", "rail_to_metro"]:
		var minutes := float(sim.mara.current_segment().get("minutes", 1.0))
		var progress := sim.mara.segment_elapsed / (minutes * 60.0)
		if progress > 0.75:
			place_on_path(PackedVector3Array([Vector3(6, 0, 5), Vector3(-1.5, 0, -1.6)]), (progress - 0.75) / 0.25)
		else:
			m.visible = false
	else:
		m.visible = false


## The source stamp: the camera's own clock, which is 34 minutes ahead during the anomaly.
func stamp_time(sim: Simulation) -> float:
	if sim.world.is_flag("cam03.anomaly"):
		return MissionClock.parse("03:58:14") + (sim.clock.time_s - MissionClock.parse("03:24"))
	return sim.clock.time_s
