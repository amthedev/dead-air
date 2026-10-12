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


func _build() -> void:
	camera.position = Vector3(5.5, 5.0, 7.0)
	camera.look_at(Vector3(-1.5, 1.5, -30.0), Vector3.UP)
	# Bridgehead ground, toll booth and gates.
	_wet = mat(Color(0.12, 0.12, 0.13), 0.9)
	StationBuilder.box(self, Vector3(30, 0.4, 16), Vector3(0, -0.2, 4), _wet)
	block(Vector3(2.2, 2.6, 2.6), Vector3(5.2, 1.3, 2.0), Color(0.35, 0.36, 0.33))
	block(Vector3(2.3, 0.15, 2.8), Vector3(5.2, 2.7, 2.0), Color(0.2, 0.2, 0.2))
	block(Vector3(7.0, 1.1, 0.25), Vector3(-0.8, 0.55, -4.0), Color(0.75, 0.65, 0.2))   # deck gate
	block(Vector3(2.0, 1.4, 0.15), Vector3(-6.0, 0.7, -4.0), Color(0.3, 0.32, 0.3))     # walkway gate
	# Canal far below.
	var water := mat(Color(0.03, 0.04, 0.05), 0.15, 0.2)
	StationBuilder.box(self, Vector3(80, 0.1, 80), Vector3(0, -9.0, -40), water)
	# Road deck in two spans: bridgehead → P1 (fixed), P1 → P2 (the one that fails).
	block(Vector3(7.0, 0.6, 22.0), Vector3(-0.8, -0.3, -15.0), Color(0.22, 0.22, 0.22))
	_span = Node3D.new()
	_span.position = Vector3(-0.8, 0.0, -26.0)   # hinge at P1
	add_child(_span)
	StationBuilder.box(_span, Vector3(7.0, 0.6, 24.0), Vector3(0, -0.3, -12.0), mat(Color(0.22, 0.22, 0.22)))
	for side in [-3.6, 3.6]:
		block(Vector3(0.12, 1.0, 22.0), Vector3(-0.8 + side, 0.5, -15.0), Color(0.3, 0.3, 0.3))
		StationBuilder.box(_span, Vector3(0.12, 1.0, 24.0), Vector3(side, 0.5, -12.0), mat(Color(0.3, 0.3, 0.3)))
	for z in [-26.0, -50.0]:
		block(Vector3(2.0, 9.0, 2.0), Vector3(-0.8, -4.8, z), Color(0.28, 0.28, 0.27))
	# Pedestrian walkway on its own piers (W1, W2), to the left.
	block(Vector3(2.2, 0.3, 48.0), Vector3(-6.0, -0.15, -27.0), Color(0.25, 0.26, 0.25))
	block(Vector3(0.08, 1.1, 48.0), Vector3(-7.1, 0.55, -27.0), Color(0.3, 0.3, 0.3))
	for z in [-20.0, -38.0]:
		block(Vector3(0.9, 9.0, 0.9), Vector3(-6.0, -4.6, z), Color(0.28, 0.28, 0.27))
	# Lamps along the deck.
	for z in [-6.0, -18.0, -30.0, -42.0]:
		_lamps.append(lamp_post(Vector3(3.2, 0, z)))
		var left := lamp_post(Vector3(-4.4, 0, z - 6.0))
		left.rotation_degrees.y = 180.0
		_lamps.append(left)
	# The far bank and its buildings, barely visible.
	for i in 6:
		block(Vector3(6, 8 + i % 3 * 4, 6), Vector3(-18 + i * 7, 3, -64), Color(0.1, 0.1, 0.11))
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
	add_child(_bag)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.85, 0.9, 1.0)
	_flash.omni_range = 60.0
	_flash.light_energy = 0.0
	_flash.position = Vector3(-1, 12, -40)
	add_child(_flash)
	add_rain(Vector3(24, 10, 30), Vector3(0, 8, -10))
	frozen = true


func sync(_sim: Simulation) -> void:
	# The relay only ever sends the D1 23:46 frame: lamps lit, dry, no rain, no Mara.
	pose_recording("cam01_d1", 0.0)


## Recording timeline (seconds): 0–8 the frozen frame, 8 flash, 9–14 the span sags, 16 lamps die.
func pose_recording(_recording: String, t: float) -> void:
	set_rain(false)
	var lamps_on := t < 16.0 or (t < 17.5 and fmod(t * 7.0, 1.0) < 0.5)
	for l in _lamps:
		set_lamp(l, lamps_on)
	_flash.light_energy = 8.0 * clampf(1.0 - absf(t - 8.2) * 2.0, 0.0, 1.0)
	_span.rotation_degrees.x = -11.0 * smoothstep(9.0, 14.0, t)
	_bag.visible = t < 8.0
