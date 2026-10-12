class_name AuroraStreet
extends CitySet
## CAM-04, Hospital Central looking down Rua Aurora (CHAPTER_03 §2.1). Tram 12 sits in the only gap
## of a barricade under its overhead wire; at the far end, the Aurora metro stairs and their fire
## shutter. The feed jumps between tonight's street (posed from the Simulation) and four frames of
## the other version (R2 forcing the door, R3 the arc, R4 the fire, R5 the burnt shell and the
## other Hellem), chosen by `Simulation.feed_frame("cam04")`.

const OPERATOR := preload("res://assets/models/characters/operator.glb")
const GROUP_SIZE := 8
const WIRE_Y := 5.5
const TRAM_Z := -12.5            # centre of the car; the barricade crosses the street here
const TRAM_LENGTH := 13.0
const NEAR_DOOR := Vector3(1.85, 0, -8.6)    # where the group forces its way in
const FAR_DOOR := Vector3(1.85, 0, -16.6)    # and comes out, past the barricade
const METRO := Vector3(0.0, 0, -33.6)        # the top of the Aurora stairs
const HOSPITAL_DOOR := Vector3(-3.4, 0, 7.5)

var _tram: Node3D
var _tram_mats: Array[StandardMaterial3D] = []   # paint that chars when it burns
var _tram_colors: Array[Color] = []
var _cabin_light: OmniLight3D
var _cabin_glow: Array[MeshInstance3D] = []
var _headlights: Array[MeshInstance3D] = []
var _flames: Array[GPUParticles3D] = []
var _smoke: GPUParticles3D
var _fire_light: OmniLight3D
var _arc_light: OmniLight3D
var _arc_spark: MeshInstance3D
var _sparks: GPUParticles3D
var _shutter: Node3D
var _street_lamps: Array[OmniLight3D] = []
var _people: Array[Node3D] = []
var _anims: Array[AnimationPlayer] = []
var _clips: Array[String] = []
var _double: Node3D
var _double_anim: AnimationPlayer
var _state: String = ""           # what the set shows: "live" or a frame id
var _was_burning: bool = false
var _arc_until: int = 0           # ms: the live arc flash when tonight's tram catches


func _build() -> void:
	camera.position = Vector3(-2.6, 6.2, 9.5)
	camera.look_at(Vector3(0.6, 1.2, -22.0), Vector3.UP)
	camera.fov = 56.0
	_build_street()
	_build_tram()
	_build_metro()
	_build_people()
	_build_effects()


func _build_street() -> void:
	slab(Vector3(160, 0.2, 160), Vector3(0, -0.12, -14), "ground")
	slab(Vector3(10.0, 0.22, 56.0), Vector3(0, -0.1, -14.0), "asphalt")
	for x in [-6.25, 6.25]:
		slab(Vector3(2.5, 0.16, 56.0), Vector3(x, 0.08, -14.0), "sidewalk")
	for x in [-0.72, 0.72]:   # rails, flush with the asphalt
		slab(Vector3(0.09, 0.03, 56.0), Vector3(x, 0.012, -14.0), "rust")
	# Building fronts along both sides, then one across the far end, past the metro.
	var flats := ["wall_window_centered_large_01", "wall_window_centered_double_01", "wall_window_offset_small_02", "wall_window_centered_small_02"]
	var flat_ground := ["wall_door_centered_large_01", "wall_window_centered_large_02"]
	var factory_ground := ["wall_door_recessed_large_01", "wall_standard_standard_01", "wall_window_centered_large_01"]
	var factory_upper := ["wall_window_tall_large_01", "wall_window_tall_large_03", "wall_window_centered_large_02"]
	building(Vector3(-7.5, 0, 12.0), 7, 4, "modular_urban_apartments_facade", flat_ground, flats, 90.0, 8.0, 0.08)
	building(Vector3(-7.5, 0, -9.5), 5, 3, "modular_factory_facade", factory_ground, factory_upper, 90.0, 10.0, 0.0)
	building(Vector3(-7.5, 0, -25.0), 5, 5, "modular_urban_apartments_facade", flat_ground, flats, 90.0, 8.0, 0.12)
	building(Vector3(7.5, 0, -40.0), 5, 4, "modular_urban_apartments_facade", flat_ground, flats, -90.0, 8.0, 0.1)
	building(Vector3(7.5, 0, -24.5), 6, 3, "modular_factory_facade", factory_ground, factory_upper, -90.0, 10.0, 0.0)
	building(Vector3(7.5, 0, -6.0), 6, 5, "modular_urban_apartments_facade", flat_ground, flats, -90.0, 8.0, 0.08)
	building(Vector3(-15.0, 0, -42.0), 10, 6, "modular_urban_apartments_facade", flat_ground, flats, 0.0, 10.0, 0.06)
	# The barricade: concrete blocks butted against the tram on both sides, junk on the pavements.
	for x in [-2.15, -3.8, -5.45, 2.15, 3.8, 5.45]:
		cc0("concrete_road_barrier", Vector3(x, 0, TRAM_Z + (0.15 if x < 0 else -0.1)), 0.0)
	cc0("covered_car", Vector3(-6.0, 0.16, TRAM_Z - 1.6), 82.0)
	cc0("old_military_crate", Vector3(6.4, 0.16, TRAM_Z + 0.4), 12.0)
	cc0("Barrel_01", Vector3(5.6, 0.16, TRAM_Z + 1.1), 0.0)
	cc0("Barrel_01", Vector3(6.9, 0.16, TRAM_Z - 0.6), 30.0)
	cc0("cardboard_box_01", Vector3(-4.6, 0.0, TRAM_Z + 0.9), 20.0)
	cc0("covered_car", Vector3(6.1, 0.16, -2.5), 92.0)
	cc0("covered_car", Vector3(-6.2, 0.16, -24.0), 86.0)
	cc0("metal_trash_can", Vector3(5.8, 0.16, -27.0), 0.0)
	# Street lamps: the hospital's own circuit still lights the near pair.
	for spec in [[Vector3(-5.6, 0.16, 2.0), true], [Vector3(5.6, 0.16, -6.0), true],
			[Vector3(-5.6, 0.16, -20.0), false], [Vector3(5.6, 0.16, -30.0), false]]:
		var lamp := lamp_post(spec[0], 6.0, 90.0 if (spec[0] as Vector3).x < 0 else -90.0)
		lamp.light_energy = 2.4
		set_lamp(lamp, spec[1])
		_street_lamps.append(lamp)
	# Overhead line: steel poles on both kerbs with a span wire, the contact wire over the rails.
	var steel := mat(Color(0.2, 0.21, 0.22), 0.5, 0.7)
	for z in [6.0, -10.0, -26.0]:
		for x in [-5.3, 5.3]:
			StationBuilder.cylinder(self, 0.1, 7.2, Vector3(x, 3.6, z), Vector3.ZERO, steel)
		_wire(Vector3(-5.3, 6.3, z), Vector3(5.3, 6.3, z), 0.012)
		_wire(Vector3(0, 6.3, z), Vector3(0, WIRE_Y, z), 0.008)
	_wire(Vector3(0, WIRE_Y, 12.0), Vector3(0, WIRE_Y, -36.0), 0.014)


func _wire(a: Vector3, b: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	mi.mesh = mesh
	mi.material_override = mat(Color(0.12, 0.1, 0.08), 0.6, 0.8)
	add_child(mi)
	mi.position = (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	mi.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
	mi.set_meta("qa_float_ok", true)


## Tram 12: a high-floor city car on two bogies, cream over faded red, a diamond pantograph up
## to the wire. Its paint is its own (not the shared paint cache): it chars when the car burns.
func _build_tram() -> void:
	_tram = Node3D.new()
	_tram.name = "Tram12"
	_tram.position = Vector3(0, 0, TRAM_Z)
	add_child(_tram)
	var cream := _tram_paint(Color(0.62, 0.58, 0.48), 0.6)
	var red := _tram_paint(Color(0.42, 0.12, 0.09), 0.65)
	var dark := _tram_paint(Color(0.08, 0.08, 0.085), 0.5, 0.4)
	var grey := _tram_paint(Color(0.3, 0.3, 0.31), 0.55, 0.6)
	var half := TRAM_LENGTH * 0.5
	for z in [-half + 2.0, half - 2.0]:   # bogies and wheels
		StationBuilder.box(_tram, Vector3(2.0, 0.45, 2.3), Vector3(0, 0.42, z), dark)
		for dz in [-0.7, 0.7]:
			for x in [-0.72, 0.72]:
				StationBuilder.cylinder(_tram, 0.33, 0.12, Vector3(x, 0.34, z + dz), Vector3(0, 0, 90), grey)
	StationBuilder.box(_tram, Vector3(2.4, 1.0, TRAM_LENGTH), Vector3(0, 1.15, 0), red)
	StationBuilder.box(_tram, Vector3(2.4, 1.55, TRAM_LENGTH), Vector3(0, 2.42, 0), cream)
	StationBuilder.box(_tram, Vector3(2.25, 0.18, TRAM_LENGTH - 0.4), Vector3(0, 3.28, 0), grey)   # roof
	StationBuilder.box(_tram, Vector3(1.2, 0.35, 2.4), Vector3(0, 3.5, 2.5), dark)                 # roof equipment
	StationBuilder.box(_tram, Vector3(2.42, 0.08, TRAM_LENGTH + 0.02), Vector3(0, 1.66, 0), dark)  # waist rail
	# Window band (dark glass) with the cabin glow behind it, doors on the right side.
	var glass := _tram_paint(Color(0.03, 0.035, 0.04), 0.1, 0.3)
	for x in [-1.215, 1.215]:
		StationBuilder.box(_tram, Vector3(0.03, 0.85, TRAM_LENGTH - 1.2), Vector3(x, 2.42, 0), glass)
		var glow := StationBuilder.box(_tram, Vector3(0.02, 0.8, TRAM_LENGTH - 1.4), Vector3(x * 0.96, 2.42, 0), StationBuilder.emissive(Color(1.0, 0.86, 0.62), 0.0))
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cabin_glow.append(glow)
	for z in [NEAR_DOOR.z - TRAM_Z, FAR_DOOR.z - TRAM_Z]:
		StationBuilder.box(_tram, Vector3(0.05, 2.0, 1.25), Vector3(1.225, 1.62, z), dark)
		StationBuilder.box(_tram, Vector3(0.06, 0.9, 0.5), Vector3(1.235, 2.2, z - 0.31), glass)
		StationBuilder.box(_tram, Vector3(0.06, 0.9, 0.5), Vector3(1.235, 2.2, z + 0.31), glass)
	# Ends: windscreen, route number, headlights.
	for side in [-1.0, 1.0]:
		var end_z: float = side * half
		StationBuilder.box(_tram, Vector3(2.0, 1.0, 0.04), Vector3(0, 2.45, end_z + side * 0.005), glass)
		for x in [-0.75, 0.75]:
			var head := StationBuilder.box(_tram, Vector3(0.22, 0.18, 0.04), Vector3(x, 1.25, end_z + side * 0.01), StationBuilder.emissive(Color(1.0, 0.92, 0.75), 0.0))
			_headlights.append(head)
	var number := Label3D.new()
	number.text = "12"
	number.font = UiTheme.stencil()
	number.font_size = 64
	number.pixel_size = 0.006
	number.modulate = Color(0.85, 0.82, 0.7)
	number.outline_size = 0
	number.position = Vector3(0, 3.06, half + 0.02)
	_tram.add_child(number)
	# Pantograph: two arms folding up to a pan bar that rides the contact wire.
	var base := Vector3(0, 3.4, -2.6)
	for dx in [-0.45, 0.45]:
		_arm(base + Vector3(dx, 0, 0.5), base + Vector3(dx, 1.05, -0.5), grey)
		_arm(base + Vector3(dx, 1.05, -0.5), Vector3(dx * 0.4, WIRE_Y - 0.04, base.z), grey)
	StationBuilder.box(_tram, Vector3(1.5, 0.05, 0.12), Vector3(0, WIRE_Y - 0.03, base.z), dark)
	_cabin_light = OmniLight3D.new()
	_cabin_light.light_color = Color(1.0, 0.86, 0.62)
	_cabin_light.omni_range = 7.0
	_cabin_light.light_energy = 0.0
	_cabin_light.position = Vector3(0, 2.6, 0)
	_tram.add_child(_cabin_light)


func _tram_paint(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_tram_mats.append(m)
	_tram_colors.append(color)
	return m


func _arm(a: Vector3, b: Vector3, m: Material) -> void:
	var mi := StationBuilder.box(_tram, Vector3(0.05, 0.05, a.distance_to(b)), (a + b) * 0.5, m)
	mi.look_at_from_position((a + b) * 0.5 + _tram.position, b + _tram.position, Vector3.UP)
	mi.position = (a + b) * 0.5


## The Aurora metro stairs at the end of the street: a concrete kiosk over a dark stairwell, its
## sign, and the roll-down fire shutter (pivot at the top: scale.y 0 = rolled up, 1 = down).
func _build_metro() -> void:
	var concrete := StationBuilder.surface("concrete_old")
	var z := METRO.z - 0.6
	StationBuilder.box(self, Vector3(0.4, 3.0, 5.0), Vector3(-1.9, 1.5, z - 2.5), concrete)
	StationBuilder.box(self, Vector3(0.4, 3.0, 5.0), Vector3(1.9, 1.5, z - 2.5), concrete)
	StationBuilder.box(self, Vector3(4.2, 0.4, 5.4), Vector3(0, 3.2, z - 2.5), concrete)
	StationBuilder.box(self, Vector3(4.2, 3.0, 0.3), Vector3(0, 1.5, z - 5.0), concrete)
	StationBuilder.box(self, Vector3(3.4, 0.2, 4.6), Vector3(0, -0.02, z - 2.5), mat(Color(0.008, 0.008, 0.01), 1.0))   # the stairwell, black
	StationBuilder.box(self, Vector3(4.3, 0.35, 0.5), Vector3(0, 2.83, z + 0.05), StationBuilder.surface("pipe"))   # shutter housing
	_shutter = Node3D.new()
	_shutter.position = Vector3(0, 2.65, z + 0.1)
	add_child(_shutter)
	var slats := StationBuilder.box(_shutter, Vector3(3.4, 2.65, 0.06), Vector3(0, -1.325, 0), StationBuilder.surface("rust"))
	slats.set_meta("qa_attach", _shutter)
	var sign_box := StationBuilder.box(self, Vector3(3.0, 0.5, 0.12), Vector3(0, 3.65, z + 0.1), mat(Color(0.05, 0.06, 0.07), 0.6))
	sign_box.set_meta("qa_float_ok", true)
	var sign_text := Label3D.new()
	sign_text.text = "M · AURORA"
	sign_text.font = UiTheme.stencil()
	sign_text.font_size = 64
	sign_text.pixel_size = 0.006
	sign_text.modulate = Color(0.95, 0.92, 0.82)
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 3.65, z + 0.17)
	add_child(sign_text)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.85, 0.9, 1.0)
	glow.light_energy = 0.8
	glow.omni_range = 5.0
	glow.position = Vector3(0, 3.2, z + 1.2)
	add_child(glow)


## Teo's group (the operator model, varied in height) and the other Hellem.
func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in GROUP_SIZE:
		var holder := Node3D.new()
		holder.scale = Vector3.ONE * rng.randf_range(0.9, 1.04)
		add_child(holder)
		var model := OPERATOR.instantiate() as Node3D
		model.rotation_degrees.y = 180.0
		holder.add_child(model)
		ir_overlay(model)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		var anim: AnimationPlayer = players[0] if not players.is_empty() else null
		if anim:
			for clip in ["Casual_Walk", "Idle", "Run_02", "Long_Breathe_and_Look_Around", "Step_Forward_and_Push"]:
				if anim.has_animation(clip):
					anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		holder.visible = false
		_people.append(holder)
		_anims.append(anim)
		_clips.append("")
	_double = mara_double()
	var players := _double.find_children("*", "AnimationPlayer", true, false)
	_double_anim = players[0] if not players.is_empty() else null
	_double.visible = false


func _build_effects() -> void:
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.5, 0.18)
	_fire_light.omni_range = 18.0
	_fire_light.light_energy = 0.0
	_fire_light.shadow_enabled = true
	_fire_light.position = Vector3(0, 3.0, TRAM_Z)
	add_child(_fire_light)
	for z in [-4.5, -1.5, 1.5, 4.5]:
		var f := _particles(Vector3(1.0, 0.6, 1.3), Vector3(0, 2.6, TRAM_Z + z), 90, 0.9, Vector2(1.5, 3.2),
			Color(1.0, 0.62, 0.22), true, 0.5)
		_flames.append(f)
	_smoke = _particles(Vector3(1.6, 0.6, 5.0), Vector3(0, 3.6, TRAM_Z), 70, 5.0, Vector2(0.8, 1.6),
		Color(0.06, 0.06, 0.065, 0.55), false, 2.2)
	_arc_light = OmniLight3D.new()
	_arc_light.light_color = Color(0.62, 0.78, 1.0)
	_arc_light.omni_range = 30.0
	_arc_light.light_energy = 0.0
	_arc_light.position = Vector3(0, WIRE_Y - 0.2, TRAM_Z - 2.6)
	add_child(_arc_light)
	_arc_spark = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	_arc_spark.mesh = sphere
	_arc_spark.material_override = StationBuilder.emissive(Color(0.75, 0.88, 1.0), 14.0)
	_arc_spark.position = _arc_light.position + Vector3(0, 0.15, 0)
	_arc_spark.set_meta("qa_float_ok", true)
	add_child(_arc_spark)
	_sparks = _particles(Vector3(0.3, 0.1, 0.3), _arc_light.position + Vector3(0, 0.2, 0), 60, 0.7, Vector2(3.0, 6.0),
		Color(0.85, 0.92, 1.0), true, 0.08, -9.8)


## A burst of quads: flames (additive, rising), smoke (dark, slow) or sparks (falling).
func _particles(extents: Vector3, pos: Vector3, amount: int, lifetime: float, speed: Vector2, color: Color,
		additive: bool, size: float, gravity: float = 2.5) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-6, -4, -8), Vector3(12, 14, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0 if gravity > 0.0 else 70.0
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = Vector3(0.3, gravity, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	var tex := GradientTexture1D.new()
	tex.gradient = ramp
	pm.color_ramp = tex
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * (1.6 if additive and gravity > 0.0 else 1.0))
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color.WHITE
	quad.material = sm
	p.draw_pass_1 = quad
	p.emitting = false
	p.visible = false
	add_child(p)
	return p


# ---------------------------------------------------------------- what the set shows

## Called a few times per second by the camera bank: tonight's street, or a frame of the other one.
func sync(sim: Simulation) -> void:
	var frame := sim.feed_frame("cam04")
	if frame == "" or frame == "R1":
		_live(sim)
	else:
		pose_frame(frame)


## Tonight's street from the Simulation: the tram as it really is, the shutter, Teo's group.
func _live(sim: Simulation) -> void:
	_state = "live"
	var tram := str(sim.world.fact("aurora.bonde"))
	var burning := tram == "em_chamas"
	if burning and not _was_burning:
		_arc_until = Time.get_ticks_msec() + 2500   # the flash that set it alight
	_was_burning = burning
	var arc := Time.get_ticks_msec() < _arc_until
	_set_tram(tram, str(sim.world.fact("tracao.aurora")) == "ligada" and not burning and tram == "intacto", arc)
	_set_shutter(str(sim.world.fact("aurora.grade")) == "fechada")
	_double.visible = false
	_live_group(sim)


## Poses a frame of the other version (also used to print it on the timeline wall).
func pose_frame(id: String) -> void:
	if _state == id:
		return
	_state = id
	_double.visible = false
	_hide_people()
	match id:
		"R1":   # tonight, as recorded: the tram in its gap, empty street, the shutter up
			var lit := Sim.sim != null and str(Sim.sim.world.fact("tracao.aurora")) == "ligada"
			_set_tram("intacto", lit, false)
			_set_shutter(false)
		"R2":   # the group at the near door, two of them on the bar; the car lit, the pan on the wire
			_set_tram("intacto", true, false)
			_set_shutter(false)
			_pose(0, NEAR_DOOR + Vector3(0.35, 0, 0.25), 90.0, "Step_Forward_and_Push", 0.6)
			_pose(1, NEAR_DOOR + Vector3(0.4, 0, -0.45), 90.0, "Step_Forward_and_Push", 1.1)
			for i in range(2, GROUP_SIZE):
				var at := NEAR_DOOR + Vector3(1.1 + (i % 3) * 0.7, 0, 1.4 - (i / 3) * 1.1)
				_pose(i, at, 60.0 + i * 9.0, "Idle" if i % 2 == 0 else "Long_Breathe_and_Look_Around", 0.3 * i)
		"R3":   # the arc: blue-white over the roof, people thrown back
			_set_tram("intacto", true, true)
			_set_shutter(false)
			for i in GROUP_SIZE:
				var at := NEAR_DOOR + Vector3(1.4 + (i % 3) * 0.8, 0, 2.0 + (i / 3) * 0.9)
				_pose(i, at, 160.0 + i * 12.0, "Run_02", 0.15 * i)
		"R4":   # the tram burning, the metro shutter down, three running back to the hospital
			_set_tram("em_chamas", false, false)
			_set_shutter(true)
			for i in 3:
				_pose(i, Vector3(-1.2 + i * 1.3, 0, -1.0 + i * 1.7), 175.0 + i * 8.0, "Run_02", 0.2 + 0.25 * i)
		"R5":   # the burnt shell; a woman walks alone towards the hospital
			_set_tram("queimado", false, false)
			_set_shutter(true)
			_double.visible = true
			_double.position = Vector3(-5.9, 0.16, -7.5)   # on the pavement, past the barricade
			_double.rotation_degrees.y = 180.0   # facing the camera (the holder faces −Z)
			if _double_anim:
				_double_anim.play("Walking_Woman")
				_double_anim.seek(0.4, true)
				_double_anim.pause()


func _set_tram(state: String, lit: bool, arc: bool) -> void:
	var charred := state != "intacto"
	for i in _tram_mats.size():
		var base := _tram_colors[i]
		_tram_mats[i].albedo_color = base if not charred else base.darkened(0.88 if state == "queimado" else 0.7)
		_tram_mats[i].roughness = 0.95 if charred else _tram_mats[i].roughness
	for g in _cabin_glow:
		(g.material_override as StandardMaterial3D).emission_energy_multiplier = 2.2 if lit else (3.5 if state == "em_chamas" else 0.0)
		(g.material_override as StandardMaterial3D).emission = Color(1.0, 0.86, 0.62) if lit else Color(1.0, 0.45, 0.12)
	for h in _headlights:
		(h.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 if lit else 0.0
	_cabin_light.light_energy = 1.6 if lit else 0.0
	var burning := state == "em_chamas"
	for f in _flames:
		_toggle(f, burning)
	_toggle(_smoke, state != "intacto")
	_fire_light.light_energy = (5.0 + 1.5 * sin(Time.get_ticks_msec() / 90.0)) if burning else (0.4 if state == "queimado" else 0.0)
	_toggle(_sparks, arc)
	_arc_light.light_energy = 14.0 if arc else 0.0
	_arc_spark.visible = arc


func _toggle(p: GPUParticles3D, on: bool) -> void:
	if on and not p.visible:
		p.visible = true
		p.emitting = true
		p.restart()
	elif not on and p.visible:
		p.visible = false
		p.emitting = false


func _set_shutter(down: bool) -> void:
	_shutter.scale.y = 1.0 if down else 0.04


func _hide_people() -> void:
	for p in _people:
		p.visible = false


## Holds one figure in a pose: a clip frozen at `t` seconds (a CCTV still).
func _pose(i: int, at: Vector3, yaw: float, clip: String, t: float) -> void:
	var p := _people[i]
	p.visible = true
	p.position = at + Vector3(0, 0.16 if absf(at.x) > 5.0 else 0.0, 0)
	p.rotation_degrees.y = yaw
	var anim := _anims[i]
	if anim and anim.has_animation(clip):
		anim.play(clip)
		anim.seek(t, true)
		anim.pause()
		_clips[i] = ""


## Plays a clip on a figure (live feed) unless it is already playing.
func _play(i: int, clip: String) -> void:
	var anim := _anims[i]
	if anim == null or not anim.has_animation(clip):
		return
	if _clips[i] != clip or not anim.is_playing():
		_clips[i] = clip
		anim.play(clip, 0.25)
		anim.seek(float(i) * 0.37, true)


## Where tonight's group is along its route, figure by figure (a loose file, a metre apart).
func _live_group(sim: Simulation) -> void:
	var g := sim.group
	var seg := str(g.current_segment().get("id", ""))
	var progress := 0.0
	if g.state == MaraAgent.EN_ROUTE:
		var minutes := float(g.current_segment().get("minutes", 1.0))
		progress = clampf(g.segment_elapsed / maxf(minutes * 60.0, 1.0), 0.0, 1.0)
	var path := PackedVector3Array()
	var clip := "Casual_Walk"
	var at_door := false
	match seg:
		"hospital_door":
			path = PackedVector3Array([HOSPITAL_DOOR, NEAR_DOOR + Vector3(1.0, 0, 1.0)])
		"tram_force":
			at_door = true
		"aurora_walk":
			path = PackedVector3Array([FAR_DOOR + Vector3(0.9, 0, -0.5), Vector3(1.2, 0, -26.0), METRO])
		"aurora_stairs":
			path = PackedVector3Array([METRO + Vector3(0, 0, 1.5), METRO + Vector3(0, 0, -2.5)])
		"scatter", "back_to_hospital":
			path = PackedVector3Array([NEAR_DOOR + Vector3(1.5, 0, 2.0), HOSPITAL_DOOR])
			clip = "Run_02"
			progress = (progress * 0.25) if seg == "scatter" else 0.25 + progress * 0.75
		_:
			_hide_people()
			return
	for i in GROUP_SIZE:
		var p := _people[i]
		p.visible = true
		if at_door:
			var spot := NEAR_DOOR + Vector3(0.35 + (i / 2) * 0.75 * float(i > 1), 0, 0.3 - (i % 2) * 0.7 + float(i > 1) * 0.6)
			p.position = spot
			p.rotation_degrees.y = 90.0   # facing the car
			_play(i, "Step_Forward_and_Push" if i < 2 else "Idle")
			continue
		# Spread the file out behind the leader; the last ones are still back where they started.
		var lag := float(i) * 0.06
		var t := clampf(progress - lag, 0.0, 1.0)
		var pos := _along(path, t) + Vector3((i % 2) * 0.6 - 0.3, 0, 0)
		var ahead := _along(path, minf(t + 0.05, 1.0)) + Vector3((i % 2) * 0.6 - 0.3, 0, 0)
		p.position = pos
		if ahead.distance_to(pos) > 0.01:
			p.look_at(Vector3(ahead.x, pos.y, ahead.z), Vector3.UP)   # the holder's −Z is the model's front
		_play(i, clip if t < 1.0 else "Idle")
		p.visible = not (seg == "aurora_stairs" and t >= 0.9)


static func _along(points: PackedVector3Array, t: float) -> Vector3:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var target := clampf(t, 0.0, 1.0) * total
	for i in points.size() - 1:
		var seg := points[i].distance_to(points[i + 1])
		if target <= seg or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(target / maxf(seg, 0.001), 0.0, 1.0))
		target -= seg
	return points[points.size() - 1]


## Which version the set is showing ("live", "R2"…): the camera bank stamps the frame by it.
func shown() -> String:
	return _state
