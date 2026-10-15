class_name SectorMap
extends Node3D
## The city grid status board in the energy room (MISSION_01 §5.1, clue 1): sector N2 — where the
## North Bridge lamps are — has had no power since D1 23:48. Yet CAM-01 shows the lamps lit.
## The board is a Meshy model (realistic): five pilot lamps with name plates, the grid's mimic
## diagram, a voltmeter and a guarded LAMP TEST button. Reading the board presses the button: every
## lamp lights for a moment (the bulbs are fine), then the dead sectors go back to red.

const MODEL := preload("res://assets/models/station/grid_board.glb")
const ROWS := [["N1", "sector.ok"], ["N2", "sector.n2"], ["N3", "sector.ok"], ["L1", "sector.off"], ["O1", "sector.ok"]]
const MOUNT := Vector3(0, 1.15, 0.0746)   # back plate on the wall (its face is 4 cm behind this node)
## Measured on the model (radial depth profiles, model space): each pilot lens stands out of the
## panel as a short cylinder with a domed glass; the test button is a mushroom in its guard ring.
const LAMP_XY := [Vector2(-0.4355, 0.627), Vector2(-0.4355, 0.5103), Vector2(-0.4355, 0.39), Vector2(-0.4355, 0.273), Vector2(-0.4355, 0.156)]
const LENS_R := 0.0322
const LENS_BASE := 0.006
const LENS_SHOULDER := 0.041
const LENS_TOP := 0.0546
const BUTTON_XY := Vector2(0.4097, 0.2056)
const BUTTON_R := 0.0436
const BUTTON_FROM := 0.03
const BUTTON_TOP := 0.1086
const BUTTON_TRAVEL := 0.012
const PANEL_Z := -0.0255   # the painted face around the diagram
const GREEN := Color(0.35, 1.0, 0.45)
const RED := Color(1.0, 0.16, 0.1)
const TEST := Color(1.0, 0.85, 0.55)

var _lenses: Array[StandardMaterial3D] = []
var _spill: Array[OmniLight3D] = []
var _button: MeshInstance3D
var _testing: bool = false
## The test button, metres in: pushed by the thumb (a Drive) to the bottom of its travel, where its
## contact closes with a click and the lamps light; let go, its spring (a Spring with a stop at
## the top) brings it back out, the contact opening halfway.
var _press: Motion.Drive
var _spring: Motion.Spring
var _rest: Vector3
var _held: float = 0.0
var _phase: String = ""      # "" | "in" | "held" | "out"
var _glow: float = 0.0       # the lamps' filaments, 0 cold .. 1 lit (they warm and cool in ~80 ms)


func _ready() -> void:
	var b := StationBuilder
	position = Vector3(-5.9, 0, 7.36)
	rotation_degrees.y = 180.0   # the board's front (+Z) faces into the energy room
	var model := MODEL.instantiate() as Node3D
	model.position = MOUNT
	add_child(model)
	var title := b.stencil(self, "sector.title", Vector3(0, MOUNT.y + 0.93, 0.0), Vector3(0, 0, 1), 44)
	title.modulate = Color(0.85, 0.82, 0.7)
	for i in ROWS.size():
		_lamp(i)
		_plate(model, i)
	_tape()
	_button = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = BUTTON_R
	cyl.bottom_radius = BUTTON_R
	cyl.height = BUTTON_TOP - BUTTON_FROM
	cyl.radial_segments = 32
	_button.mesh = cyl
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.05, 0.04)
	red.roughness = 0.38
	red.clearcoat_enabled = true
	_button.material_override = red
	_button.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)), _at(Vector3(BUTTON_XY.x, BUTTON_XY.y, (BUTTON_FROM + BUTTON_TOP) * 0.5)))
	add_child(_button)
	_show_state()
	if OS.get_cmdline_user_args().has("--lamptest"):   # dev: press the test button after 7 s (capture it)
		get_tree().create_timer(7.0).timeout.connect(_lamp_test)
	var interact := Interactable.new("sector.read", Vector3(1.25, 0.85, 0.3))
	interact.position = MOUNT + Vector3(0, 0.39, 0.1)
	add_child(interact)
	interact.used.connect(func(_p: Node) -> void:
		_lamp_test()
		if Sim.sim.is_available("S14") and not Sim.sim.signals.is_discovered("S14"):   # chapter 1's clue only
			Sim.intent({"type": "signal.observe", "id": "S14"})
		var station := get_parent() as Station
		if station:
			station.note(tr("sector.n2_note")))


## A point given in the model's space, in this node's space.
func _at(p: Vector3) -> Vector3:
	return MOUNT + p


## A pilot lens: the cylinder and its domed glass, slightly over the model's own, lit from inside;
## a faint spill of its colour on the panel around it.
func _lamp(i: int) -> void:
	var c: Vector2 = LAMP_XY[i]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.2, 0.2)
	mat.roughness = 0.15
	mat.emission_enabled = true
	_lenses.append(mat)
	var side := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = LENS_R
	cyl.bottom_radius = LENS_R
	cyl.height = LENS_SHOULDER - LENS_BASE
	cyl.radial_segments = 28
	cyl.cap_top = false
	cyl.cap_bottom = false
	side.mesh = cyl
	side.material_override = mat
	side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	side.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)), _at(Vector3(c.x, c.y, (LENS_BASE + LENS_SHOULDER) * 0.5)))
	add_child(side)
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = LENS_R
	sphere.height = LENS_R * 2.0
	sphere.is_hemisphere = true
	sphere.radial_segments = 28
	sphere.rings = 10
	dome.mesh = sphere
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var squash := (LENS_TOP + 0.0008 - LENS_SHOULDER) / LENS_R
	dome.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)).scaled(Vector3(1.0, 1.0, squash)), _at(Vector3(c.x, c.y, LENS_SHOULDER)))
	add_child(dome)
	var spill := OmniLight3D.new()
	spill.omni_range = 0.22
	spill.light_energy = 0.0
	spill.position = _at(Vector3(c.x, c.y, LENS_TOP + 0.03))
	add_child(spill)
	_spill.append(spill)


## The sector's name and state on its cream plate (measured by dev/fit_overlays).
func _plate(model: Node3D, i: int) -> void:
	var xf := Console.part_transform(model, "plate_%d" % i)
	var ink := Color(0.1, 0.09, 0.075)
	var code := _ink(str(ROWS[i][0]), UiTheme.stencil(), 0.00042, ink)
	code.transform = xf * Transform3D(Basis(), Vector3(0, 0.006, 0.0012))
	var state := str(ROWS[i][1])
	var status := _ink(tr("sector.off" if state == "sector.n2" else state).to_upper(), UiTheme.stencil(), 0.00017, ink)
	status.transform = xf * Transform3D(Basis(), Vector3(0, -0.0125, 0.0012))


func _ink(text: String, font: Font, pixel: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	add_child(l)
	return l


## Someone punched the date into label tape and stuck it beside N2: when it went dark.
func _tape() -> void:
	var text := tr("sector.n2")
	var length := 0.016 + text.length() * 0.0074
	var at := Vector3(-0.205 + length * 0.5, float(LAMP_XY[1].y) - 0.04, PANEL_Z + 0.0004)
	var tape := StationBuilder.box(self, Vector3(length, 0.019, 0.0008), Vector3.ZERO, StationBuilder.paint(Color(0.025, 0.025, 0.03), 0.45))
	tape.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(-1.5)), _at(at))
	tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var letters := _ink(text.to_upper(), UiTheme.mono(), 0.00019, Color(0.88, 0.88, 0.84))
	letters.transform = tape.transform * Transform3D(Basis(), Vector3(0, -0.0004, 0.0006))
	letters.width = 2000.0


## Lamps as the grid is: green where the sector has power, red where it has none.
func _show_state() -> void:
	for i in ROWS.size():
		var on: bool = ROWS[i][1] == "sector.ok"
		_light(i, GREEN if on else RED, 2.0 if on else 1.4)


func _light(i: int, color: Color, energy: float) -> void:
	_lenses[i].emission = color
	_lenses[i].emission_energy_multiplier = energy
	_lenses[i].albedo_color = color * 0.35
	_spill[i].light_color = color
	_spill[i].light_energy = 0.06 * energy


## The guarded button goes in; at the bottom its contact closes and every lamp lights (the bulbs are
## good); held a moment, let go, its spring brings it back out and the lamps go back to the board.
func _lamp_test() -> void:
	if _testing:
		return
	_testing = true
	_rest = _button.position
	_press = Motion.Drive.new(0.25, 9.0, 9.0, 0.0, BUTTON_TRAVEL)
	_press.set_target(BUTTON_TRAVEL)
	_spring = Motion.Spring.new(9.0, 0.45, 0.0, BUTTON_TRAVEL, 0.25)
	_spring.hit_stop.connect(func(speed: float, side: int) -> void:
		if side < 0:   # back against its guard ring
			AudioDirector.play_at("click", _button.global_position, self, Motion.thud_db(speed, 0.2, -26.0) - 8.0, 1.2))
	_phase = "in"
	_held = 0.0


const LAMP_HOLD := 1.4      # seconds the thumb keeps it down
const FILAMENT := 0.08      # seconds a filament takes to light or go dark


func _process(delta: float) -> void:
	if not _testing:
		return
	var depth := 0.0
	match _phase:
		"in":
			depth = _press.step(delta)
			if depth >= BUTTON_TRAVEL:   # bottomed: the contact closes, in this frame
				AudioDirector.play_at("click", _button.global_position, self, -6.0, 0.7)
				_phase = "held"
		"held":
			depth = BUTTON_TRAVEL
			_held += delta
			if _held >= LAMP_HOLD:
				_spring.snap_to(BUTTON_TRAVEL)
				_spring.goal = -0.002   # (its spring presses it on against the ring)
				_phase = "out"
		"out":
			depth = maxf(_spring.step(delta), 0.0)
			if absf(_spring.v) < 0.001 and depth <= 0.0005:
				depth = 0.0
				_phase = ""
	var lit := _phase == "held" or (_phase == "out" and depth > BUTTON_TRAVEL * 0.5)
	var was := _glow
	_glow = move_toward(_glow, 1.0 if lit else 0.0, delta / FILAMENT)
	if _glow != was:   # each lamp between what the board shows and the test's full glow
		var g := _glow * _glow
		for i in ROWS.size():
			var on: bool = ROWS[i][1] == "sector.ok"
			_light(i, (GREEN if on else RED).lerp(TEST, g), lerpf(2.0 if on else 1.4, 3.2, g))
	_button.position = _rest + Vector3(0, 0, -depth)
	if _phase == "" and _glow <= 0.0:
		_button.position = _rest
		_testing = false
