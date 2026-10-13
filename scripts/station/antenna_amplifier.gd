class_name AntennaAmplifier
extends Node3D
## Chapter 5: the antenna power amplifier (6 U) the old operators left beside the radio on a
## welded angle-iron stand, its cable up the wall to the antenna line (Meshy, realistic: the
## "AP-49"). The output meter and the three pilot lamps are live, fitted on the model by
## dev/fit_overlays: POWER while the amplifier load is on, TX while the broadcast is on the air,
## MOD flickering with the voice; the needle stands at the output, and fights the Eco when it comes.

const MODEL := preload("res://assets/models/station/antenna_amplifier.glb")
const LAMP_COLORS: Array[Color] = [Color(1.0, 0.62, 0.25), Color(1.0, 0.12, 0.08), Color(0.35, 1.0, 0.45)]
const LENS_R := 0.0136   # a little over the model's own glass domes (measured 13 mm)
const WALL_Z := -0.38    # the north wall, from where the stand stands
const STAND_H := 0.74    # the stand's top plate
const STAND := Vector3(0.56, 0.0, 0.44)   # its footprint

var _gauge: Gauge
var _lenses: Array[StandardMaterial3D] = []
var _spill: OmniLight3D
var _mod: float = 0.0


func _ready() -> void:
	_stand()
	var model := MODEL.instantiate() as Node3D
	model.position = Vector3(0, STAND_H, 0)
	add_child(model)
	var fit := Console.fit_data(Console.source_of(model), "meter")
	var size := Vector2(float(fit["size"][0]), float(fit["size"][1])) * 1.03
	_gauge = Gauge.new(Gauge.Style.VU, size, fit.get("relief", []), float(fit.get("clearance", 0.0008)))
	_gauge.transform = Console.part_transform(model, "meter")
	add_child(_gauge)
	for i in LAMP_COLORS.size():
		_lamp(model, i)
	_spill = OmniLight3D.new()
	_spill.omni_range = 0.6
	_spill.light_energy = 0.0
	_spill.light_color = LAMP_COLORS[1]
	_spill.position = model.position + Vector3(-0.11, 0.08, 0.25)
	add_child(_spill)
	# The coax to the antenna line: out of the back, up the wall to the ceiling pipes.
	var back := model.position + Vector3(0.12, 0.12, -0.2)
	StationBuilder.pipe(self, back, Vector3(back.x, back.y, WALL_Z), 0.011)
	StationBuilder.pipe(self, Vector3(back.x, back.y, WALL_Z), Vector3(back.x, 2.55, WALL_Z), 0.011)


## A low equipment stand of welded angle iron, painted like the station's steel: four legs, a top
## plate and a shelf near the floor.
func _stand() -> void:
	var b := StationBuilder
	var steel := b.paint(Color(0.2, 0.22, 0.2), 0.55, 0.35)
	var hx := STAND.x * 0.5 - 0.02
	var hz := STAND.z * 0.5 - 0.02
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b.box(self, Vector3(0.035, STAND_H - 0.025, 0.035), Vector3(sx * hx, (STAND_H - 0.025) * 0.5, sz * hz), steel)
	b.box(self, Vector3(STAND.x, 0.025, STAND.z), Vector3(0, STAND_H - 0.0125, 0), steel, true)
	b.box(self, Vector3(STAND.x - 0.02, 0.02, STAND.z - 0.02), Vector3(0, 0.14, 0), steel)


## A pilot lens over the model's own glass dome: lit from inside when its state is on.
func _lamp(model: Node3D, i: int) -> void:
	var part := "lamp_%d" % i
	var fit := Console.fit_data(Console.source_of(model), part)
	var height := float(fit.get("top", 0.011)) + 0.0008
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.08, 0.07)
	mat.roughness = 0.12
	mat.emission_enabled = true
	mat.emission = LAMP_COLORS[i]
	mat.emission_energy_multiplier = 0.0
	_lenses.append(mat)
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = LENS_R
	sphere.height = LENS_R
	sphere.is_hemisphere = true
	sphere.radial_segments = 24
	sphere.rings = 8
	dome.mesh = sphere
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.transform = Console.part_transform(model, part) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)).scaled(Vector3(1.0, 1.0, height / LENS_R)), Vector3.ZERO)
	add_child(dome)


func _process(delta: float) -> void:
	if not Sim.sim:
		return
	var sim := Sim.sim
	var powered := sim.power.is_powered("amplifier")
	var on_air := powered and sim.world.is_flag("broadcast.on")
	_mod = lerpf(_mod, randf() if on_air else 0.0, minf(1.0, delta * 14.0))
	_gauge.lit = powered
	if on_air:
		_gauge.value = 0.86 if sim.eco_active else 0.72
		_gauge.jitter = 0.12 if sim.eco_active else 0.05
	else:
		_gauge.value = 0.08 if powered else 0.0
		_gauge.jitter = 0.0
	_lenses[0].emission_energy_multiplier = 2.2 if powered else 0.0
	_lenses[1].emission_energy_multiplier = 3.0 if on_air else 0.0
	_lenses[2].emission_energy_multiplier = 0.4 + 2.6 * _mod if on_air else 0.0
	_spill.light_energy = 0.22 if on_air else 0.0
