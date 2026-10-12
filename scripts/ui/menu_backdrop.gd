class_name MenuBackdrop
extends Node3D
## Title screen backdrop (Allan: "psychological horror"): the radio room at four in the morning.
## The RK-7 console glows under one pendant; the operator's chair stands empty in front of it and
## turns a little on its own; the desk mic, the headset and the shift notes wait on the worktop.
## The CRTs breathe: the left one draws the carrier, the right one types what the station hears
## ("147,30 MHz", "TURNO 214", the player's own name). Now and then the lamp stutters, the static
## rises, and in the doorway at the back, right of the desk, someone is standing who was not there
## before; at the next stutter she is gone. Nothing attacks. The camera drifts in very slowly from
## behind the chair.

signal presence_changed(shown: bool)   # the figure in the doorway (the menu glitches its title)

const RADIO := preload("res://assets/models/articulated/radio_console.scn")
const CHAIR := preload("res://assets/models/articulated/operator_chair.scn")
const MIC := preload("res://assets/models/props/desk_microphone.glb")
const HEADSET := preload("res://assets/models/props/headset.glb")
const CLIPBOARD := "clipboard"   # CC0 kit model
const CRT_SHADER := preload("res://assets/shaders/crt_procedural.gdshader")
const CONSOLE_AT := Vector3(0.0, 0.0, -0.6)
const DOOR_X := 2.05                   # the doorway in the back wall, right of the desk
const DOOR_W := 0.9
const WALL_Z := -1.25                  # the back wall's centre plane
const FIRST_VISIT := 14.0              # seconds before she first stands in the door
const VISIT_EVERY := Vector2(26.0, 44.0)

var _cam: Camera3D
var _t: float = 0.0
var _lamp: OmniLight3D
var _lamp_base: float = 1.25
var _pendant: Node3D
var _chair_seat: Node3D
var _chair_turn: float = 0.0
var _chair_dir: float = 0.0
var _crt_text: Label
var _scope: _Scope
var _screens: Array[ScreenSurface] = []
var _crt_line: int = 0
var _crt_time: float = 0.0
var _typed: int = 0
var _figure: Node3D
var _figure_light: OmniLight3D
var _next_visit: float = FIRST_VISIT
var _visit_left: float = 0.0
var _flicker: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_environment()
	_room()
	_console()
	_chair()
	_doorway()
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.current = true
	_cam.attributes = CameraAttributesPractical.new()
	(_cam.attributes as CameraAttributesPractical).dof_blur_far_enabled = true
	(_cam.attributes as CameraAttributesPractical).dof_blur_far_distance = 4.3
	(_cam.attributes as CameraAttributesPractical).dof_blur_far_transition = 2.5
	(_cam.attributes as CameraAttributesPractical).dof_blur_amount = 0.06
	add_child(_cam)
	_place_camera(0.0)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.42, 0.48)
	env.ambient_light_energy = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.035
	env.volumetric_fog_albedo = Color(0.8, 0.82, 0.84)
	env.volumetric_fog_anisotropy = 0.65
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## A corner of the radio room: floor, back wall with its painted band and a doorway onto a dark
## corridor (right of the desk, where she stands), the right wall, a ceiling with a pipe run.
func _room() -> void:
	var b := StationBuilder
	b.box(self, Vector3(8, 0.2, 6), Vector3(0, -0.1, 0.5), b.surface("floor"))
	b.box(self, Vector3(8, 0.2, 6), Vector3(0, b.HEIGHT + 0.1, 0.5), b.surface("ceiling"))
	var left := DOOR_X - DOOR_W * 0.5
	var right := DOOR_X + DOOR_W * 0.5
	var door_h := 2.1
	b.box(self, Vector3(left + 4.0, b.HEIGHT, 0.2), Vector3((left - 4.0) * 0.5, b.HEIGHT * 0.5, WALL_Z), b.surface("wall_plaster"))
	b.box(self, Vector3(4.0 - right, b.HEIGHT, 0.2), Vector3((right + 4.0) * 0.5, b.HEIGHT * 0.5, WALL_Z), b.surface("wall_plaster"))
	b.box(self, Vector3(DOOR_W, b.HEIGHT - door_h, 0.2), Vector3(DOOR_X, door_h + (b.HEIGHT - door_h) * 0.5, WALL_Z), b.surface("wall_plaster"))
	b.box(self, Vector3(left + 4.0, b.BAND, 0.02), Vector3((left - 4.0) * 0.5, b.BAND * 0.5, WALL_Z + 0.11), b.surface("band"))
	b.box(self, Vector3(4.0 - right, b.BAND, 0.02), Vector3((right + 4.0) * 0.5, b.BAND * 0.5, WALL_Z + 0.11), b.surface("band"))
	# A plain steel frame (no hazard paint here: the eye should find the doorway by itself).
	var steel := b.paint(Color(0.11, 0.115, 0.11), 0.55, 0.6)
	for side in [-1.0, 1.0]:
		b.box(self, Vector3(0.08, door_h, 0.3), Vector3(DOOR_X + side * (DOOR_W * 0.5 + 0.028), door_h * 0.5, WALL_Z), steel)
	b.box(self, Vector3(DOOR_W + 0.16, 0.1, 0.31), Vector3(DOOR_X, door_h + 0.038, WALL_Z), steel)
	b.box(self, Vector3(0.2, b.HEIGHT, 6), Vector3(-2.9, b.HEIGHT * 0.5, 0.5), b.surface("wall_plaster"))
	b.box(self, Vector3(0.2, b.HEIGHT, 6), Vector3(2.9, b.HEIGHT * 0.5, 0.5), b.surface("wall_plaster"))
	# The corridor beyond: dark paint going nowhere, lit only by a red emergency lamp on its far wall
	# (the wall you see past her shoulder), so whoever stands in the door is a cut-out against it.
	var deep := 4.0
	var mid_z := WALL_Z - 0.1 - deep * 0.5
	var soot := b.paint(Color(0.1, 0.095, 0.09), 0.95)
	b.box(self, Vector3(1.8, 0.2, deep), Vector3(DOOR_X, -0.1, mid_z), soot)
	b.box(self, Vector3(1.8, 0.2, deep), Vector3(DOOR_X, b.HEIGHT + 0.1, mid_z), soot)
	b.box(self, Vector3(0.2, b.HEIGHT, deep), Vector3(DOOR_X - 0.9, b.HEIGHT * 0.5, mid_z), soot)
	b.box(self, Vector3(0.2, b.HEIGHT, deep), Vector3(DOOR_X + 0.9, b.HEIGHT * 0.5, mid_z), b.paint(Color(0.24, 0.22, 0.2), 0.9))
	b.box(self, Vector3(1.8, b.HEIGHT, 0.2), Vector3(DOOR_X, b.HEIGHT * 0.5, WALL_Z - 0.2 - deep), soot)
	# The red lamp hangs on the corridor's left wall, out of sight: only its wash on the far wall shows.
	var red := OmniLight3D.new()
	red.light_color = Color(1.0, 0.13, 0.07)
	red.light_energy = 2.2
	red.omni_range = 2.8
	red.position = Vector3(DOOR_X - 0.6, 2.2, WALL_Z - 2.3)
	add_child(red)
	b.box(self, Vector3(0.07, 0.08, 0.16), Vector3(DOOR_X - 0.78, 2.4, WALL_Z - 2.3), b.emissive(Color(1.0, 0.18, 0.1), 3.0))
	b.pipe(self, Vector3(-2.8, 2.45, -1.0), Vector3(2.8, 2.45, -1.0), 0.05)
	Kit.place(self, "wall_clock", Vector3(-1.4, 1.95, -1.15), 0.0, 1.0, "prop", true)
	# The pendant over the desk, swinging a little; it is what flickers.
	_lamp = b.bulb(self, Vector3(0.35, 2.25, -0.15), _lamp_base, 5.5)
	for node in get_children():
		if node.has_meta("pendant"):
			_pendant = node


func _console() -> void:
	var console := RADIO.instantiate() as Node3D
	console.position = CONSOLE_AT
	add_child(console)
	# The two CRTs, laid on their measured glass like the radio's in the station (dev/fit_overlays):
	# the carrier on the left, the typed lines on the right.
	for part in ["screen_left", "screen_right"]:
		var fit := Console.fit_data(Console.source_of(console), part)
		var screen := ScreenSurface.new(Vector2(float(fit["size"][0]), float(fit["size"][1])) * 1.01, Vector2i(400, 300))
		screen.relief = fit.get("relief", [])
		screen.clearance = float(fit.get("clearance", 0.0008))
		screen.transform = _fit_xf(console, fit)
		add_child(screen)
		screen.set_corner_radius.call_deferred(clampf(float(fit.get("corner", 0.0)), 0.0, 0.3))
		_screens.append(screen)
		var root := UiTheme.screen_root(screen.viewport)
		if part == "screen_left":
			_scope = _Scope.new()
			_scope.position = Vector2(12, 12)
			_scope.size = Vector2(376, 276)
			root.add_child(_scope)
		else:
			_crt_text = UiTheme.label("", 64)
			_crt_text.position = Vector2(30, 58)
			_crt_text.size = Vector2(345, 230)
			_crt_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			root.add_child(_crt_text)
	var top := CONSOLE_AT.y + 0.735
	var mic := MIC.instantiate() as Node3D
	mic.position = CONSOLE_AT + Vector3(0.36, 0.735, 0.24)
	mic.rotation_degrees.y = -24.0
	add_child(mic)
	var headset := HEADSET.instantiate() as Node3D
	headset.position = CONSOLE_AT + Vector3(-0.18, 0.735, 0.3)
	headset.rotation_degrees.y = 35.0
	add_child(headset)
	var notes := Kit.place(self, CLIPBOARD, CONSOLE_AT + Vector3(-0.42, top, 0.28), 12.0)
	notes.set_meta("qa_float_ok", true)


## A fit (origin and axes in the model's space) as a transform in this node's space; the same
## sum as Console.fit_transform (the import's own root transform taken back out).
func _fit_xf(model: Node3D, fit: Dictionary) -> Transform3D:
	var fresh := (load(model.scene_file_path) as PackedScene).instantiate() as Node3D
	var import_xf := fresh.transform
	fresh.free()
	var o := Vector3(fit["origin"][0], fit["origin"][1], fit["origin"][2])
	var basis := Basis(Vector3(fit["x"][0], fit["x"][1], fit["x"][2]), Vector3(fit["y"][0], fit["y"][1], fit["y"][2]), Vector3(fit["z"][0], fit["z"][1], fit["z"][2]))
	return model.transform * import_xf.affine_inverse() * Transform3D(basis, o)


## The operator's chair, pushed back and turned away from the desk; its seat turns by itself.
func _chair() -> void:
	var chair := CHAIR.instantiate() as Node3D
	chair.position = CONSOLE_AT + Vector3(-0.15, 0, 1.05)
	chair.rotation_degrees.y = 200.0
	add_child(chair)
	_chair_seat = Console.joint(chair, "seat")


## Her: the survivor's model, unlit dark, just inside the doorway, facing the chair; lit only from
## the corridor behind her.
func _doorway() -> void:
	_figure = Node3D.new()
	_figure.position = Vector3(DOOR_X + 0.15, 0, WALL_Z - 0.3)
	_figure.rotation.y = atan2(-1.35 - _figure.position.x, 1.9 - _figure.position.z)   # towards the camera
	add_child(_figure)
	var model := CitySet.MARA.instantiate() as Node3D
	_figure.add_child(model)
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0.015, 0.015, 0.016)
	shade.roughness = 1.0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = shade
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var anim := players[0] as AnimationPlayer
		if anim.has_animation("Idle"):
			anim.play("Idle")
			anim.speed_scale = 0.4
	_figure_light = OmniLight3D.new()
	_figure_light.light_color = Color(1.0, 0.22, 0.14)
	_figure_light.light_energy = 0.0
	_figure_light.omni_range = 2.2
	_figure_light.position = Vector3(DOOR_X, 1.7, WALL_Z - 1.2)
	add_child(_figure_light)
	_figure.visible = "--figure" in OS.get_cmdline_user_args()   # dev: capture her


func _process(delta: float) -> void:
	_t += delta
	_place_camera(_t)
	_swing(delta)
	_type_crt(delta)
	_visit(delta)


## From behind the chair towards the console, so slowly it is hard to tell the room is moving.
func _place_camera(t: float) -> void:
	var push := 1.0 - exp(-t / 90.0)
	var from := Vector3(-1.75, 1.42, 2.55).lerp(Vector3(-1.35, 1.36, 1.85), push)
	from += Vector3(sin(t * 0.21) * 0.02, sin(t * 0.33) * 0.012, 0)   # a held camera, breathing
	_cam.position = from
	_cam.look_at(Vector3(0.05 + sin(t * 0.05) * 0.08, 0.98, -0.62), Vector3.UP)


## The pendant drifts on its chain; the chair's seat creaks round a few degrees and back.
func _swing(delta: float) -> void:
	if _pendant:
		_pendant.rotation = Vector3(sin(_t * 0.6) * 0.035, 0, sin(_t * 0.43 + 1.0) * 0.03)
	if _chair_seat:
		var target := sin(_t * 0.11) * 14.0 + sin(_t * 0.037) * 9.0
		var dir := signf(target - _chair_turn)
		if dir != 0.0 and dir != _chair_dir:
			_chair_dir = dir
			AudioDirector.play_sfx("chair", -24.0, _rng.randf_range(0.55, 0.7))   # it creaks as it turns back
		_chair_turn = target
		Console.drive_joint(_chair_seat, _chair_turn, delta, 3.0)
	# The lamp: steady, but it stutters while she is near.
	if _flicker > 0.0:
		_flicker -= delta
		_lamp.light_energy = _lamp_base * (0.08 if _rng.randf() < 0.55 else 1.0)
	else:
		_lamp.light_energy = _lamp_base * (0.97 + 0.03 * sin(_t * 23.0))


## The right CRT types one line at a time, holds it, then clears.
func _type_crt(delta: float) -> void:
	if _crt_text == null:
		return
	var line := StoryText.fill(tr("menu.crt.%d" % _crt_line))
	_crt_time += delta
	if _typed < line.length():
		if _crt_time > 0.11:
			_crt_time = 0.0
			_typed += 1
			if line[_typed - 1] != " " and line[_typed - 1] != "\n":
				AudioDirector.play_sfx("click", -30.0, _rng.randf_range(1.6, 2.0))
	elif _crt_time > 4.0:
		_crt_time = 0.0
		_typed = 0
		_crt_line = (_crt_line + 1) % 5
	var cursor := "_" if fmod(_t, 1.0) < 0.5 else " "
	_crt_text.text = line.substr(0, _typed) + cursor


## Now and then: the lamp stutters, the static swells, and she is in the doorway. At the next
## stutter she is gone.
func _visit(delta: float) -> void:
	if _visit_left > 0.0:
		_visit_left -= delta
		if _visit_left <= 0.0:
			_flicker = 0.5
			_figure.visible = false
			_figure_light.light_energy = 0.0
			_scope.level = 0.0
			for screen in _screens:
				screen.set_signal_quality(1.0)
			AudioDirector.set_loop("babble", -80.0, 0.6, "Radio")
			presence_changed.emit(false)
			_next_visit = _t + _rng.randf_range(VISIT_EVERY.x, VISIT_EVERY.y)
		return
	if _t >= _next_visit:
		_flicker = 0.6
		_figure.visible = true
		_figure_light.light_energy = 1.1
		_visit_left = _rng.randf_range(3.5, 6.0)
		_scope.level = 1.0   # a voice on a dead channel
		for screen in _screens:
			screen.set_signal_quality(0.45)
		AudioDirector.play_sfx("thunk", -20.0, 0.5)
		AudioDirector.set_loop("babble", -26.0, 0.6, "Radio")
		presence_changed.emit(true)


## The left CRT: an oscilloscope on a dead carrier. Hiss on a flat line, until something speaks.
class _Scope extends Control:
	var level: float = 0.0
	var _shown: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		_shown = move_toward(_shown, level, delta * 2.0)
		queue_redraw()

	func _draw() -> void:
		var grid := Color(UiTheme.PHOSPHOR_DIM, 0.22)
		for i in range(1, 8):
			draw_line(Vector2(size.x * i / 8.0, 0), Vector2(size.x * i / 8.0, size.y), grid, 1.0)
		for j in range(1, 6):
			draw_line(Vector2(0, size.y * j / 6.0), Vector2(size.x, size.y * j / 6.0), grid, 1.0)
		var mid := size.y * 0.5
		var points := PackedVector2Array()
		var n := 180
		for i in n + 1:
			var u := i / float(n)
			var hiss := (randf() - 0.5) * 7.0
			var envelope := maxf(sin(u * 9.0 - _t * 2.4), 0.0) * sin(u * 2.3 + _t * 0.7)
			var voice := sin(u * 140.0 + _t * 30.0) * envelope * size.y * 0.36 * _shown
			points.append(Vector2(u * size.x, mid + hiss + voice))
		draw_polyline(points, UiTheme.PHOSPHOR, 2.5, true)
