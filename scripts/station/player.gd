class_name Player
extends CharacterBody3D
## First-person operator: walk, look, flashlight, use interactables, and focus mode on consoles
## (camera glides to the console, a pointer appears; on a controller the left stick moves it).

signal focus_changed(console: Console)

const WALK_SPEED := 1.8   # a brisk walk (the walk clip runs at 2.6× its own pace, feet planted)
const SPRINT_SPEED := 3.6
const ACCEL := 10.0
const GRAVITY := 9.8
const EYE_HEIGHT := 1.62
const REACH := 2.3
const FOCUS_TIME := 0.45
const CURSOR_SPEED := 900.0

var head: Node3D
var body: PlayerBody
var arms: ConsoleArms
var camera: Camera3D
var flashlight: SpotLight3D
var light_on: bool = false   # the flashlight switched on (its beam shows once it is in the hand)
var console: Console = null           # focused console
var _hover: Interactable = null
var _pitch: float = 0.0
var _tween: Tween
var _hud: CanvasLayer
var _prompt: Label
var _leave_hint: Label
var _dot: ColorRect
var _step_timer: float = 0.0
var _feet: FootPlants
var _bob: float = 0.0
var _look_grace: float = 0.3   # ignore the mouse jump when the window grabs the cursor


func _ready() -> void:
	add_to_group("player")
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
	flashlight.light_energy = 2.2
	flashlight.spot_range = 9.0
	flashlight.spot_angle = 26.0
	flashlight.spot_angle_attenuation = 1.6
	flashlight.shadow_enabled = true
	flashlight.light_volumetric_fog_energy = 0.6
	flashlight.position = Vector3(0.18, -0.12, 0.0)
	flashlight.visible = false
	camera.add_child(flashlight)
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
	_leave_hint.position = Vector2(-200, -46)
	_leave_hint.size = Vector2(400, 30)
	_leave_hint.add_theme_font_override("font", UiTheme.sans())
	_leave_hint.add_theme_font_size_override("font_size", 18)
	_leave_hint.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.45))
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
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _look_grace <= 0.0:
		var sens := float(Settings.get_value("controls/mouse_sensitivity"))
		_look(-event.relative.x * sens, -event.relative.y * sens)
	elif event.is_action_pressed("interact") and _hover:
		_hover.use(self)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("flashlight"):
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
		(area.get_meta("screen") as ScreenSurface).push_pointer(event, hit["position"])
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			arms.tap(hit["position"])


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
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if stick != Vector2.ZERO:
			var s := float(Settings.get_value("controls/stick_sensitivity")) * delta
			_look(-stick.x * s, -stick.y * s)
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var dir := (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var target := dir * speed
	velocity.x = lerpf(velocity.x, target.x, ACCEL * delta)
	velocity.z = lerpf(velocity.z, target.z, ACCEL * delta)
	move_and_slide()
	body.drive(global_transform.basis.inverse() * velocity, delta)
	_follow_head(delta)
	_hold_flashlight(delta)
	_footsteps(delta, input.length() > 0.1 and is_on_floor())
	if console == null:
		_update_hover()
	else:
		_move_virtual_cursor(delta)
		arms.follow(console, camera.global_transform, delta)


## The flashlight in the right hand: up first, then the click and the beam from its lens. At a
## console (the body steps aside) the beam stays with the eyes.
func _hold_flashlight(delta: float) -> void:
	# How much room there is in front of the eyes for the arm and the flashlight (walls, consoles).
	# Measured towards where the flashlight's head goes (ahead, low and to the right).
	var eye := camera.global_transform
	var toward := (eye.basis * Vector3(0.17, -0.17, -0.42)).normalized()
	var q := PhysicsRayQueryParameters3D.create(eye.origin, eye.origin + toward * 0.7)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var room := 0.6
	if not hit.is_empty():
		room = eye.origin.distance_to(hit["position"]) * toward.dot(-eye.basis.z)
	body.hold_light(eye, camera.fov, room, light_on and console == null, delta)
	var beam := light_on and (console != null or body.light_ready())
	if beam != flashlight.visible:   # its switch, as the beam comes on or goes
		AudioDirector.play_sfx("click", -8.0)
	flashlight.visible = beam
	if console == null and body.light_ready():
		flashlight.global_transform = body.lens()
	else:
		flashlight.transform = Transform3D(Basis(), Vector3(0.18, -0.12, 0.0))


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
	head.position = head.position.lerp(eye, minf(1.0, 18.0 * delta))


## A step sounds when a foot of the body lands (FootPlants: in time with the walk or run clip, and
## the shuffle of turning on the spot), on what is under it (RoomAcoustics.surface_at).
func _footsteps(delta: float, moving: bool) -> void:
	if _feet == null and is_inside_tree():
		var skel := body.find_children("*", "Skeleton3D", true, false)
		if not skel.is_empty():
			_feet = FootPlants.new(skel[0] as Skeleton3D, self)
	if _feet != null and _feet.valid():
		var pace := Vector2(velocity.x, velocity.z).length()
		for foot in _feet.update(delta):
			if is_on_floor() and console == null:
				var volume := -20.0 if pace < 0.3 else (-10.0 if pace > WALK_SPEED * 1.2 else -14.0)
				var surface := RoomAcoustics.surface_at(_feet.foot_position(foot), get_tree())
				AudioDirector.play_sfx("step_" + surface, volume, randf_range(0.95, 1.05))
		return
	if not moving:
		_step_timer = 0.0
		return
	var sprinting := Input.is_action_pressed("sprint")
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.36 if sprinting else 0.52
		AudioDirector.play_sfx("step", -14.0, randf_range(0.9, 1.1))


func _look(yaw: float, pitch: float) -> void:
	if Settings.get_value("controls/invert_y"):
		pitch = -pitch
	rotate_y(yaw)
	_pitch = clampf(_pitch + pitch, deg_to_rad(-85), deg_to_rad(85))
	head.rotation.x = _pitch


func _update_hover() -> void:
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
	query.exclude = exclude
	var hit := space.intersect_ray(query)
	if not hit.is_empty() and hit["collider"] is Interactable and (hit["collider"] as Interactable).enabled:
		return hit["collider"]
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
	_leave_hint.text = InputHints.format(tr("ui.leave_console"))
	_leave_hint.visible = true
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp_size := get_viewport().get_visible_rect().size
	get_viewport().warp_mouse(vp_size * 0.5)
	_glide(target.focus.global_transform)
	body.show_body(false)
	target.on_focus_entered()
	focus_changed.emit(target)
	Sim.intent({"type": "operator.focus", "console": str(target.name)})   # chapter 5: it says so first
	AudioDirector.play_sfx("chair", -10.0)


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
