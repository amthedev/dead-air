class_name TunnelSet
extends Node3D
## The service tunnel the robot explores (MISSION_01 §8), in its own world. An L-shaped concrete
## tunnel: 40 m north from the RK-7 hatch, a bend, then 30 m east under the canal. Valve V-3 in an
## alcove before the bend, the VS-N1 junction box and the inspection window on pier P2 after it,
## and flooded water beyond.

const DOCK := Vector3(0, 0, -1.5)
const VALVE := Vector3(-1.1, 0.9, -34.0)
const JUNCTION := Vector3(12.0, 1.0, -41.4)
const PORT := Vector3(22.0, 1.2, -41.45)
const WATER_X := 26.0
const BEND := Vector3(0, 0, -40.0)

var robot: RobotBody
var valve_wheel: Node3D


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.ambient_light_energy = 0.015
	env.fog_enabled = true
	env.fog_density = 0.045
	env.fog_light_color = Color(0.2, 0.22, 0.22)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var b := StationBuilder
	var wet := b.concrete(true)
	var wall := b.concrete(false)
	# Segment A along −Z (x −1.5..1.5), segment B along +X (z −41.5..−38.5).
	b.box(self, Vector3(3.0, 0.2, 42.0), Vector3(0, -0.1, -20.0), wet, true)
	b.box(self, Vector3(3.0, 0.2, 42.0), Vector3(0, 2.6, -20.0), wall, true)
	b.box(self, Vector3(0.2, 2.6, 38.5), Vector3(1.6, 1.3, -19.25), wall, true)
	b.box(self, Vector3(0.2, 2.6, 42.0), Vector3(-1.6, 1.3, -20.0), wall, true)
	b.box(self, Vector3(3.4, 2.6, 0.2), Vector3(0, 1.3, 0.1), wall, true)
	b.box(self, Vector3(32.0, 0.2, 3.0), Vector3(16.0, -0.1, -40.0), wet, true)
	b.box(self, Vector3(32.0, 0.2, 3.0), Vector3(16.0, 2.6, -40.0), wall, true)
	b.box(self, Vector3(33.6, 2.6, 0.2), Vector3(15.2, 1.3, -41.6), wall, true)
	b.box(self, Vector3(30.4, 2.6, 0.2), Vector3(16.8, 1.3, -38.4), wall, true)
	b.box(self, Vector3(0.2, 2.6, 3.0), Vector3(32.0, 1.3, -40.0), wall, true)
	# Pipes along the walls.
	var steel := b.paint(Color(0.2, 0.22, 0.22), 0.5, 0.6)
	b.cylinder(self, 0.08, 40.0, Vector3(1.35, 2.2, -20.0), Vector3(90, 0, 0), steel)
	b.cylinder(self, 0.08, 32.0, Vector3(16.0, 2.2, -38.65), Vector3(0, 0, 90), steel)
	# Dock plate at the hatch.
	b.box(self, Vector3(1.2, 0.04, 1.2), Vector3(DOCK.x, 0.02, DOCK.z), b.paint(Color(0.6, 0.5, 0.15), 0.6))
	# Valve V-3 alcove.
	b.box(self, Vector3(0.6, 1.2, 0.8), Vector3(-1.3, 0.6, -34.0), b.paint(Color(0.25, 0.27, 0.25), 0.6, 0.4))
	valve_wheel = Node3D.new()
	valve_wheel.position = VALVE + Vector3(0.32, 0, 0)
	add_child(valve_wheel)
	var wheel := b.cylinder(valve_wheel, 0.22, 0.04, Vector3.ZERO, Vector3(0, 0, 90), b.paint(Color(0.55, 0.12, 0.08), 0.5, 0.5))
	for a in [0, 60, 120]:
		b.box(wheel, Vector3(0.42, 0.05, 0.03), Vector3.ZERO, b.paint(Color(0.55, 0.12, 0.08), 0.5, 0.5)).rotation_degrees.y = a
	b.stencil(self, "V-3", VALVE + Vector3(0.36, 0.45, 0), Vector3(1, 0, 0), 48)
	# VS-N1 junction box.
	b.box(self, Vector3(0.5, 0.6, 0.18), JUNCTION, b.paint(Color(0.3, 0.33, 0.3), 0.6, 0.4))
	var jl := b.box(self, Vector3(0.05, 0.05, 0.02), JUNCTION + Vector3(0.15, 0.2, 0.1), b.emissive(Color(1.0, 0.5, 0.2), 3.0))
	jl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.stencil(self, "VS-N1", JUNCTION + Vector3(0, 0.45, 0.1), Vector3(0, 0, 1), 40)
	# Inspection window onto pier P2: a dark glass, and beyond it the cracked pier in murky water.
	b.box(self, Vector3(1.2, 0.8, 0.05), PORT, b.paint(Color(0.05, 0.08, 0.08), 0.1, 0.0))
	var murk := OmniLight3D.new()
	murk.light_color = Color(0.3, 0.45, 0.4)
	murk.light_energy = 0.6
	murk.omni_range = 3.0
	murk.position = PORT + Vector3(0, 0.3, -1.2)
	add_child(murk)
	var pier := b.cylinder(self, 0.9, 4.0, PORT + Vector3(-0.3, 0.6, -2.4), Vector3.ZERO, b.paint(Color(0.32, 0.32, 0.3), 0.9))
	pier.name = "PierP2"
	b.box(self, Vector3(0.06, 2.4, 0.06), PORT + Vector3(0.0, 0.8, -1.52), b.paint(Color(0.02, 0.02, 0.02), 1.0)).rotation_degrees = Vector3(0, 0, 18)
	b.box(self, Vector3(0.05, 1.2, 0.05), PORT + Vector3(-0.35, 0.3, -1.55), b.paint(Color(0.02, 0.02, 0.02), 1.0)).rotation_degrees = Vector3(0, 0, -30)
	b.cylinder(self, 0.4, 4.0, PORT + Vector3(-2.6, 0.6, -2.6), Vector3.ZERO, b.paint(Color(0.34, 0.34, 0.32), 0.9)).name = "PierW1"
	b.stencil(self, "tunnel.port", PORT + Vector3(0, 0.6, 0.04), Vector3(0, 0, 1), 36)
	# Flooded end.
	var water := b.paint(Color(0.04, 0.07, 0.07), 0.05, 0.3)
	b.box(self, Vector3(6.0, 0.05, 3.0), Vector3(WATER_X + 3.0, 0.25, -40.0), water)
	b.stencil(self, "tunnel.flooded", Vector3(WATER_X - 0.5, 1.6, -38.55), Vector3(0, 0, -1), 36)
	# A dead bulb every ten metres, one still flickering.
	var flicker := OmniLight3D.new()
	flicker.light_color = Color(1.0, 0.7, 0.4)
	flicker.light_energy = 0.4
	flicker.omni_range = 5.0
	flicker.position = Vector3(0, 2.3, -22.0)
	flicker.name = "Flicker"
	add_child(flicker)
	robot = RobotBody.new()
	add_child(robot)
	robot.position = DOCK


func _process(_delta: float) -> void:
	var f := get_node("Flicker") as OmniLight3D
	f.visible = randf() > 0.08


## Distance travelled along the tunnel from the hatch, and the number of bends in between.
func path_info(p: Vector3) -> Array:
	if p.z > BEND.z + 1.5:
		return [absf(p.z), 0]
	return [absf(BEND.z) + maxf(0.0, p.x), 1]


## The target the robot can act on from here, if any.
func target_near(p: Vector3, facing: Vector3) -> String:
	for spec in [["valve_v3", VALVE], ["junction_vs_n1", JUNCTION], ["inspection_port", PORT]]:
		var to: Vector3 = spec[1] - p
		to.y = 0.0
		if to.length() < 1.8 and facing.dot(to.normalized()) > 0.6:
			return spec[0]
	return ""
