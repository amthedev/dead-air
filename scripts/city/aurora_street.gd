class_name AuroraStreet
extends CitySet
## CAM-04, Hospital Central looking down Rua Aurora (CHAPTER_03 §2.1). Tram 12 sits in the only gap
## of a barricade under its overhead wire; at the far end, the Aurora metro stairs and their fire
## shutter. The feed jumps between tonight's street (posed from the Simulation) and four frames of
## the other version (R2 forcing the door, R3 the arc, R4 the fire, R5 the burnt shell and the
## other Hellem), chosen by `Simulation.feed_frame("cam04")`.

const OPERATOR := preload("res://assets/models/characters/operator.glb")
## Teo and three of his group (Meshy, realistic, rigged: the woman in the red parka, the old patient
## in his overcoat, the young porter), each worn by two or three figures of varied height; their
## clips are the operator's (the same 24-bone rig), re-scaled at the hips for each body. Teo leads.
const TEO := preload("res://assets/models/characters/teo.glb")
const SURVIVORS: Array[PackedScene] = [preload("res://assets/models/characters/survivor_1.glb"),
	preload("res://assets/models/characters/survivor_2.glb"), preload("res://assets/models/characters/survivor_3.glb")]
const CAST: Array[PackedScene] = [TEO, SURVIVORS[0], SURVIVORS[1], SURVIVORS[2], SURVIVORS[1], SURVIVORS[0], SURVIVORS[2], SURVIVORS[1]]
## Meshy (realistic, Auto Split): the tram with its near door's two leaves as hinged parts, and the
## Aurora metro entrance (stairs going down under a canopy). Their placement is measured on the
## imported models (scale 1.1 and 1.45 in data/asset_fixes.json).
const TRAM_MODEL := preload("res://assets/models/articulated/tram_12.scn")
const SMOKE_SHADER := preload("res://assets/shaders/smoke.gdshader")
const FLAME_TEX := preload("res://assets/shaders/flame_tex.gdshader")
const FLAME_ATLAS := preload("res://assets/textures/fx/fire_tongues.png")
const METRO_MODEL := preload("res://assets/models/city/metro_aurora.glb")
const TRAM_SHIFT := -0.2         # the model's doors line up with NEAR_DOOR / FAR_DOOR
const PANTOGRAPH_Z := 2.55       # the pan head, along the car from its centre (towards the hospital)
const METRO_SINK := -1.109       # the entrance's pavement ring flush with the street
const PIT := Rect2(-1.45, -35.15, 2.75, 3.2)   # x, z of the stairwell: no street over it
const GROUP_SIZE := 8
const WIRE_Y := 4.42             # the contact wire, at the pan head of the tram model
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
var _flames: Array[MeshInstance3D] = []   # fire sheets (assets/shaders/fire.gdshader)
var _smoke: Array[MeshInstance3D] = []    # smoke columns (assets/shaders/smoke.gdshader)
var _fire_light: OmniLight3D
var _smoke_column: GPUParticles3D   # the thick black column over the burning car
var _embers: GPUParticles3D
var _arc_light: OmniLight3D
var _arc_spark: MeshInstance3D
var _sparks: GPUParticles3D
var _shutter: Node3D
var _doors: Array[Node3D] = []    # the near door's leaves (articulated), opened while forced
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
	_slab_around(Rect2(-80, -94, 160, 160), -0.12, 0.2, "ground", 0.03)   # its cut a little wider (no shared faces)
	_slab_around(Rect2(-5, -42, 10, 56), -0.1, 0.22, "asphalt")
	for x in [-6.25, 6.25]:
		slab(Vector3(2.5, 0.16, 56.0), Vector3(x, 0.08, -14.0), "sidewalk")
	for x in [-0.72, 0.72]:   # rails, flush with the asphalt, ending before the metro stairwell
		var rail_end := PIT.position.y + PIT.size.y + 0.4
		slab(Vector3(0.09, 0.03, 13.95 - rail_end), Vector3(x, 0.012, (13.95 + rail_end) * 0.5), "rust")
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
	cc0("covered_car", Vector3(-5.5, 0.16, TRAM_Z - 2.4), 8.0)
	cc0("old_military_crate", Vector3(6.4, 0.16, TRAM_Z + 0.4), 12.0)
	cc0("Barrel_01", Vector3(5.3, 0.16, TRAM_Z + 1.5), 0.0)
	cc0("Barrel_01", Vector3(7.0, 0.16, TRAM_Z - 1.2), 30.0)
	cc0("cardboard_box_01", Vector3(-4.6, 0.0, TRAM_Z + 0.9), 20.0)
	cc0("covered_car", Vector3(5.6, 0.16, -2.5), 178.0)   # parked along the kerbs
	cc0("covered_car", Vector3(-5.6, 0.16, -23.0), 3.0)   # between a lamp post and a wire pole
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


## A slab over `area` (x, z) with the metro's stairwell left open.
func _slab_around(area: Rect2, y: float, thickness: float, kind: String, margin: float = 0.0) -> void:
	var cut := area.intersection(PIT.grow(margin))
	var pieces: Array[Rect2] = [area]
	if cut.has_area():
		pieces = [Rect2(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y),
			Rect2(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y),
			Rect2(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y),
			Rect2(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y)]
	for r in pieces:
		if r.size.x > 0.001 and r.size.y > 0.001:
			slab(Vector3(r.size.x, thickness, r.size.y), Vector3(r.get_center().x, y, r.get_center().y), kind)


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


## Tram 12 (Meshy): cream over oxblood, its pantograph up on the wire. Its materials are its own
## copies (the timeline wall instances the set twice): they char when the car burns. The cabin glow
## shows through the side windows when the line is live; the near door's leaves are hinged.
func _build_tram() -> void:
	_tram = Node3D.new()
	_tram.name = "Tram12"
	_tram.position = Vector3(0, 0, TRAM_Z + TRAM_SHIFT)
	_tram.rotation_degrees.y = -90.0   # the model runs along its X: front towards the hospital (+Z)
	add_child(_tram)
	var model := TRAM_MODEL.instantiate() as Node3D
	_tram.add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var m := (mi.get_active_material(k) as StandardMaterial3D).duplicate() as StandardMaterial3D
			mi.set_surface_override_material(k, m)
			_tram_mats.append(m)
			_tram_colors.append(m.albedo_color)
	for leaf in ["door_a", "door_b"]:
		_doors.append(Console.joint(model, leaf))
	# Children of the model are in its raw units (it is scaled 1.1): window band y 1.42–2.11 on both
	# sides between the doors, headlights at the ends, the route box over the windscreen.
	for side in [-1.0, 1.0]:
		for span in [Vector2(0.6, 3.33), Vector2(-3.18, -0.58)]:
			var glow := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(span.y - span.x, 0.66)
			glow.mesh = quad
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color.BLACK
			glow.material_override = m
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glow.position = Vector3((span.x + span.y) * 0.5, 1.765, side * 1.115)
			glow.rotation_degrees.y = 0.0 if side > 0.0 else 180.0
			glow.set_meta("qa_attach", model)
			glow.visible = false
			model.add_child(glow)
			_cabin_glow.append(glow)
	for end in [-5.3, 5.3]:
		for z in [-0.48, 0.48]:
			var head := MeshInstance3D.new()
			var lens := SphereMesh.new()
			lens.radius = 0.075
			lens.height = 0.05
			head.mesh = lens
			head.material_override = StationBuilder.emissive(Color(1.0, 0.92, 0.75), 0.0)
			head.position = Vector3(end, 0.9, z)
			head.rotation_degrees.z = 90.0
			head.set_meta("qa_attach", model)
			model.add_child(head)
			_headlights.append(head)
	var number := Label3D.new()
	number.text = "12"
	number.font = UiTheme.stencil()
	number.font_size = 64
	number.pixel_size = 0.0028
	number.modulate = Color(0.12, 0.11, 0.1)
	number.outline_size = 0
	number.position = Vector3(5.34, 2.24, 0.0)
	number.rotation_degrees.y = 90.0
	model.add_child(number)
	_cabin_light = OmniLight3D.new()
	_cabin_light.light_color = Color(1.0, 0.86, 0.62)
	_cabin_light.omni_range = 6.0
	_cabin_light.light_energy = 0.0
	_cabin_light.position = Vector3(0.0, 2.0, -1.9)   # spill from the windows onto the near pavement
	_tram.add_child(_cabin_light)


func _tram_paint(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_tram_mats.append(m)
	_tram_colors.append(color)
	return m


## The Aurora metro entrance (Meshy): stairs going down under a curved canopy, sunk so its pavement
## ring is flush with the street (the street slabs leave PIT open over the stairwell); its sign; and
## the roll-down fire shutter hanging from the canopy's box (pivot at the top: scale.y 0 = rolled up).
func _build_metro() -> void:
	var entrance := METRO_MODEL.instantiate() as Node3D
	entrance.position = Vector3(0, METRO_SINK, METRO.z)
	entrance.rotation_degrees.y = -90.0   # its open front (model +X) towards the hospital
	entrance.set_meta("qa_embed_ok", true)
	add_child(entrance)
	_shutter = Node3D.new()
	_shutter.position = Vector3(0, 3.025 + METRO_SINK, METRO.z + 1.85)
	add_child(_shutter)
	var slats := StationBuilder.box(_shutter, Vector3(2.3, 3.025 + METRO_SINK, 0.04), Vector3(0, -(3.025 + METRO_SINK) * 0.5, 0), StationBuilder.surface("rust"))
	slats.set_meta("qa_attach", _shutter)
	var sign_text := Label3D.new()
	sign_text.text = "M · AURORA"
	sign_text.font = UiTheme.stencil()
	sign_text.font_size = 64
	sign_text.pixel_size = 0.0045
	sign_text.modulate = Color(0.12, 0.13, 0.14)
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 4.2 + METRO_SINK, METRO.z + 2.255)
	add_child(sign_text)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.85, 0.9, 1.0)
	glow.light_energy = 0.8
	glow.omni_range = 5.0
	glow.position = Vector3(0, 2.2, METRO.z + 1.2)
	add_child(glow)


## Teo's group (Teo in front, then survivors of varied height) and the other Hellem.
func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in GROUP_SIZE:
		var holder := Node3D.new()
		var stature := rng.randf_range(0.9, 1.04)
		holder.scale = Vector3.ONE * (1.0 if i == 0 else stature)
		add_child(holder)
		var model := CAST[i % CAST.size()].instantiate() as Node3D
		model.rotation_degrees.y = 180.0
		holder.add_child(model)
		ir_overlay(model)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		var anim: AnimationPlayer = players[0] if not players.is_empty() else null
		if anim:
			_borrow_clips(model, anim)
		if anim:
			for clip in ["Casual_Walk", "Idle", "Run_02", "Idle_9", "Step_Forward_and_Push"]:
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


## The operator's clips, for a body rigged by Meshy with the same bones: the hips' position track
## scaled by this body's hip height over the operator's (a shorter survivor walks on the street,
## not above it). One library per body, shared by every figure that wears it.
static var _borrowed: Dictionary = {}   # scene path -> AnimationLibrary


static func _borrow_clips(model: Node3D, anim: AnimationPlayer) -> void:
	var key := model.scene_file_path
	if not _borrowed.has(key):
		var source := OPERATOR.instantiate() as Node3D
		var source_anim := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var ratio := _hip_height(model) / maxf(_hip_height(source), 0.001)
		var lib := AnimationLibrary.new()
		var from := source_anim.get_animation_library("")
		for clip in from.get_animation_list():
			var a := (from.get_animation(clip) as Animation).duplicate(true) as Animation
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":Hips"):
					for k in a.track_get_key_count(t):
						a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) * ratio)
			lib.add_animation(clip, a)
		source.free()
		_borrowed[key] = lib
	anim.remove_animation_library("")
	anim.add_animation_library("", _borrowed[key])


static func _hip_height(model: Node3D) -> float:
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y


func _build_effects() -> void:
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.5, 0.18)
	_fire_light.omni_range = 18.0
	_fire_light.light_energy = 0.0
	_fire_light.shadow_enabled = true
	_fire_light.position = Vector3(0, 3.0, TRAM_Z)
	add_child(_fire_light)
	# The fire (shaders): along the car, a sheet of flame out of the roof and one out of the windows on
	# each side, every one with its own seed; above it, columns of smoke lit from below.
	# Flames (Allan, 17/10, with photos of burning trains: "tem que ficar assim"): photographic tongues
	# (the panel fire's atlas) licking out of every window on both sides and off the roof, each
	# flickering on its own; a thick black column of smoke rolling up and away on the wind; embers.
	var seed := 0.0
	for z in [-5.4, -3.6, -1.8, 0.0, 1.8, 3.6, 5.4]:
		for spec: Array in [[-1.25, 1.3, 1.3, 2.4], [1.25, 1.3, 1.3, 2.4], [0.0, 2.9, 2.2, 3.4]]:   # x, base, width, height
			seed += 1.37
			_flames.append(_photo_flame(Vector3(spec[0], spec[1], TRAM_Z + z + (seed - floor(seed) - 0.5) * 0.5), Vector2(spec[2], spec[3]), seed))
	for z in [-3.0, 2.5]:
		seed += 2.11
		_smoke.append(_fire_sheet(SMOKE_SHADER, Vector3(0.3, 3.2 + 6.0, TRAM_Z + z), Vector2(7.0, 12.0), seed))
	_smoke_column = _particles(Vector3(1.0, 0.3, 5.5), Vector3(0, 3.6, TRAM_Z), 520, 12.0, Vector2(2.2, 3.6),
		Color(0.06, 0.055, 0.055, 0.92), false, 4.0, 0.25)
	var sm := _smoke_column.process_material as ParticleProcessMaterial
	sm.gravity = Vector3(0.9, 0.35, 0.3)   # (rising, the wind taking it down the street)
	sm.turbulence_enabled = true
	sm.turbulence_noise_strength = 1.2
	sm.turbulence_noise_scale = 6.0
	sm.turbulence_influence_min = 0.05
	sm.turbulence_influence_max = 0.15
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 4.0))
	grow.max_value = 4.0
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	sm.scale_curve = grow_tex
	# Lit by the fire from below, as night photos of a burning train show it: orange-brown at its
	# foot, going to sooty grey as it climbs (shaded, black smoke vanished in the night sky).
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 0.08, 0.3, 0.7, 1.0])
	tint.colors = PackedColorArray([Color(0.55, 0.2, 0.05, 0.0), Color(0.5, 0.18, 0.05, 0.95), Color(0.26, 0.12, 0.07, 0.95),
		Color(0.13, 0.1, 0.09, 0.85), Color(0.09, 0.085, 0.085, 0.0)])   # (at night it shows only as far as the fire lights it)
	var tint_tex := GradientTexture1D.new()
	tint_tex.gradient = tint
	sm.color_ramp = tint_tex
	var draw := (_smoke_column.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	draw.albedo_color = Color.WHITE
	draw.albedo_texture = _puff()   # (billows, not round balls)
	_smoke_column.visibility_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 40, 40))
	_embers = _particles(Vector3(1.2, 0.3, 5.5), Vector3(0, 3.0, TRAM_Z), 90, 3.0, Vector2(1.5, 3.5),
		Color(1.0, 0.55, 0.15, 1.0), true, 0.06, 0.8)
	_arc_light = OmniLight3D.new()
	_arc_light.light_color = Color(0.62, 0.78, 1.0)
	_arc_light.omni_range = 30.0
	_arc_light.light_energy = 0.0
	_arc_light.position = Vector3(0, WIRE_Y - 0.2, TRAM_Z + TRAM_SHIFT + PANTOGRAPH_Z)
	add_child(_arc_light)
	_arc_spark = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	_arc_spark.mesh = sphere
	_arc_spark.material_override = StationBuilder.emissive(Color(0.75, 0.88, 1.0), 14.0)
	_arc_spark.position = _arc_light.position + Vector3(0, 0.15, 0)
	_arc_spark.set_meta("qa_float_ok", true)
	_arc_spark.visible = false   # only the arc frame lights it (it showed until the first frame was posed)
	add_child(_arc_spark)
	_sparks = _particles(Vector3(0.3, 0.1, 0.3), _arc_light.position + Vector3(0, 0.2, 0), 60, 0.7, Vector2(3.0, 6.0),
		Color(0.85, 0.92, 1.0), true, 0.08, -9.8)


## A tongue of photographic flame standing on `base` (its foot), turning to face the camera.
func _photo_flame(base: Vector3, size: Vector2, seed: float) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y * 0.5, 0)
	sheet.mesh = quad
	sheet.position = base
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_meta("qa_float_ok", true)
	var m := ShaderMaterial.new()
	m.shader = FLAME_TEX
	m.set_shader_parameter("atlas", FLAME_ATLAS)
	m.set_shader_parameter("billboard", true)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("speed", 0.8 + 0.3 * fmod(seed, 1.0))
	m.set_shader_parameter("brightness", 1.3)
	sheet.material_override = m
	sheet.visible = false
	add_child(sheet)
	return sheet


## A sheet for the fire or its smoke: a quad that turns about its up axis to face the camera, the
## shader's own noise doing the rest.
func _fire_sheet(shader: Shader, at: Vector3, size: Vector2, seed: float) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	sheet.mesh = quad
	sheet.position = at
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_meta("qa_float_ok", true)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("seed", seed)
	sheet.material_override = m
	sheet.visible = false
	add_child(sheet)
	return sheet


## A burst of soft round sprites: flames (additive, rising), smoke (dark, slow) or sparks (falling).
## The colour is the material's (vertex colour only fades the alpha over each sprite's life).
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
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	var grow := Curve.new()   # smoke swells as it rises, flames shrink as they burn out
	grow.add_point(Vector2(0.0, 0.5 if not additive else 1.0))
	grow.add_point(Vector2(1.0, 1.6 if not additive else 0.3))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	pm.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, color.a))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	pm.color_ramp = fade_tex
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(color, 1.0)
	sm.albedo_texture = _soft_dot()
	sm.disable_receive_shadows = true
	quad.material = sm
	p.draw_pass_1 = quad
	p.emitting = false
	p.visible = false
	add_child(p)
	return p


static var _puff_tex: Texture2D


## A billow of smoke: lumpy noise inside a soft round edge.
static func _puff() -> Texture2D:
	if _puff_tex:
		return _puff_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.fractal_octaves = 4
	noise.frequency = 0.035
	for y in n:
		for x in n:
			var u := (float(x) / (n - 1) - 0.5) * 2.0
			var v := (float(y) / (n - 1) - 0.5) * 2.0
			var r := sqrt(u * u + v * v)
			var lump := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - r) * 1.6 - (1.0 - lump) * 0.9, 0.0, 1.0)
			var shade := 0.75 + 0.25 * lump
			img.set_pixel(x, y, Color(shade, shade, shade, a * a))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


static var _dot: Texture2D


## A round sprite, opaque in the middle and fading to nothing at the rim.
static func _soft_dot() -> Texture2D:
	if _dot:
		return _dot
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	_dot = tex
	return _dot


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
	_set_doors(0.0)
	match id:
		"R1":   # tonight, as recorded: the tram in its gap, empty street, the shutter up
			var lit := Sim.sim != null and str(Sim.sim.world.fact("tracao.aurora")) == "ligada"
			_set_tram("intacto", lit, false)
			_set_shutter(false)
		"R2":   # the group at the near door, two of them on the bar; the car lit, the pan on the wire
			_set_tram("intacto", true, false)
			_set_doors(14.0)
			_set_shutter(false)
			_pose(0, NEAR_DOOR + Vector3(0.35, 0, 0.25), 90.0, "Step_Forward_and_Push", 0.6)
			_pose(1, NEAR_DOOR + Vector3(0.4, 0, -0.45), 90.0, "Step_Forward_and_Push", 1.1)
			for i in range(2, GROUP_SIZE):
				var at := NEAR_DOOR + Vector3(1.1 + (i % 3) * 0.7, 0, 1.4 - (i / 3) * 1.1)
				_pose(i, at, 60.0 + i * 9.0, "Idle_9", 0.9 * i)   # waiting, not on guard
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
		var on := lit or state == "em_chamas"
		g.visible = on
		(g.material_override as StandardMaterial3D).albedo_color = Color(0.55, 0.42, 0.26) if lit else Color(0.9, 0.38, 0.1)
	for h in _headlights:
		(h.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0 if lit else 0.0
	_cabin_light.light_energy = 1.6 if lit else 0.0
	var burning := state == "em_chamas"
	for f in _flames:
		f.visible = burning
	for sm in _smoke:
		sm.visible = state != "intacto"
		(sm.material_override as ShaderMaterial).set_shader_parameter("fire_glow", 1.0 if burning else 0.0)
		(sm.material_override as ShaderMaterial).set_shader_parameter("opacity", 0.8 if burning else 0.5)
		# Without the fire under it the smoke would vanish into the night: grey, caught by the lamps.
		(sm.material_override as ShaderMaterial).set_shader_parameter("color", Color(0.07, 0.068, 0.072) if burning else Color(0.2, 0.195, 0.2))
	_fire_light.light_energy = (5.0 + 1.5 * sin(Time.get_ticks_msec() / 90.0)) if burning else (0.4 if state == "queimado" else 0.0)
	_toggle(_smoke_column, burning)
	_toggle(_embers, burning)
	_toggle(_sparks, arc)
	_arc_light.light_energy = 14.0 if arc else 0.0
	_arc_spark.visible = arc


## The near door's two leaves swung out by `degrees` (forced with a bar), at once.
func _set_doors(degrees: float, delta: float = 1.0, speed: float = 100.0) -> void:
	if _doors.size() == 2:
		Console.drive_joint(_doors[0], degrees, delta, speed)
		Console.drive_joint(_doors[1], -degrees, delta, speed)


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


var _group_pace: float = 1.0
var _group_ms: int = 0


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
	# The near door: forced open bit by bit, then left open once they are through.
	var intact := str(sim.world.fact("aurora.bonde")) == "intacto"
	var door := 0.0
	if seg == "tram_force":
		door = 40.0 * progress
	elif seg in ["aurora_walk", "aurora_stairs"] and intact:
		door = 40.0
	_set_doors(door, 0.2, 4.0)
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
			_play(i, "Step_Forward_and_Push" if i < 2 else "Idle_9")
			if _anims[i]:
				_anims[i].speed_scale = 1.0
			continue
		# Spread the file out behind the leader; the last ones are still back where they started.
		var lag := float(i) * 0.06
		var t := clampf(progress - lag, 0.0, 1.0)
		var pos := _along(path, t) + Vector3((i % 2) * 0.6 - 0.3, 0, 0)
		var ahead := _along(path, minf(t + 0.05, 1.0)) + Vector3((i % 2) * 0.6 - 0.3, 0, 0)
		if seg == "aurora_stairs":   # down the steps: the stairwell drops ~1.1 m over its length
			var down := clampf((METRO.z + 1.5 - pos.z) / 2.6, 0.0, 1.0) * 1.05
			pos.y -= down
			ahead.y = pos.y
		if i == 0:   # the file's pace, from its leader
			var now := Time.get_ticks_msec()
			var speed := ground_speed(pos, p.position, _group_ms, now)
			if speed >= 0.0:
				_group_pace = lerpf(_group_pace, pace_for(clip, speed), 0.1)
			_group_ms = now
		p.position = pos
		if ahead.distance_to(pos) > 0.01:
			p.look_at(Vector3(ahead.x, pos.y, ahead.z), Vector3.UP)   # the holder's −Z is the model's front
		_play(i, clip if t < 1.0 else "Idle_9")
		if _anims[i]:
			_anims[i].speed_scale = _group_pace if t < 1.0 else 1.0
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
