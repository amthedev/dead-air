class_name Player
extends CharacterBody3D
## First-person operator: walk, look, flashlight, use interactables, and focus mode on consoles
## (camera glides to the console, a pointer appears; on a controller the left stick moves it).

signal focus_changed(console: Console)

const WALK_SPEED := 1.8   # a brisk walk (the walk clip runs at 2.6× its own pace, feet planted)
const SPRINT_SPEED := 3.6
const ACCEL := 10.0
const DECEL := 7.0   # 1/s: letting go, he slows to a stop over a few steps
const GRAVITY := 9.8
const LOOK_DOWN := 0.72   # sine of the look down past which the light is lowered to his side (~46°)
const EYE_HEIGHT := 1.62
const EYE_CLEAR := 0.2   # the eyes come no closer than this to a wall (they ride ahead of the body)
const REACH := 2.3
const FOCUS_TIME := 0.45
const CURSOR_SPEED := 900.0
const ROOM_FREE := 0.6       # how far ahead (and to the right) the arm's room is measured
const ROOM_LOOKAHEAD := 0.15  # seconds of a turn the arm's room is also measured at, ahead of it
const BOUNCE_FADE := 0.1      # seconds for the thrown-back light to move over to another surface
const BODY_AWAY := 0.15       # at a console, the body steps aside once the hand is down out of view
const BOUNCE_ENERGY := 0.35   # the flashlight's light thrown back off a wall right in front of it
const BOUNCE_RANGE := 1.3
const BOUNCE_OFF := 0.3       # how far off the surface it comes from (a wash, not a second spot)
const BOUNCE_NEAR := 0.15     # full while the wall is this close to the lens, none from BOUNCE_REACH
const BOUNCE_REACH := 0.6
## The beam held up (energy, cone, edge) and at a console, where the hand lowers it to the chest and
## it washes the desk wide and dim (13/10 playtest: aimed straight at the board it burnt out the
## paper and the cards, and the camera bank's frame).
const BEAM := Vector3(2.2, 26.0, 1.6)
const BEAM_AT_CONSOLE := Vector3(0.5, 50.0, 0.9)

var head: Node3D
var body: PlayerBody
var arms: ConsoleArms
var camera: Camera3D
var flashlight: SpotLight3D
var _eye_ball := SphereShape3D.new()   # (for the eyes' clearance from walls)
var _bounce_beam: bool = false
var _hand_fill: OmniLight3D   # the lit scene's light back on the hand and the flashlight (only them)
var _turn_rate: float = 0.0   # how fast the eyes turn (rad/s, + left)
var _yaw_last: float = 0.0
var _bounces: Array[OmniLight3D] = []   # the light thrown back: two, to cross over between surfaces
var _bounce_i: int = 0
var _lowered: float = 0.0  # 0 the beam from the hand … 1 lowered at a console
var _beam_from := Transform3D()   # where the beam was when the hand began to lower it
var _looking_down: bool = false   # the eyes at his feet: the light lowered to his side
var light_on: bool = false   # the flashlight switched on (its beam shows once it is in the hand)
var note_cb := func(_text: String) -> void: pass   # (the station's note line, set by it)
var console: Console = null           # focused console
## Hands on a job (the upkeep's: pouring, the filter): he stands where the job put him, his eyes on the
## work (Allan, 20/10: "não conseguir se mexer para nenhum lado, nem virar a câmera"), and reaches for
## nothing else until it is done.
var task_lock: bool = false
## Where his eyes sit back from the head while his hands work close to his face (the filter held up
## before it): his own space, eased in and out. Only the camera moves (Allan, 15/10: "ajuste só da
## câmera"); the body does what its clip does.
var task_eyes := Vector3.ZERO
var _task_eyes_now := Vector3.ZERO
const HAUL_SPEED := 0.7   # of the walk, with a full can of diesel hanging from the right fist
var haul_speed: float = HAUL_SPEED   # (an empty can weighs nothing: UpkeepRoom sets it)
var _hover: Interactable = null
var _pitch: float = 0.0
var _tween: Tween
var _hud: CanvasLayer
var _prompt: Label
var _leave_hint: Label
var _dot: ColorRect
var _feet: FootSteps   # footfalls read off the body's own walk (FootSteps)
var _bob: float = 0.0
var _look_grace: float = 0.3   # ignore the mouse jump when the window grabs the cursor


func _ready() -> void:
	add_to_group("player")
	InputHints.device_changed.connect(_on_device_changed)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	add_child(shape)
	body = PlayerBody.new()
	add_child(body)
	arms = ConsoleArms.new()
	arms.top_level = true
	add_child(arms)
	head = Node3D.new()
	head.position.y = EYE_HEIGHT
	add_child(head)
	camera = Camera3D.new()
	camera.fov = float(Settings.get_value("video/fov"))
	camera.near = 0.03
	camera.cull_mask = PlayerBody.first_person_mask()
	camera.current = true
	head.add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.95, 0.85)
	flashlight.light_energy = BEAM.x
	flashlight.spot_range = 9.0
	flashlight.spot_angle = BEAM.y
	flashlight.spot_angle_attenuation = BEAM.z
	flashlight.shadow_enabled = true
	flashlight.light_volumetric_fog_energy = 0.6
	flashlight.position = Vector3(0.18, -0.12, 0.0)
	flashlight.visible = false
	camera.add_child(flashlight)
	for i in 2:
		var bounce := OmniLight3D.new()
		bounce.light_color = Color(1.0, 0.92, 0.8)
		bounce.omni_range = BOUNCE_RANGE
		bounce.light_specular = 0.0   # a dull wash, no highlight of its own
		bounce.light_energy = 0.0
		bounce.light_cull_mask = PlayerBody.ALL_LAYERS & ~(1 << (PlayerBody.LAYER_THIRD_PERSON - 1))
		bounce.shadow_enabled = false
		bounce.light_volumetric_fog_energy = 0.0   # (its fog flickered a frame as it came on)
		bounce.visible = false
		bounce.top_level = true
		add_child(bounce)
		_bounces.append(bounce)
	# The hand and the flashlight in front of a beam that lights the room catch some of it back:
	# otherwise they were a black cut-out against the lit wall beyond (14/10 finishing audit).
	_hand_fill = OmniLight3D.new()
	_hand_fill.light_color = Color(1.0, 0.93, 0.82)
	_hand_fill.light_energy = 0.12
	_hand_fill.light_specular = 0.2
	_hand_fill.omni_range = 1.0
	_hand_fill.light_volumetric_fog_energy = 0.0
	_hand_fill.light_cull_mask = 1 << (PlayerBody.LAYER_FIRST_PERSON - 1)
	_hand_fill.position = Vector3(0.05, -0.05, -0.6)
	_hand_fill.visible = false
	camera.add_child(_hand_fill)
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Settings.changed.connect(func(key: String) -> void:
		if key == "video/fov":
			camera.fov = float(Settings.get_value("video/fov")))


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	add_child(_hud)
	_dot = ColorRect.new()
	_dot.color = Color(0.9, 0.92, 0.88, 0.55)
	_dot.size = Vector2(4, 4)
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.position -= Vector2(2, 2)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_dot)
	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-300, 26)
	_prompt.size = Vector2(600, 40)
	_prompt.add_theme_font_override("font", UiTheme.sans())
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.85))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_prompt)
	# At a console: a faint reminder of the way out (bottom centre), nothing else.
	_leave_hint = Label.new()
	_leave_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_leave_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_leave_hint.position = Vector2(-480, -46)
	_leave_hint.size = Vector2(960, 30)
	_leave_hint.add_theme_font_override("font", UiTheme.sans())
	_leave_hint.add_theme_font_size_override("font_size", 18)
	_leave_hint.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.45))
	_leave_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))   # it crosses the hands now (playtest 03)
	_leave_hint.add_theme_constant_override("outline_size", 6)
	_leave_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leave_hint.visible = false
	_hud.add_child(_leave_hint)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if console:
		_focus_unhandled(event)
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _look_grace <= 0.0 and not task_lock:   # (on a job his eyes stay on it: Allan, 20/10)
		var sens := float(Settings.get_value("controls/mouse_sensitivity"))
		_look(-event.relative.x * sens, -event.relative.y * sens)
	elif event.is_action_pressed("interact") and _hover and get_tree().get_nodes_in_group("held_tool").is_empty():   # (the extinguisher's trigger is not a hand on a lever)
		_hover.use(self)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("flashlight"):
		if (body.hauling or task_lock) and not light_on:   # (the flashlight lives in the right fist: the can is in it)
			note_cb.call(tr("torch.hands_can"))
		elif not get_tree().get_nodes_in_group("held_tool").is_empty() and not light_on:   # (body in one hand, nozzle in the other)
			note_cb.call(tr("torch.hands_full"))
		elif Sim.sim and (Sim.sim.mind.charging or Sim.sim.mind.flashlight_dead()) and not light_on:
			AudioDirector.play_sfx("click", -8.0, 0.8)   # (the switch, and nothing: in its charger, or flat)
			note_cb.call(tr("torch.charging") if Sim.sim.mind.charging else tr("torch.dead"))
		else:
			light_on = not light_on


func _input(event: InputEvent) -> void:
	# Pointer events in focus mode go to the screens before any GUI sees them.
	if console == null or get_tree().paused:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventPanGesture:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			return
		_forward_pointer(event)


func _focus_unhandled(event: InputEvent) -> void:
	if event.is_action_pressed("focus_exit"):
		if not console.back_out():   # leaning in on a paper: first back to the console's view
			exit_focus()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.is_action_pressed("interact") and not console.wants_movement_input():
		_virtual_click()
		get_viewport().set_input_as_handled()
		return
	if console.focus_input(event):
		get_viewport().set_input_as_handled()
		return
	# Holding "wait" at any console lets time run faster (the radio handles it itself).
	if event.is_action_pressed("wait_time"):
		Sim.fast_forward = true
		get_viewport().set_input_as_handled()
	elif event.is_action_released("wait_time"):
		Sim.fast_forward = false
		get_viewport().set_input_as_handled()


func _forward_pointer(event: InputEvent) -> void:
	var mouse_pos := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse_pos)
	var to := from + camera.project_ray_normal(mouse_pos) * 3.0
	var query := PhysicsRayQueryParameters3D.create(from, to, ScreenSurface.LAYER_SCREENS)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var area := hit["collider"] as Area3D
	if area and area.has_meta("screen"):
		var screen := area.get_meta("screen") as ScreenSurface
		screen.push_pointer(event, hit["position"])
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			arms.tap(hit["position"])
			if console:   # off its buttons, a reading screen leans in (Console.add_reading_zoom)
				console.screen_pressed(screen, screen.to_viewport_pos(hit["position"]))


func _virtual_click() -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = get_viewport().get_mouse_position()
		_forward_pointer(click)


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	_look_grace -= delta
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var input := Vector2.ZERO
	if console == null and not get_tree().paused:
		if not task_lock:
			input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down") if not task_lock else Vector2.ZERO
		if stick != Vector2.ZERO:
			var s := float(Settings.get_value("controls/stick_sensitivity")) * delta
			_look(-stick.x * s, -stick.y * s)
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") and not body.hauling else WALK_SPEED
	if body.hauling:
		speed = WALK_SPEED * haul_speed
	if Sim.sim:   # (foul air: heavy legs, no running)
		speed = lerpf(speed, WALK_SPEED * 0.55, Sim.sim.mind.air)
	var dir := (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var target := dir * speed
	var rate := ACCEL if input.length() > 0.1 else DECEL   # (he slows over half a second, not on the spot)
	velocity.x = lerpf(velocity.x, target.x, minf(1.0, rate * delta))
	velocity.z = lerpf(velocity.z, target.z, minf(1.0, rate * delta))
	move_and_slide()
	body.drive(global_transform.basis.inverse() * velocity, delta, input.length() > 0.1)
	_follow_head(delta)
	_hold_flashlight(delta)
	_footsteps(delta, input.length() > 0.1 and is_on_floor())
	if console == null:
		_update_hover()
	else:
		_move_virtual_cursor(delta)
		arms.follow(console, camera.global_transform, delta)


## The flashlight in the right hand: up first, then the click and the beam from its lens. At a
## console the hand lowers it to the chest and the beam washes the desk wide and dim; leaving, it
## stays on while the arm comes back up (14/10 finishing audit: it went out for 0.3 s, two clicks).
func _hold_flashlight(delta: float) -> void:
	var eye := camera.global_transform
	var space := get_world_3d().direct_space_state
	# How much room there is for the arm and the flashlight (walls, consoles): ahead, towards where
	# its head goes and where it will be a moment on in a turn (turning towards a wall, the hand
	# starts back before the flashlight gets there; a wall alongside does not count while still),
	# and to the right at the chest, where the forearm and the elbow go, out, a little ahead and
	# behind (a wall in front is not one alongside).
	var yaw_now := camera.global_rotation.y
	_turn_rate = lerpf(_turn_rate, angle_difference(_yaw_last, yaw_now) / maxf(delta, 0.001), minf(1.0, 12.0 * delta))
	_yaw_last = yaw_now
	var room := ROOM_FREE
	for yaw: float in [0.0, clampf(_turn_rate * ROOM_LOOKAHEAD, -0.6, 0.6)]:
		var toward := (eye.basis * (Basis(Vector3.UP, yaw) * Vector3(0.17, -0.17, -0.42))).normalized()
		var hit := _ray(space, eye.origin, eye.origin + toward * ROOM_FREE / toward.dot(-eye.basis.z))
		if not hit.is_empty():
			room = minf(room, (hit["position"] - eye.origin).dot(-eye.basis.z))
	var flat_right := Vector3(eye.basis.x.x, 0.0, eye.basis.x.z).normalized()
	var flat_fwd := Vector3(-eye.basis.z.x, 0.0, -eye.basis.z.z).normalized()
	var chest := eye.origin - Vector3.UP * 0.2
	var side := ROOM_FREE
	var soon := Basis(Vector3.UP, clampf(_turn_rate * ROOM_LOOKAHEAD, -0.6, 0.6))
	for turn: Basis in [Basis.IDENTITY, soon]:   # (now, and a moment on in a turn)
		var r: Vector3 = turn * flat_right
		var f: Vector3 = turn * flat_fwd
		for dir: Vector3 in [r, (r - f * 0.6).normalized(), (r + f * 0.35).normalized()]:
			var hit := _ray(space, chest, chest + dir * ROOM_FREE / dir.dot(r))
			if not hit.is_empty():
				side = minf(side, (hit["position"] - chest).dot(r))
	# Looking down at his feet he lowers the light to his side (the clip hanging it lens to the floor)
	# rather than hold it up where the eyes cannot see it (R3 review: up in front, its lens faced the
	# camera while the beam lit the floor from nowhere).
	var steep := eye.basis.z.y   # (the eyes' forward is -Z: looking down, +Z points up; R4: the sign was turned)
	_looking_down = steep > (LOOK_DOWN - 0.06 if _looking_down else LOOK_DOWN)
	body.hold_light(eye, camera.fov, room, side, (light_on or body.carrying) and console == null and not _looking_down, delta)   # (the extinguisher's horn is held up as the flashlight is)
	_lowered = move_toward(_lowered, 1.0 if console != null else 0.0, delta / FOCUS_TIME)
	var beam := light_on and (console != null or _lowered > 0.0 or body.light_ready() or body.holding())   # (on through a lowering or raising: it follows the lens; R5, looking at the feet blacked it out with two clicks)
	if beam != flashlight.visible:   # its switch, as the beam comes on or goes
		AudioDirector.play_sfx("click", -8.0)
	flashlight.visible = beam
	_hand_fill.visible = beam and console == null
	# From the lens while the hand holds it up; at a console it goes to the chest (clipped to the
	# vest's strap) as the hand comes down, and back to the lens as the hand comes up again (14/10
	# finishing audit: on the way out it stayed at the chest with the flashlight already in view).
	if body.holding():
		_beam_from = Transform3D(Basis.IDENTITY, eye.affine_inverse() * body.lens().origin)   # (from the lens, where the eyes look)
	var at_chest := 1.0 - smoothstep(0.0, 1.0, body._hold)   # (on from where it last was, once the body steps aside)
	var low := Transform3D(Basis.looking_at(Vector3(-0.15, 0.22, -0.75).normalized()), Vector3(0.15, -0.25, 0.0))
	if console == null and body.holding() and (_looking_down or body._hold > 0.0):
		low = eye.affine_inverse() * body.lens()   # (hanging, and all the way up again: out of its own lens; R6, it stayed on his feet 0.4 s)
	flashlight.transform = _beam_from.interpolate_with(low, at_chest) if light_on else low
	# Pressed flat against a wall the lens can still be past it: the light then starts this side.
	var wall := _ray(space, eye.origin, flashlight.global_position)
	if not wall.is_empty():
		var stop: Vector3 = wall["position"]
		flashlight.global_position = eye.origin + (stop - eye.origin) * maxf(1.0 - 0.03 / maxf(eye.origin.distance_to(stop), 0.03), 0.0)
	var k := minf(smoothstep(0.0, 1.0, _lowered), at_chest)
	var how := BEAM.lerp(BEAM_AT_CONSOLE, k)
	# The battery (PlayerMind): low, the beam dims and flickers; flat, it goes out.
	var cell: float = Sim.sim.mind.beam_strength(Time.get_ticks_msec() / 1000.0) if Sim.sim else 1.0
	if Sim.sim and light_on and Sim.sim.mind.flashlight_dead():
		light_on = false
		note_cb.call(tr("torch.dead"))
	flashlight.light_energy = how.x * cell
	flashlight.spot_angle = how.y
	flashlight.spot_angle_attenuation = how.z
	_throw_back(beam, 1.0 - k, delta)


## Face to a wall, the beam lights the wall round its spot too (13/10 playtest: the spot was off at
## the edge of the view and the rest black): a soft light off the surface the beam lands on, only
## while that is right in front of the lens; on the room and on the player's own hand and flashlight,
## not on the body others see. It comes and goes with the beam's click, and crosses over to another
## surface rather than sliding through a wall to get there. (14/10 finishing audits: further off it
## washed the beam's edge away; it lit the body from inside the head; sweeping off a door's edge it
## slid through the wall into the next room; restarting from nothing at a corner, the view dipped
## by half; it lagged the click by a quarter of a second.)
func _throw_back(beam: bool, share: float, delta: float) -> void:
	var energy := 0.0
	var at := Vector3.INF
	if beam:
		var from := flashlight.global_position
		var hit := _ray(get_world_3d().direct_space_state, from, from - flashlight.global_basis.z * BOUNCE_REACH)
		if not hit.is_empty():
			at = hit["position"] + (hit["normal"] as Vector3) * BOUNCE_OFF
			energy = BOUNCE_ENERGY * share * (1.0 - smoothstep(BOUNCE_NEAR, BOUNCE_REACH, from.distance_to(hit["position"])))
	var cur := _bounces[_bounce_i]
	var other := _bounces[1 - _bounce_i]
	var switched := beam != _bounce_beam
	_bounce_beam = beam
	if at != Vector3.INF:
		if cur.light_energy <= 0.0:
			cur.global_position = at
		elif cur.global_position.distance_to(at) > 0.12:   # another surface: cross over to it
			_bounce_i = 1 - _bounce_i
			other = cur
			cur = _bounces[_bounce_i]
			cur.light_energy = 0.0
			cur.global_position = at
		else:
			cur.global_position = cur.global_position.lerp(at, 1.0 - exp(-14.0 * delta))
	var step := BOUNCE_ENERGY / BOUNCE_FADE * delta
	cur.light_energy = energy if switched else move_toward(cur.light_energy, energy, step)
	other.light_energy = 0.0 if switched else move_toward(other.light_energy, 0.0, step)
	for light in _bounces:
		light.visible = light.light_energy > 0.0


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	return space.intersect_ray(q)


## The eyes ride on the body's head bone (the animation provides the natural bob), a little in
## front of it so looking down shows the chest, legs and feet instead of the inside of the neck.
## With "reduce effects" the bob is flattened to a steady height.
func _follow_head(delta: float) -> void:
	# Looking down, the head tips forward over the chest (as a real neck does), so the view clears
	# the collar and shows the legs and boots.
	var down := clampf(-head.rotation.x / 1.3, 0.0, 1.0)
	var eye := to_local(body.steady_head_position(delta)) + Vector3(0, 0.07 - 0.06 * down, -0.13 - 0.14 * down)
	if Settings.get_value("access/reduce_effects"):
		eye.y = EYE_HEIGHT
	# Walking into a wall the head leans on past the body's capsule: the eyes stop short of it
	# instead (14/10 playtest: 9 cm from a wall, and from trims standing proud of their collision);
	# where they are going is held back (no snap when turning in a corner), and where they are,
	# should they lag into one, by a little less.
	var wanted := Vector2(eye.x, eye.z).length()
	eye = _clear_of_walls(eye, EYE_CLEAR * (1.0 - 0.6 * down))   # (looking down, the eyes can lean out over the chest)
	# Looking down at a wall, the eyes cannot lean out over the chest: they stay up instead of
	# sinking into it (14/10 finishing audit: the view filled with the inside of the vest).
	eye.y += minf(wanted - Vector2(eye.x, eye.z).length(), 0.14 * down) * 0.8
	_task_eyes_now = _task_eyes_now.lerp(task_eyes, minf(1.0, 4.0 * delta))
	eye += _task_eyes_now
	head.position = _clear_of_walls(head.position.lerp(eye, minf(1.0, 18.0 * delta)), EYE_CLEAR * 0.5)


## `at` (this body's space) brought back towards its axis until a ball of `radius` round it clears
## what the body stops at.
func _clear_of_walls(at: Vector3, radius: float) -> Vector3:
	var axis := to_global(Vector3(0, at.y, 0))
	_eye_ball.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _eye_ball
	q.transform = Transform3D(Basis(), axis)
	q.motion = to_global(at) - axis
	q.collision_mask = collision_mask   # what the body itself stops at
	q.exclude = [get_rid()]
	var free := get_world_3d().direct_space_state.cast_motion(q)
	if free.is_empty() or free[0] >= 1.0:
		return at
	return Vector3(at.x * free[0], at.y, at.z * free[0])


## A step sounds when one of the body's feet lands (the walk, the run, a shuffle turning on the
## spot, the last foot coming down after stopping), not on a timer of its own.
func _footsteps(delta: float, _moving: bool) -> void:
	if _feet == null:
		var skeletons := body.find_children("*", "Skeleton3D", true, false)
		if skeletons.is_empty():
			return
		_feet = FootSteps.new(skeletons[0] as Skeleton3D)
	if console != null or not is_on_floor():
		_feet.reset()
		return
	if _feet.update(self, delta) != Vector3.INF:
		var running := Vector2(velocity.x, velocity.z).length() > 2.0
		AudioDirector.play_sfx("step", -6.0 if running else -8.0, randf_range(0.9, 1.1))   # (at -14 the room tone buried them)


## Steps him to `feet` facing `yaw` (and the eyes `pitch`) over `seconds`, the way a job puts him where
## his hands reach it (a console's glide, for the body). Returns the tween.
func step_to(feet: Vector3, yaw: float, pitch: float, seconds: float = 0.45) -> Tween:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_position", Vector3(feet.x, global_position.y, feet.z), seconds)
	tw.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, yaw), seconds)
	tw.tween_method(func(p: float) -> void:
		_pitch = p
		head.rotation.x = p, _pitch, pitch, seconds)
	return tw


func _look(yaw: float, pitch: float) -> void:
	if Settings.get_value("controls/invert_y"):
		pitch = -pitch
	rotate_y(yaw)
	_pitch = clampf(_pitch + pitch, deg_to_rad(-85), deg_to_rad(85))
	head.rotation.x = _pitch


func _update_hover() -> void:
	if task_lock or not get_tree().get_nodes_in_group("held_tool").is_empty():   # (hands full: no prompts)
		_hover = null
		_prompt.text = ""
		return
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * REACH
	var found := hover_along(get_world_3d().direct_space_state, from, to, [get_rid()])
	_hover = found
	_prompt.text = (InputHints.verb("interact") + "  " + found.prompt()) if found else ""


## What the crosshair finds on the line from `from` to `to`: the first interactable, unless a wall
## or a piece of furniture comes before it (null then, or when it is disabled).
static func hover_along(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Interactable:
	var query := PhysicsRayQueryParameters3D.create(from, to, Interactable.LAYER_INTERACT | 1)
	query.collide_with_areas = true
	var skip := exclude.duplicate()
	for i in 4:   # (a disabled one is looked through, not a wall: R2b/R3, Hellem's talk box hid the lever)
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not (hit["collider"] is Interactable):
			return null
		if (hit["collider"] as Interactable).enabled:
			return hit["collider"]
		skip.append((hit["collider"] as Interactable).get_rid())
	return null


func _move_virtual_cursor(delta: float) -> void:
	if console.wants_movement_input():
		return
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if stick.length() < 0.15:
		return
	var vp := get_viewport()
	var pos := vp.get_mouse_position() + stick * CURSOR_SPEED * delta
	pos = pos.clamp(Vector2.ZERO, vp.get_visible_rect().size)
	vp.warp_mouse(pos)


# ---------------------------------------------------------------- focus mode

func enter_focus(target: Console) -> void:
	if console:
		return
	console = target
	_hover = null
	_prompt.text = ""
	_dot.visible = false
	_write_leave_hint()
	_leave_hint.visible = true
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp_size := get_viewport().get_visible_rect().size
	get_viewport().warp_mouse(vp_size * 0.5)
	_glide(target.focus.global_transform)
	# The body steps aside once the hand is down out of view (14/10 finishing audit: the glove and
	# the flashlight vanished in one frame, the beam still coming from where they had been).
	get_tree().create_timer(BODY_AWAY).timeout.connect(func() -> void:
		if console == target:
			body.show_body(false))
	target.on_focus_entered()
	focus_changed.emit(target)
	Sim.intent({"type": "operator.focus", "console": str(target.name)})   # chapter 5: it says so first
	AudioDirector.play_sfx("step", -18.0, 0.85)   # a foot shifting as he steps up to it (there is no chair to creak)


## The footer at a console: its controls and the way out, in the keys or buttons of the device the
## player is using now (InputHints.device_changed writes it again).
func _on_device_changed(_gamepad: bool) -> void:
	_write_leave_hint()


## A console's controls changed (leaning in on a paper and back): the footer says so.
func refresh_controls_hint() -> void:
	_write_leave_hint()


func _write_leave_hint() -> void:
	if console == null:
		return
	var controls := console.controls_hint()
	if console.is_zoomed():   # {focus_exit} leans back first (the zoom line says so)
		_leave_hint.text = controls
		return
	_leave_hint.text = (controls + "   ·   " if controls != "" else "") + InputHints.format(tr("ui.leave_console"))


func exit_focus() -> void:
	if console == null:
		return
	var leaving := console
	console = null
	Sim.fast_forward = false
	_dot.visible = true
	_leave_hint.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_glide(head.global_transform, true)
	body.show_body(true)
	arms.release()
	leaving.on_focus_exited()
	focus_changed.emit(null)


## Moves the focused camera to another viewpoint on the same console (e.g. leaning in on a feed).
func refocus(target: Transform3D) -> void:
	if console:
		_glide(target)


func _glide(target: Transform3D, back_to_head: bool = false) -> void:
	if _tween:
		_tween.kill()
	var start := camera.global_transform
	camera.top_level = true
	camera.global_transform = start
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(camera, "global_transform", target, FOCUS_TIME)
	if back_to_head:
		_tween.tween_callback(func() -> void:
			camera.top_level = false
			camera.transform = Transform3D.IDENTITY)


## Save/load support.
func get_state() -> Dictionary:
	return {"position": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y, "pitch": _pitch}


func set_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var p: Array = state["position"]
	global_position = Vector3(p[0], p[1], p[2])
	rotation.y = float(state["yaw"])
	_pitch = float(state["pitch"])
	head.rotation.x = _pitch
