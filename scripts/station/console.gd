class_name Console
extends Node3D
## Base for every station console (TECH_DESIGN §11, focus mode). Using it glides the camera to
## `focus` and frees a pointer; pointer events are ray-cast onto the console's ScreenSurfaces and
## pushed into their viewports. Subclasses build their model and screens in `_build()` and react
## to the simulation in `_refresh()`, called every frame while the console is visible.

signal focus_entered
signal focus_exited

var focus: Marker3D
var screens: Array[ScreenSurface] = []
var interactable: Interactable
var focused: bool = false
var power_load: String = ""   # screens go dark when this load is unpowered ("" = always on)
var _reaches: Dictionary = {}  # side → {"pivot", "until"} (see reach())


func _ready() -> void:
	focus = Marker3D.new()
	focus.name = "Focus"
	add_child(focus)
	_build()
	if interactable:
		interactable.used.connect(_on_used)


func _process(delta: float) -> void:
	if not Sim.sim:
		return
	var on := power_load == "" or PowerConsole.fed(power_load)   # (as the power panel shows it)
	for s in screens:
		s.set_powered(on)
	_refresh(delta)


## Override: create model, screens, interactable and set the focus marker.
func _build() -> void:
	pass


## Override: update visuals from Sim.sim.
func _refresh(_delta: float) -> void:
	pass


## Override: true when the console uses movement actions itself (robot driving), so the
## controller's left stick does not move the virtual pointer.
func wants_movement_input() -> bool:
	return false


## Override: the parts of the frame (HUD pixels) that the notes and the subtitles keep off while
## this console is in focus: the radio's screens, the zoomed camera's stamp (playtest 15/10).
func hud_keep_clear() -> Array[Rect2]:
	return []


## Where a rect of one of this console's screens (its viewport's pixels) stands on the HUD now.
func screen_rect_on_hud(screen: ScreenSurface, pixels: Rect2) -> Rect2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Rect2()
	var r := Rect2(cam.unproject_position(screen.to_world_pos(pixels.position)), Vector2.ZERO)
	for corner in [Vector2(pixels.end.x, pixels.position.y), pixels.end, Vector2(pixels.position.x, pixels.end.y)]:
		r = r.expand(cam.unproject_position(screen.to_world_pos(corner)))
	return r


## Override: keyboard/controller input while focused (pointer input goes to the screens).
func focus_input(_event: InputEvent) -> bool:
	return false


func add_screen(size_m: Vector2, local_transform: Transform3D, resolution: Vector2i = Vector2i(640, 480), feed: bool = false) -> ScreenSurface:
	var screen := ScreenSurface.new(size_m, resolution, feed)
	screen.transform = local_transform
	add_child(screen)
	screens.append(screen)
	return screen


## Shifts a model so it stands centred on x with its back at `back_z` and its base at `bottom_y`
## (console-local). Returns the offset applied, to translate measurements taken on the raw model.
func align_model(model: Node3D, back_z: float, bottom_y: float = 0.0) -> Vector3:
	var box := AABB()
	var first := true
	var to_local := global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (to_local * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var offset := Vector3(-box.get_center().x, bottom_y - box.position.y, back_z - box.position.z)
	model.position += offset
	return offset


## Places a screen flush on a model's display: samples the model surface at `center`
## (console-local x, y) and above/below it to find depth and tilt.
func fit_screen(model: Node3D, center: Vector2, size_m: Vector2, resolution: Vector2i = Vector2i(640, 480), feed: bool = false) -> ScreenSurface:
	var verts := _local_vertices(model)
	var dy := size_m.y * 0.35
	var r := size_m.x * 0.25
	var z_mid := _surface_z(verts, center.x, center.y, r)
	var z_top := _surface_z(verts, center.x, center.y + dy, r)
	var z_bot := _surface_z(verts, center.x, center.y - dy, r)
	var tilt := atan2(z_bot - z_top, 2.0 * dy)
	var t := Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(center.x, center.y, z_mid + 0.004))
	return add_screen(size_m, t, resolution, feed)


## Flat screen in front of everything inside its rectangle (for displays recessed in a deep bezel,
## where a tilted fit would sink under the frame).
func fit_screen_flat(model: Node3D, center: Vector2, size_m: Vector2, resolution: Vector2i = Vector2i(640, 480)) -> ScreenSurface:
	var front := -INF
	for v in _local_vertices(model):
		if absf(v.x - center.x) <= size_m.x * 0.5 and absf(v.y - center.y) <= size_m.y * 0.5:
			front = maxf(front, v.z)
	return add_screen(size_m, Transform3D(Basis(), Vector3(center.x, center.y, front + 0.003)), resolution)


## A CRT monitor (Poly Haven "television_02", CC0) standing at `pos` (console-local, its base),
## facing +Z, with a screen laid on its measured glass.
func add_tv(pos: Vector3, resolution: Vector2i = Vector2i(640, 480)) -> ScreenSurface:
	var tv := Kit.scene("television_02").instantiate() as Node3D
	tv.position = pos
	add_child(tv)
	for mi in tv.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta("qa", "console_part")
	return add_fitted_screen(tv, "screen", resolution)


# ---------------------------------------------------------------- fitted overlays

## Measured placements of the live parts over each model (dev/fit_overlays → data/console_fits.json):
## position, plane axes, true size and the relief of the face, in the model's own space.
static var _fits: Dictionary = {}
static var _import_xforms: Dictionary = {}   # model path -> the root transform the import gives it


static func fit_data(model_path: String, part: String) -> Dictionary:
	if _fits.is_empty():
		_fits = JSON.parse_string(FileAccess.get_file_as_string("res://data/console_fits.json"))
	return (_fits.get(model_path, {}) as Dictionary).get(part, {})


## The GLB a model came from: itself, or the source of an articulated scene (dev/articulate).
static func source_of(model: Node3D) -> String:
	return str(model.get_meta("source_model", model.scene_file_path))


## Console-local transform of a measured part on `model` (wherever the console moved it).
func fit_transform(model: Node3D, part: String) -> Transform3D:
	return part_transform(model, part)


## The same for any node holding a fitted model (the title screen's radio, the grid board): the
## part in the space of `model`'s parent.
static func part_transform(model: Node3D, part: String) -> Transform3D:
	var path := model.scene_file_path
	var fit := fit_data(source_of(model), part)
	assert(not fit.is_empty(), "no fit for %s %s: run dev/fit_overlays.tscn" % [path, part])
	if not _import_xforms.has(path):
		var fresh := (load(path) as PackedScene).instantiate() as Node3D
		_import_xforms[path] = fresh.transform
		fresh.free()
	var basis := Basis(_v3(fit["x"]), _v3(fit["y"]), _v3(fit["z"]))
	var local := Transform3D(basis, _v3(fit["origin"]))
	return model.transform * (_import_xforms[path] as Transform3D).affine_inverse() * local


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## A live meter seated on the printed one: same outline, following the face's relief.
func add_fitted_gauge(model: Node3D, part: String, style: Gauge.Style) -> Gauge:
	var fit := fit_data(source_of(model), part)
	# 3% larger than the printed face, so its edge tucks under the bezel instead of leaving a sliver.
	var size := Vector2(float(fit["size"][0]), float(fit["size"][1])) * 1.03
	var g := Gauge.new(style, size, fit.get("relief", []), float(fit.get("clearance", 0.0008)))
	g.transform = fit_transform(model, part)
	add_child(g)
	return g


## A screen laid on a model's measured CRT glass: its outline, curvature and rounded corners.
func add_fitted_screen(model: Node3D, part: String, resolution: Vector2i = Vector2i(640, 480), feed: bool = false, shared_world: bool = false, paper: bool = false) -> ScreenSurface:
	var fit := fit_data(source_of(model), part)
	var size := Vector2(float(fit["size"][0]), float(fit["size"][1])) * 1.01
	var screen := ScreenSurface.new(size, resolution, feed, shared_world)
	screen.paper = paper
	screen.relief = fit.get("relief", [])
	screen.clearance = float(fit.get("clearance", 0.0008))
	screen.transform = fit_transform(model, part)
	add_child(screen)
	screens.append(screen)
	screen.set_corner_radius.call_deferred(clampf(float(fit.get("corner", 0.0)), 0.0, 0.3))
	return screen


## A lamp cap seated on a printed lamp's dome (base on the panel, top just over the dome's top);
## returns its material so the console can light it.
func add_fitted_lamp(model: Node3D, part: String, color: Color) -> StandardMaterial3D:
	var fit := fit_data(source_of(model), part)
	var r := maxf(float(fit["size"][0]), float(fit["size"][1])) * 0.5
	var height := maxf(float(fit.get("top", 0.0)), 0.002) + 0.0008
	var lamp := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = r
	dome.height = r * 2.0
	dome.is_hemisphere = true
	lamp.mesh = dome
	var mat := StationBuilder.emissive(color, 0.0)
	lamp.material_override = mat
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var xf := fit_transform(model, part)
	# The hemisphere's flat side lies on the panel plane; scale its height to the measured dome.
	lamp.transform = xf * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)).scaled(Vector3(1.0, 1.0, height / r)), Vector3.ZERO)
	add_child(lamp)
	return mat


func _local_vertices(model: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var to_local := global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var xf := to_local * mi.global_transform
		for v in mi.mesh.get_faces():
			out.append(xf * v)
	return out


func _surface_z(verts: PackedVector3Array, x: float, y: float, r: float) -> float:
	var best := -INF
	for v in verts:
		if absf(v.x - x) < r and absf(v.y - y) < 0.02:
			best = maxf(best, v.z)
	return best if best > -INF else 0.0


func add_interactable(prompt_key: String, size: Vector3, local_pos: Vector3) -> Interactable:
	interactable = Interactable.new(prompt_key, size)
	interactable.position = local_pos
	add_child(interactable)
	return interactable


## Static collision so the player cannot walk through the console.
func add_blocker(size: Vector3, local_pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = local_pos
	add_child(body)


## Static collision following a console's side outline: convex (z, y) points, console-local,
## extruded across `width`. A panel that slopes up behind a worktop gets its own outline, so only
## the worktop's real height stands between the eyes and what lies on it.
func add_profile_blocker(profile: PackedVector2Array, width: float, center_x: float = 0.0) -> void:
	var points := PackedVector3Array()
	for p in profile:
		for side: float in [-0.5, 0.5]:
			points.append(Vector3(center_x + width * side, p.y, p.x))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var body := StaticBody3D.new()
	body.add_child(shape)
	add_child(body)


## A joint of an articulated model (dev/articulate): its pivot node and axis, or null.
static func joint(model: Node3D, name: String) -> Node3D:
	return model.find_child("pivot_" + name, true, false) as Node3D


## Moves a joint towards `amount`, easing (call every frame): degrees about its axis, or metres
## along it for a sliding joint (slide_x).
static func drive_joint(pivot: Node3D, amount: float, delta: float, speed: float = 10.0) -> void:
	if pivot == null:
		return
	if not pivot.has_meta("rest"):
		pivot.set_meta("rest", pivot.transform)
		pivot.set_meta("angle", 0.0)
	var value := amount
	if speed < 1000.0:   # (1000 and up: put it there, a part posed or driven by its own physics)
		value = _drive_step(pivot, amount, delta, speed)
	else:
		var d: Variant = (pivot.get_meta("drive_m") if pivot.has_meta("drive_m") else null)
		if d is Motion.Drive:
			(d as Motion.Drive).x = amount
			(d as Motion.Drive).v = 0.0
			(d as Motion.Drive).target = amount
	pivot.set_meta("angle", value)
	var axis: Vector3 = (pivot.get_meta("axis") as Vector3).normalized()
	var rest: Transform3D = pivot.get_meta("rest")
	if str(pivot.get_meta("type", "")).begins_with("slide"):
		pivot.transform = Transform3D(rest.basis, rest.origin + rest.basis * axis * value)
	else:
		pivot.transform = Transform3D(Basis(axis, deg_to_rad(value)) * rest.basis, rest.origin)


## A part's motor (Motion.Drive, kept on the pivot): it speeds up, cruises and brakes onto where it
## is sent, and follows a mark that moves without overshooting it (it used to approach
## exponentially: off at full speed, never quite there). Its limits: the pivot's "drive" meta
## {"vmax", "amax", "notch", "pull"} (degrees, or metres on a slide), else from `speed` (the old
## rate: a quick part has a quick motor). A long throw is spun faster (a hand turns a big knob
## quickly), so nothing takes much longer than it did.
static func _joint_drive(pivot: Node3D, amount: float, speed: float) -> Motion.Drive:
	var d: Variant = (pivot.get_meta("drive_m") if pivot.has_meta("drive_m") else null)
	if d is Motion.Drive:
		return d
	var slide := str(pivot.get_meta("type", "")).begins_with("slide")
	var profile: Dictionary = pivot.get_meta("drive", {})
	var vmax := float(profile.get("vmax", clampf(speed * (0.04 if slide else 25.0), 0.05 if slide else 60.0, 0.6 if slide else 600.0)))
	var amax := float(profile.get("amax", vmax * speed * 0.75))
	var drive := Motion.Drive.new(vmax, amax)
	drive.x = float(pivot.get_meta("angle", 0.0))
	drive.target = drive.x
	pivot.set_meta("drive_m", drive)
	pivot.set_meta("drive_vmax", vmax)
	if profile.has("notch") or profile.has("positions"):
		var detent := Motion.Detent.new(drive, float(profile.get("notch", 0.0)), float(profile.get("pull", 0.3)), profile.get("positions", []))
		pivot.set_meta("detent_m", detent)
		if pivot.has_meta("on_click"):
			detent.clicked.connect(pivot.get_meta("on_click") as Callable)
	return drive


static func _drive_step(pivot: Node3D, amount: float, delta: float, speed: float) -> float:
	var d := _joint_drive(pivot, amount, speed)
	var base := float(pivot.get_meta("drive_vmax"))
	if absf(amount - d.target) > base * 0.25:   # sent far: the hand spins it faster
		d.vmax = maxf(base, absf(amount - d.x) * speed * 0.5)
		d.amax = maxf(d.amax, d.vmax * speed * 0.75)
		d.brake = d.amax
	elif absf(amount - d.x) < base * 0.1:   # (closing in: back to its own pace)
		d.vmax = base
	d.follow(amount, delta, speed)
	var detent: Variant = (pivot.get_meta("detent_m") if pivot.has_meta("detent_m") else null)
	if detent is Motion.Detent:
		return (detent as Motion.Detent).step(delta)
	return d.x


## The grip of an articulated part, in world space: the top of a lever, the face of a knob.
static func grip_point(pivot: Node3D) -> Vector3:
	if not pivot.has_meta("grip"):
		var box := AABB()
		var first := true
		for c in pivot.get_children():
			if c is MeshInstance3D:
				var b := (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
				box = b if first else box.merge(b)
				first = false
		var g := box.get_center()
		if str(pivot.get_meta("type", "")).begins_with("hinge"):
			g.y = box.end.y - minf(0.015, box.size.y * 0.15)
		pivot.set_meta("grip", g)
	return pivot.global_transform * (pivot.get_meta("grip") as Vector3)


## The operator's hand closed on what it went for (ConsoleArms says so on the frame it gets there):
## the part may move from then on, not before (docs/ACABAMENTO.md: the effect after its cause).
## `pivot` is the part reached for, or null for a grip the console holds all along (the levers).
signal hand_touched(side: String, pivot: Node3D)
signal hand_released(side: String)

const REACH_GIVE_UP := 0.8   # seconds: a hand that has not got there by then lets the part go anyway

var _touching: Dictionary = {}   # side → true while that hand is on its grip (ConsoleArms)


## Game time in ms, as the physics steps it (a movie recorded at a fixed rate keeps its timing).
static func _hand_now() -> int:
	return Engine.get_physics_frames() * 1000 / maxi(Engine.physics_ticks_per_second, 1)


## The operator reaches for a part (a switch flipping, a knob turning) and holds it `seconds` from
## the moment the hand is on it. Reaching again for the part the hand is on keeps it there.
func reach(side: String, pivot: Node3D, seconds: float = 0.6) -> void:
	if pivot == null:
		return
	var now := _hand_now()
	var r: Dictionary = _reaches.get(side, {})
	var on: bool = r.get("pivot") == pivot and is_reaching(side) and int(r.get("touched", -1)) >= 0
	_reaches[side] = {"pivot": pivot, "since": now, "hold": int(seconds * 1000.0), "touched": now if on else -1}


func is_reaching(side: String) -> bool:
	if not _reaches.has(side):
		return false
	var r: Dictionary = _reaches[side]
	var now := _hand_now()
	if int(r["touched"]) < 0:
		return now - int(r["since"]) < int(REACH_GIVE_UP * 1000.0)
	return now - int(r["touched"]) < int(r["hold"])


## The hand of `side` is on its grip (on `pivot`, when one is given): a part waits for this to move.
## Nobody at the console (or the hand gave up getting there), nothing waits.
func touching(side: String, pivot: Node3D = null) -> bool:
	if not _touching.get(side, false):
		return false
	return pivot == null or (_reaches.has(side) and _reaches[side]["pivot"] == pivot)


## The part may move now: the hand is on it, or no hand is coming for it (not focused, or it gave up).
func part_free(side: String, pivot: Node3D) -> bool:
	return not focused or touching(side, pivot) or not is_reaching(side)


## ConsoleArms: the hand of `side` reached its grip (true) or left it (false).
func set_hand_contact(side: String, on: bool) -> void:
	if on == bool(_touching.get(side, false)):
		return
	_touching[side] = on
	var r: Dictionary = _reaches.get(side, {})
	if on:
		if not r.is_empty() and int(r["touched"]) < 0 and is_reaching(side):
			r["touched"] = _hand_now()
		hand_touched.emit(side, r.get("pivot") if is_reaching(side) else null)
	else:
		hand_released.emit(side)


## Where the operator's hands go while focused here (world space): {"left": Vector3, "right": Vector3};
## a missing side rests on the desk. Consoles with levers held all the time override this.
func hand_targets(_cam: Transform3D) -> Dictionary:
	var out := {}
	for side in _reaches:
		if is_reaching(side) and is_instance_valid(_reaches[side]["pivot"]):
			out[side] = grip_point(_reaches[side]["pivot"])
	return out


## The part each hand is going for (side → its pivot), for the glove to close on its shape.
## Consoles holding grips of their own (the levers) may override this.
func hand_parts() -> Dictionary:
	var out := {}
	for side in _reaches:
		if is_reaching(side) and is_instance_valid(_reaches[side]["pivot"]):
			out[side] = _reaches[side]["pivot"]
	return out


func instance_model(scene: PackedScene, local_pos: Vector3 = Vector3.ZERO, yaw_deg: float = 0.0) -> Node3D:
	var model := scene.instantiate() as Node3D
	model.position = local_pos
	model.rotation_degrees.y = yaw_deg
	add_child(model)
	return model


func _on_used(player: Node) -> void:
	if power_load != "" and Sim.sim and not Sim.sim.power.is_powered(power_load):
		var station := get_tree().get_first_node_in_group("station")
		if station:
			var label := tr(str(Sim.sim.power.definition(power_load).get("label_key", power_load)))
			station.note(tr("note.no_power") % label, 4.0)
	if player.has_method("enter_focus"):
		player.enter_focus(self)


func on_focus_entered() -> void:
	focused = true
	focus_entered.emit()


func on_focus_exited() -> void:
	focused = false
	zoom_surface = null
	focus_exited.emit()


# ---------------------------------------------------------------- reading zoom

## Small print where the game happens read 8–10 px at 1280×720 from the focus views (audit 15/10:
## the board's cards ~10 px, the timeline's stamps ~8 px, the recorder's paper ~9 px). As on the camera
## bank, one click leans in on the spot under the pointer, close enough that the surface's smallest
## print stands ZOOM_TEXT_PX tall on a 720-line frame (more at 1080p: the view scales with it); a click
## on nothing, or {focus_exit}, leans back.
const ZOOM_TEXT_PX := 17.0
const ZOOM_REF_HEIGHT := 720.0
## Leaning in, the middle of the frame (this share of its half-size each way): a click there leans
## back, one outside it looks there.
const ZOOM_MIDDLE := 0.64

## The surface leaned in on (null: the console's own focus view) and the pixel it is centred on.
var zoom_surface: ScreenSurface = null
var zoom_pixel: Vector2 = Vector2.ZERO
var _zoom_font: float = 0.0
var _zoom_whole: bool = false   # a whole screen leaned in on (Console.add_reading_zoom)
## A whole screen leaned in on takes at most this share of the frame's height, from near its top:
## the subtitles' band at the foot stays clear of it (they hid the recorder's hour marks).
const WHOLE_SHARE := 0.78
const WHOLE_TOP := 0.02


## How tall print of `font_px` (surface pixels, `m_per_px` metres each) stands on a frame `height`
## lines tall, seen square from `distance` metres through a vertical field of view of `fov_deg`.
static func text_px_at(m_per_px: float, font_px: float, distance: float, fov_deg: float, height: float = ZOOM_REF_HEIGHT) -> float:
	return font_px * m_per_px * height / (2.0 * distance * tan(deg_to_rad(fov_deg) * 0.5))


## The distance at which that print stands `text_px` tall on a 720-line frame.
static func zoom_distance_for(m_per_px: float, font_px: float, fov_deg: float, text_px: float = ZOOM_TEXT_PX) -> float:
	return font_px * m_per_px * ZOOM_REF_HEIGHT / (2.0 * text_px * tan(deg_to_rad(fov_deg) * 0.5))


func is_zoomed() -> bool:
	return zoom_surface != null


## Leans in on `pixel` of `screen` (its viewport's pixels) so that its print of `font_px` reads
## ZOOM_TEXT_PX; the view stays on the surface (no bare wall at its edges).
func zoom_to(screen: ScreenSurface, pixel: Vector2, font_px: float, whole: bool = false) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.console != self:
		return
	zoom_surface = screen
	zoom_pixel = pixel
	_zoom_font = font_px
	_zoom_whole = whole
	p.refocus(zoom_transform(screen, pixel, font_px, p.camera.fov, get_viewport().get_visible_rect().size, whole))
	p.refresh_controls_hint()
	AudioDirector.play_sfx("step", -24.0, 1.3)   # leaning in, a shoe on the floor


## Back to the console's own focus view.
func unzoom() -> void:
	if zoom_surface == null:
		return
	zoom_surface = null
	var p := get_tree().get_first_node_in_group("player") as Player
	if p and p.console == self:
		p.refocus(focus.global_transform)
		p.refresh_controls_hint()
		AudioDirector.play_sfx("step", -24.0, 1.1)


## A click on a zoomable surface: leans in on it, or back out when already leaning in.
func toggle_zoom(screen: ScreenSurface, pixel: Vector2, font_px: float, whole: bool = false) -> void:
	if zoom_surface != null:
		unzoom()
	else:
		zoom_to(screen, pixel, font_px, whole)


## A click on bare paper (no button took it): in the focus view it leans in on that spot; leaning
## in, a click near the edge of the view looks there, one in the middle leans back.
func paper_click(screen: ScreenSurface, pixel: Vector2, font_px: float) -> void:
	if zoom_surface == null or not _in_middle(screen, pixel):
		zoom_to(screen, pixel, font_px)
	else:
		unzoom()


## Whether `pixel` of `screen` is in the middle of the frame now (not near its edges).
func _in_middle(screen: ScreenSurface, pixel: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or zoom_surface != screen:
		return false
	var p := get_tree().get_first_node_in_group("player") as Player
	var view: Transform3D = cam.global_transform
	if p and p.console == self:   # where the view is going, if it is still gliding there
		view = zoom_transform(screen, zoom_pixel, _zoom_font, cam.fov, get_viewport().get_visible_rect().size, _zoom_whole)
	var local := view.affine_inverse() * screen.to_world_pos(pixel)
	if local.z >= 0.0:
		return false
	var half_h := tan(deg_to_rad(cam.fov) * 0.5)
	var frame := get_viewport().get_visible_rect().size
	var ndc := Vector2(local.x / -local.z / (half_h * frame.x / frame.y), local.y / -local.z / half_h)
	return absf(ndc.x) < ZOOM_MIDDLE and absf(ndc.y) < ZOOM_MIDDLE


## Leaning in, a click on something near the edge of the view brings it to the middle; in the focus
## view, it leans in on it. (A press on a card, a stamp: the press does its own work too.)
func zoom_follow(screen: ScreenSurface, pixel: Vector2, font_px: float) -> void:
	if zoom_surface == null:
		zoom_to(screen, pixel, font_px)
		return
	if not _in_middle(screen, pixel):
		zoom_to(screen, pixel, font_px)


## The camera transform that looks square at `pixel` of `screen` from the reading distance, centred
## on it as far as the surface's edges allow. `whole`: the whole screen in the frame, near its top
## (no nearer than WHOLE_SHARE of the frame's height allows).
static func zoom_transform(screen: ScreenSurface, pixel: Vector2, font_px: float, fov_deg: float, frame: Vector2, whole: bool = false) -> Transform3D:
	var m_per_px := screen.size_m.x / float(screen.resolution.x)
	var d := zoom_distance_for(m_per_px, font_px, fov_deg)
	var t := tan(deg_to_rad(fov_deg) * 0.5)
	if whole:
		d = maxf(d, screen.size_m.y / WHOLE_SHARE / (2.0 * t))
		d = maxf(d, screen.size_m.x / (2.0 * t * frame.x / maxf(frame.y, 1.0)) / 0.96)
	var half_h := d * t
	var half := Vector2(half_h * frame.x / maxf(frame.y, 1.0), half_h)
	var local := Vector2((pixel.x / float(screen.resolution.x) - 0.5) * screen.size_m.x,
		(0.5 - pixel.y / float(screen.resolution.y)) * screen.size_m.y)
	for axis in 2:
		var room := screen.size_m[axis] * 0.5 - half[axis]
		local[axis] = 0.0 if room <= 0.0 else clampf(local[axis], -room, room)
	if whole:   # its top edge just under the frame's top
		local = Vector2(0.0, screen.size_m.y * 0.5 - half.y * (1.0 - WHOLE_TOP * 2.0))
	var basis := screen.global_transform.basis.orthonormalized()
	var centre := screen.to_global(Vector3(local.x, local.y, 0.0))
	return Transform3D(basis, centre + basis.z * d)


## {focus_exit} at a console: first back out of a zoom (true), then leave (false).
func back_out() -> bool:
	if zoom_surface != null:
		unzoom()
		return true
	return false


## The footer's zoom line for a console with readable surfaces.
## `pans`: leaning in shows only part of the surface (a click near the edge looks there); `screen`:
## a CRT with buttons on it (a press off them leans in) rather than paper.
func zoom_hint(pans: bool = true, screen: bool = false) -> String:
	if zoom_surface == null:
		return tr("ui.zoom_in_screen" if screen else "ui.zoom_in")
	return InputHints.format(tr("ui.zoom_out" if pans else "ui.zoom_out_feed"))


## Screens whose print leans in on a press that no button took (ScreenSurface -> its smallest font,
## px): the CRTs at the tape deck, the power and field panels and the radio read 13–15 px from their
## focus views. The whole tube fits the frame leaned in, so any such press leans in, and back.
var _reading_zoom: Dictionary = {}


func add_reading_zoom(screen: ScreenSurface, font_px: float) -> void:
	_reading_zoom[screen] = font_px


## A left press landed on `screen` at `pixel` (after its viewport had it): off its buttons, it leans
## in on a reading screen, or back out.
func screen_pressed(screen: ScreenSurface, pixel: Vector2) -> void:
	if not _reading_zoom.has(screen):
		return
	if interactive(screen.viewport.gui_get_hovered_control()):
		return
	if zoom_surface != null and zoom_surface != screen:
		zoom_to(screen, Vector2(screen.resolution) * 0.5, float(_reading_zoom[screen]), true)
	else:
		toggle_zoom(screen, Vector2(screen.resolution) * 0.5, float(_reading_zoom[screen]), true)


## Whether a control (or one it sits in) takes presses itself: a button, a slider or scroll bar, a
## text field, a list, a text with links in it.
static func interactive(control: Control) -> bool:
	var c: Node = control
	while c is Control:
		if c is BaseButton or c is Range or c is LineEdit or c is TextEdit or c is ItemList or c is Tree:
			return true
		if c is RichTextLabel and not c.get_signal_connection_list("meta_clicked").is_empty():
			return true   # (a plain text, scrolling or not, takes the wheel, not the press)
		c = c.get_parent()
	return false


## A line of this console's own controls, shown beside "leave" at the foot of the screen while in
## focus ("" for none). The robot's keys were nowhere on screen (playtest 03).
func controls_hint() -> String:
	return zoom_hint(false, true) if not _reading_zoom.is_empty() else ""
