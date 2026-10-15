class_name AntennaAmplifier
extends Node3D
## Chapter 5: the antenna power amplifier (6 U) the old operators left beside the radio on a
## welded angle-iron stand, its cable up the wall to the antenna line (Meshy, realistic: the
## "AP-49"). The output meter and the three pilot lamps are live, fitted on the model by
## dev/fit_overlays: POWER while the amplifier load is on, TX while the broadcast is on the air,
## MOD flickering with the voice; the needle stands at the output, and fights the Eco when it comes.
##
## The persistent world (data/locks.json "amplifier_case"): the stand is there every night. Before
## night five the amplifier is still in its wooden transit crate on the stand, sealed with the
## tower's lead (trying it says so); its coax lies coiled on the shelf below. On night five it is
## out on the stand and wired up, the empty crate on the floor beside it, its lid set askew on top.

const MODEL := preload("res://assets/models/station/antenna_amplifier.glb")
const LAMP_COLORS: Array[Color] = [Color(1.0, 0.62, 0.25), Color(1.0, 0.12, 0.08), Color(0.35, 1.0, 0.45)]
const LENS_R := 0.0136   # a little over the model's own glass domes (measured 13 mm)
const WALL_Z := -0.38    # the north wall, from where the stand stands
const STAND_H := 0.74    # the stand's top plate
const STAND := Vector3(0.56, 0.0, 0.44)   # its footprint
const CRATE := Vector3(0.54, 0.32, 0.42)  # the transit crate, outside (the amplifier is 0.48 × 0.24 × 0.38)
const PLANK := 0.018
## Night five: emptied, on the floor right of the stand, end-on to the room (along the wall it
## clashed with the pilaster at the radio room's corner).
const CRATE_ON_FLOOR := Vector3(0.53, 0.0, 0.07)
const CRATE_ON_FLOOR_YAW := 94.0

var sealed: bool = false

var _gauge: Gauge
var _lenses: Array[StandardMaterial3D] = []
var _spill: OmniLight3D
var _mod: float = 0.0
## The pilots' filaments, 0 cold .. 1 white: a bulb takes ~80 ms to light and to go dark (they
## snapped on and off like LEDs); its glow goes as the square (dim red first, then bright).
const FILAMENT := 0.08
var _fil: Array[float] = [0.0, 0.0, 0.0]


func _ready() -> void:
	_stand()
	sealed = Sim.sim != null and Sim.sim.locks.state("amplifier_case") == Locks.LOCKED
	if sealed:
		_crate(Vector3(0, STAND_H, 0), 0.0, true)
		var use := Interactable.new("locks.prompt.amplifier_case", CRATE + Vector3(0.04, 0.04, 0.04))
		use.name = "CrateUse"
		use.position = Vector3(0, STAND_H + CRATE.y * 0.5, 0)
		add_child(use)
		use.used.connect(func(_p: Node) -> void:
			var station := get_tree().get_first_node_in_group("station") as Station
			if station:
				station.try_lock("amplifier_case", to_global(Vector3(0, STAND_H + CRATE.y, CRATE.z * 0.5))))
		# its coax, not yet connected: coiled on the shelf, the run up the wall to the antenna line
		var coil := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.07
		ring.outer_radius = 0.092
		coil.mesh = ring
		coil.material_override = StationBuilder.paint(Color(0.06, 0.06, 0.06), 0.55)
		coil.position = Vector3(0.1, 0.161, -0.06)
		coil.scale = Vector3(1, 0.9, 1)
		add_child(coil)
		StationBuilder.pipe(self, Vector3(0.19, 0.17, -0.1), Vector3(0.19, 0.17, WALL_Z), 0.011)
		StationBuilder.pipe(self, Vector3(0.19, 0.17, WALL_Z), Vector3(0.19, 2.55, WALL_Z), 0.011)
		return
	_crate(CRATE_ON_FLOOR, CRATE_ON_FLOOR_YAW, false)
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


## The wooden transit crate (base at `at`, turned `yaw` degrees): planked sides on corner battens,
## the stencilled label on its front; sealed, its lid on and a lead seal on a wire across the front
## seam; opened, its lid lifted off and set askew on top, the cut wire hanging from the front. The
## wood is the CC0 military crate's (Poly Haven "old_military_crate"): its planks, normal and wear.
func _crate(at: Vector3, yaw: float, closed: bool) -> void:
	var b := StationBuilder
	var crate := Node3D.new()
	crate.name = "Crate"
	crate.position = at
	crate.rotation_degrees.y = yaw
	add_child(crate)
	var wood := _wood()
	var hx := CRATE.x * 0.5
	var hz := CRATE.z * 0.5
	var wall_h := CRATE.y - PLANK
	_plank(crate, Vector3(CRATE.x, PLANK, CRATE.z), Vector3(0, PLANK * 0.5, 0), wood)   # floor
	for spec in [[Vector3(CRATE.x, wall_h, PLANK), Vector3(0, PLANK + wall_h * 0.5, hz - PLANK * 0.5)],
			[Vector3(CRATE.x, wall_h, PLANK), Vector3(0, PLANK + wall_h * 0.5, -hz + PLANK * 0.5)],
			[Vector3(PLANK, wall_h, CRATE.z - 2.0 * PLANK), Vector3(hx - PLANK * 0.5, PLANK + wall_h * 0.5, 0)],
			[Vector3(PLANK, wall_h, CRATE.z - 2.0 * PLANK), Vector3(-hx + PLANK * 0.5, PLANK + wall_h * 0.5, 0)]]:
		_plank(crate, spec[0], spec[1], wood)
	for sx in [-1.0, 1.0]:   # corner battens, proud of the sides
		for sz in [-1.0, 1.0]:
			_plank(crate, Vector3(0.028, wall_h, 0.028), Vector3(sx * (hx - 0.008), PLANK + wall_h * 0.5, sz * (hz - 0.008)), wood)
	var lid := _plank(crate, Vector3(CRATE.x + 0.012, PLANK, CRATE.z + 0.012), Vector3.ZERO, wood)
	lid.name = "Lid"
	if closed:
		lid.position = Vector3(0, CRATE.y + PLANK * 0.5, 0)
	else:   # pried off and set back on askew, a corner over the edge
		lid.position = Vector3(0.07, CRATE.y + PLANK * 0.5, -0.05)
		lid.rotation_degrees.y = 11.0
	var label := Label3D.new()
	label.text = tr("locks.amplifier_case.label")
	label.font = UiTheme.stencil()
	label.font_size = 30
	label.pixel_size = 0.0011
	label.width = 420.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(0.08, 0.07, 0.06, 0.8)
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.position = Vector3(0, CRATE.y * 0.55, hz + 0.0012)
	crate.add_child(label)
	for side in [-1.0, 1.0]:   # its ends are stencilled too (read from the room when it stands end-on)
		var tag := Label3D.new()
		tag.text = "AP-49"
		tag.font = UiTheme.stencil()
		tag.font_size = 40
		tag.pixel_size = 0.0011
		tag.modulate = label.modulate
		tag.outline_size = 0
		tag.shaded = true
		tag.double_sided = false
		tag.position = Vector3(side * (hx + 0.0012), CRATE.y * 0.55, 0)
		tag.rotation_degrees.y = 90.0 * side
		crate.add_child(tag)
	var wire := b.paint(Color(0.55, 0.55, 0.52), 0.4, 0.9)
	if closed:   # a wire from the lid down over the front, through a lead disc
		b.box(crate, Vector3(0.0016, 0.06, 0.0016), Vector3(0.18, CRATE.y - 0.025, hz + 0.0018), wire)
		b.cylinder(crate, 0.012, 0.005, Vector3(0.18, CRATE.y - 0.06, hz + 0.0035), Vector3(90, 0, 0), b.paint(Color(0.42, 0.43, 0.45), 0.55, 0.5))
	else:   # cut: its end hangs from the front, the disc gone with the lid's half
		b.box(crate, Vector3(0.0016, 0.035, 0.0016), Vector3(0.18, CRATE.y - 0.04, hz + 0.0018), wire)


const WOOD_UV := Rect2(0.0, 0.254, 0.27, 0.27)   # a run of plain planks on the crate's atlas
static var _wood_mat: StandardMaterial3D


static func _wood() -> StandardMaterial3D:
	if _wood_mat == null:
		var src := Kit.scene("old_military_crate").instantiate() as Node3D
		var mi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_wood_mat = mi.get_active_material(0) as StandardMaterial3D
		src.free()
	return _wood_mat


func _plank(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = RecorderConsole.uv_box(size, WOOD_UV, 0.56)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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
	if not Sim.sim or sealed:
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
	var want: Array[float] = [1.0 if powered else 0.0, 1.0 if on_air else 0.0, (0.4 + 2.6 * _mod) / 3.0 if on_air else 0.0]
	var peak: Array[float] = [2.2, 3.0, 3.0]
	for i in 3:
		_fil[i] = move_toward(_fil[i], want[i], delta / FILAMENT)
		_lenses[i].emission_energy_multiplier = peak[i] * _fil[i] * _fil[i]
	_spill.light_energy = 0.22 * _fil[1] * _fil[1]
