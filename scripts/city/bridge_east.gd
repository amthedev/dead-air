class_name BridgeEast
extends CitySet
## CAM-01, North Bridge east bridgehead (MISSION_01 §4). The live feed is the relay R3 frame
## stuck at D1 23:46: lamps lit, dry asphalt, a plastic bag hanging in the air. The recording
## "cam01_d1" plays the minutes around the Silence: flash at 23:47, the P1–P2 span sags, lamps die.

var _lamps: Array[OmniLight3D] = []
var _span: Node3D
var _flash: OmniLight3D
var _bag: MeshInstance3D
var _wet: StandardMaterial3D
var _water: ShaderMaterial
var _moving_since: float = -1.0   # chapter 5: when the frozen frame started moving again
var _double: Node3D   # chapter 5: the other Hellem, standing in the frozen frame (R3 review: her payoff)


func _build() -> void:
	camera.position = Vector3(7.5, 6.0, 9.0)
	camera.look_at(Vector3(-1.5, 0.5, -28.0), Vector3.UP)
	# Terrain (playtest: "each bank is a square mountain with void around it"): both banks run far
	# to the sides and back, the canal runs between two quay walls, water from wall to wall.
	const W := 320.0
	slab(Vector3(W, 1.0, 69.0), Vector3(0, -0.52, 30.5), "ground")            # near bank, z −4..65
	slab(Vector3(W, 1.0, 100.0), Vector3(0, -0.52, -104.0), "ground")         # far bank, z −54..−154
	slab(Vector3(W, 9.4, 1.2), Vector3(0, -4.72, -4.6), "concrete_old")       # near quay wall (top just under the road)
	slab(Vector3(W, 9.4, 1.2), Vector3(0, -4.72, -53.4), "concrete_old")      # far quay wall
	_water = water(StationBuilder.box(self, Vector3(W, 0.2, 48.0), Vector3(0, -9.0, -29.0), mat(Color(0.02, 0.028, 0.032))))
	# Quayside streets on both banks: kerb, pavement and asphalt.
	_wet = StationBuilder.surface("asphalt")
	StationBuilder.box(self, Vector3(W, 0.4, 9.0), Vector3(0, -0.19, 1.5), _wet)         # near street
	StationBuilder.box(self, Vector3(30, 0.4, 6.0), Vector3(0, -0.19, 9.0), _wet)        # bridgehead plaza, behind the street
	slab(Vector3(W, 0.14, 2.2), Vector3(0, 0.07, -2.9), "sidewalk")
	slab(Vector3(4.0, 0.25, 13.8), Vector3(8.5, 0.0, 5.1), "sidewalk")
	slab(Vector3(W, 0.14, 2.1), Vector3(0, 0.07, -54.95), "sidewalk")   # up to the fronts, not under them
	StationBuilder.box(self, Vector3(W, 0.4, 8.0), Vector3(0, -0.19, -60.5), _wet)       # far street
	_prop("res://assets/models/city/toll_booth.glb", Vector3(5.2, 0, -1.5), -90.0)
	_prop("res://assets/models/city/deck_gate.glb", Vector3(1.6, 0, -4.0), 0.0)
	_prop("res://assets/models/city/walkway_gate.glb", Vector3(-6.0, 0, -4.0), 0.0)
	# Road deck in two spans: bridgehead → P1 (fixed), P1 → far quay (the one that fails).
	slab(Vector3(7.0, 0.6, 22.0), Vector3(-0.8, -0.3, -15.0), "asphalt")
	_span = Node3D.new()
	_span.position = Vector3(-0.8, 0.0, -26.0)   # hinge at P1
	add_child(_span)
	StationBuilder.box(_span, Vector3(7.0, 0.6, 28.0), Vector3(0, -0.3, -14.0), StationBuilder.surface("asphalt"))
	for side in [-3.6, 3.6]:
		slab(Vector3(0.12, 1.0, 22.0), Vector3(-0.8 + side, 0.5, -15.0), "rust")
		StationBuilder.box(_span, Vector3(0.12, 1.0, 28.0), Vector3(side, 0.5, -14.0), StationBuilder.surface("rust"))
	for z in [-26.0, -40.0]:
		slab(Vector3(2.0, 9.0, 2.0), Vector3(-0.8, -4.8, z), "concrete_old")
	# Pedestrian walkway on its own piers (W1, W2), to the left, quay to quay.
	slab(Vector3(2.2, 0.3, 50.0), Vector3(-6.0, -0.15, -29.0), "sidewalk")
	slab(Vector3(0.08, 1.1, 50.0), Vector3(-7.1, 0.55, -29.0), "rust")
	for z in [-20.0, -38.0]:
		slab(Vector3(0.9, 9.0, 0.9), Vector3(-6.0, -4.6, z), "concrete_old")
	# Lamps along the deck.
	# On the deck, just inside the railings (QA: they stood half over the water, through the rail).
	for z in [-6.0, -18.0, -30.0, -42.0]:
		_lamps.append(lamp_post(Vector3(2.15, 0, z), 6.0, 90.0))
		_lamps.append(lamp_post(Vector3(-3.75, 0, z - 6.0), 6.0, -90.0))
	# The far bank and its buildings, barely visible.
	# The west bank: old factory blocks (CC0 modular facades), dark windows.
	var factory_ground := ["wall_door_recessed_large_01", "wall_standard_standard_01", "wall_window_centered_large_01"]
	var factory_upper := ["wall_window_tall_large_01", "wall_window_tall_large_03", "wall_window_centered_large_02", "wall_window_tall_small_01"]
	for i in 5:
		building(Vector3(-24.0 + i * 10.0, 0.0, -56.0), 3, 3 + i % 3, "modular_factory_facade", factory_ground, factory_upper)
	# Behind them, taller apartment blocks, and a third row further back: the city goes on into the
	# dark on every side the camera can see (playtest: "void around it").
	var flats := ["wall_window_centered_large_01", "wall_window_centered_double_01", "wall_window_offset_small_02", "wall_window_centered_small_02"]
	var flat_ground := ["wall_door_centered_large_01", "wall_window_centered_large_02"]
	for i in 12:
		var x := -105.0 + i * 15.0 + (i % 2) * 2.0
		building(Vector3(x, 0.0, -74.0), 4, 4 + (i * 2) % 4, "modular_urban_apartments_facade", flat_ground, flats, 0.0, 10.0, 0.22)
	for i in 10:
		building(Vector3(-118.0 + i * 24.0, 0.0, -96.0), 5, 7 + i % 3, "modular_urban_apartments_facade", flat_ground, flats, 0.0, 10.0, 0.18)
	# The far-bank street keeps its own lamps; more blocks continue along the bank on both sides.
	for x in [-26.0, -12.0, 9.0, 23.0]:
		var far := lamp_post(Vector3(x, 0.14, -54.7), 6.0, 180.0)   # arm over the pavement, clear of the fronts
		far.shadow_enabled = false   # far away and many: light only
		_lamps.append(far)
	for x in [-18.0, 14.0]:
		Kit.piece(self, "modular_electricity_poles", "preset_01_pole", Vector3(x, 0.14, -55.6), 0.0, "city")
	for i in 8:
		building(Vector3(-106.0 + i * 10.0, 0.0, -57.0), 3, 2 + (i * 2) % 3, "modular_factory_facade", factory_ground, factory_upper)
		building(Vector3(30.0 + i * 11.0, 0.0, -57.0), 3, 3 + i % 2, "modular_urban_apartments_facade",
			["wall_door_centered_large_01", "wall_window_centered_large_02"], flats, 0.0, 8.0, 0.2)
	# Bridgehead clutter.
	for k in 3:
		cc0("concrete_road_barrier", Vector3(-3.6 + k * 1.6, 0, -5.4), 0.0)
	cc0("covered_car", Vector3(9.2, 0.12, -1.5), 8.0)
	cc0("metal_trash_can", Vector3(7.4, 0.12, 2.6), 30.0)
	# A plastic bag caught mid-air in the frozen frame.
	_bag = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.3)
	_bag.mesh = quad
	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_color = Color(0.85, 0.85, 0.8)
	bag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bag.material_override = bag_mat
	_bag.position = Vector3(1.4, 2.1, -3.0)
	_bag.rotation_degrees = Vector3(20, 35, 10)
	_bag.set_meta("qa_float_ok", true)
	add_child(_bag)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.85, 0.9, 1.0)
	_flash.omni_range = 60.0
	_flash.light_energy = 0.0
	_flash.position = Vector3(-1, 12, -40)
	add_child(_flash)
	add_rain(Vector3(24, 10, 30), Vector3(0, 8, -10))
	add_rain_ripples(Rect2(-12, -3, 24, 8), 0.016)   # the near street, wet
	frozen = true


func sync(sim: Simulation) -> void:
	# Chapter 5, "Before the Silence": the operator spoke into the frame and it moved on. The frame
	# counter runs, the bag finishes falling, the rain that night was never shown starts, the lamps
	# stay lit — the bridge does not fall.
	if sim and sim.world.is_flag("d1.sent"):
		if _moving_since < 0.0:
			_moving_since = Time.get_ticks_msec() / 1000.0
			frozen = false
		var t := Time.get_ticks_msec() / 1000.0 - _moving_since
		for l in _lamps:
			set_lamp(l, true)
		_flash.light_energy = 0.0
		_span.rotation_degrees.x = 0.0
		_bag.visible = t < 2.5
		# Falling against the air: it drifts with the wind, tumbles at its own pace (by the time since
		# it let go, not by how often the feed is drawn) and flutters as the drag catches its sides.
		_bag.position = Vector3(1.4 + t * 0.6 + sin(t * 7.0) * 0.03, 2.1 - t * t * 0.35, -3.0 + t * 0.3)
		_bag.rotation_degrees = Vector3(20, 35, 10) + Vector3(15, 25, 10) * t + Vector3(sin(t * 9.0) * 9.0, 0.0, sin(t * 11.0 + 1.0) * 7.0) * minf(t * 2.0, 1.0)
		set_rain(t > 1.0)
		_water.set_shader_parameter("flow", 1.0)   # the canal moves again
		return
	# The relay only ever sends the D1 23:46 frame: lamps lit, dry, no rain, no Mara. Except on night
	# five, while the false call comes (03:25): in the frame that never moves, a woman who was never in
	# it stands at the bridgehead, looking up at the camera; the ENSAIO says who she is.
	pose_recording("cam01_d1", 0.0)
	var shown := sim != null and sim.world.is_flag("double.cam01")
	if shown and _double == null:
		_double = mara_double()
		_double.position = Vector3(3.2, 0.01, -1.2)
		_double.look_at(Vector3(camera.position.x, 0.01, camera.position.z), Vector3.UP)
		var players := _double.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():   # (standing still: the frame is frozen, and she is in it)
			var anim := players[0] as AnimationPlayer
			anim.play("Idle")
			anim.seek(0.6, true)
			anim.pause()
	if _double:
		_double.visible = shown


## Recording timeline (seconds): 0–8 the frozen frame, 8 flash, 9–14 the span sags, 16 lamps die.
func pose_recording(_recording: String, t: float) -> void:
	set_rain(false)
	_water.set_shader_parameter("flow", 1.0 if t >= 8.0 else 0.0)   # still while the frame is stuck
	var lamps_on := t < 16.0 or (t < 17.5 and fmod(t * 7.0, 1.0) < 0.5)
	for l in _lamps:
		set_lamp(l, lamps_on)
	_flash.light_energy = 8.0 * clampf(1.0 - absf(t - 8.2) * 2.0, 0.0, 1.0)
	_span.rotation_degrees.x = span_sag(t)
	_bag.visible = t < 8.0


## The broken span (degrees): it holds until 9 s, then drops all at once onto what is left of its
## bearings and bounces there, a damped oscillation (ζ ≈ 0.2) settling at its 11° sag by ~14 s.
const SPAN_SAG := -11.0
const SPAN_W := 3.0
const SPAN_ZETA := 0.2


static func span_sag(t: float) -> float:
	var tau := t - 9.0
	if tau <= 0.0:
		return 0.0
	var wd := SPAN_W * sqrt(1.0 - SPAN_ZETA * SPAN_ZETA)
	var decay := exp(-SPAN_ZETA * SPAN_W * tau)
	return SPAN_SAG * (1.0 - decay * (cos(wd * tau) + SPAN_ZETA * SPAN_W / wd * sin(wd * tau)))
