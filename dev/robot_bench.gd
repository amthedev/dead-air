extends Node3D
## Dev: the robot on its own in its tunnel world (no station), to record what the arm and the tracks
## do, whole and frame by frame (docs/ACABAMENTO.md). Record with the Movie Maker:
##   $GODOT --path . res://dev/robot_bench.tscn --write-movie dev/out/bench/x.avi --fixed-fps 30 \
##       --quit-after 300 -- --robot=0.2,-33.6,90,1 --cam=robot --act=valve
## Arguments (after --):
##   --size=640x480   the window's size, for --shot (a Movie Maker recording keeps the project's 1920x1080)
##   --mission=m01 (default)   --flag=a,b=v   world flags, as in dev/tunnel_view
##   --robot=x,z,yaw_deg[,light 0/1/2[,y]]   where it stands (tunnel space; light: off, lamp, infrared)
##   --cam=x,y,z --at=x,y,z [--rel] [--fov=70]   a free camera (--rel: both in the robot's space, riding with it)
##   --cam=robot [--crt=0]   its own camera, with the tunnel's environment and the feed's CRT look (the
##       console's CRT shader, its feed branch, with an AgX curve standing in for the station's tonemap;
##       --crt=0 the raw picture)
##   --fill=x,y,z[,energy[,range]]   a work light (robot space, rides with it) for close-ups; check in
##       the game's own light too (docs/ACABAMENTO.md §1.3)
##   --log   prints the clock, the robot's place and heading and the arm's step twice a second
##   --shot=dev/out/bench/name --shot-at=2,3.5   PNGs at those seconds (name_2.0.png ...), then quit
##   --pose=turret,shoulder,elbow,wrist   start with the arm in that pose (degrees), not stowed
##   --act=<action>[+<action>...]   from 1.5 s, one after the other (each waits for the last to finish):
##       reach:x,y,z[,tool] (robot space)  stow  drive:seconds (negative: back)  spin:seconds (positive:
##       right)  wait:seconds  home (backs up its own trail, as the console's R)
##       valve  junction  port  (as the robot console works them: drive up, then crank / pull)
##       place  (a repeater beside the right track; needs --mission=m04 in the K gallery)
##       pick  (takes back the repeater beside it, as the console's G does: place+pick)
## The bench is meant to grow: add an action to ACTIONS and a func _act_<name>(arg: String).

const ACTIONS := ["reach", "stow", "drive", "spin", "wait", "home", "valve", "junction", "port", "place", "pick"]

var args := {"mission": "m01", "robot": "0,-20,0,1"}
var tunnel: TunnelSet
var robot: RobotBody
var cam: Camera3D
var _cam_rel := false
var _cam_from := Vector3.ZERO
var _cam_at := Vector3.ZERO
var _robot_cam := false
var _crt: ShaderMaterial
var _clock: float = 0.0
var _stick := Vector2.ZERO        # drive, turn held by the drive/spin actions
var _stick_t: float = 0.0
var _wait_t: float = 0.0
var _shots: Array = []
## Shown on the feed's CRT as the console shows it (assets/shaders/crt_surface.gdshader, feed branch),
## over the whole window.
const CRT := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform bool night = false;
uniform vec3 feed_tint : source_color = vec3(0.86, 0.95, 0.9);
uniform vec3 night_tint : source_color = vec3(0.42, 1.0, 0.48);
uniform float brightness = 1.7;
uniform float curvature = 0.08;
uniform float exposure = 1.25;   // the station's AgX exposure (the screen is unshaded: tonemapped as it is)
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// AgX (Wrensch's fit), standing in for the station's tonemapper.
vec3 agx_curve(vec3 x) {
	vec3 x2 = x * x;
	vec3 x4 = x2 * x2;
	return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}
vec3 agx(vec3 v) {
	const mat3 m = mat3(vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
		vec3(0.0784335999999992, 0.878468636469772, 0.0784336), vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104));
	v = clamp(log2(max(m * v, vec3(1e-10))), -12.47393, 4.026069);
	return agx_curve((v + 12.47393) / 16.5);
}
void fragment() {
	vec2 c = SCREEN_UV * 2.0 - 1.0;
	c *= 1.0 + dot(c, c) * curvature;
	vec2 uv = c * 0.5 + 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec3 src = pow(texture(screen_tex, uv).rgb, vec3(2.2));   // as the console samples it: linear
	float n = hash(uv * 640.0 + fract(TIME * 13.0));
	float luma = dot(src, vec3(0.299, 0.587, 0.114));
	float lum = pow(clamp(luma * (night ? 5.0 : 2.2), 0.0, 1.0), night ? 0.65 : 0.8);
	vec3 col = (night ? night_tint : feed_tint) * lum + (n - 0.5) * (night ? 0.17 : 0.05);
	float scan = 0.74 + 0.26 * sin(uv.y * 240.0 * 3.14159);
	float hum = 1.0 - 0.06 * smoothstep(0.0, 0.08, abs(fract(uv.y * 0.6 - TIME * 0.11) - 0.5) - 0.42);
	vec2 d = uv - 0.5;
	float vignette = clamp(1.0 - dot(d, d) * 1.6, 0.0, 1.0);
	col = max(col * scan * hum * vignette * brightness * inside, vec3(0.0));
	COLOR = vec4(agx(col * exposure), 1.0);
}
"""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "true"
	# macOS stops drawing a covered window: the Movie Maker would repeat a frozen frame.
	get_window().always_on_top = true
	if args.has("size"):
		var wh := str(args["size"]).split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	Sim.new_game(args["mission"])
	for f in str(args.get("flag", "")).split(",", false):
		Sim.sim.world.set_flag(f.get_slice("=", 0), f.get_slice("=", 1) if f.contains("=") else true)
	tunnel = TunnelSet.new()
	add_child(tunnel)
	robot = tunnel.robot
	var v := str(args["robot"]).split_floats(",")
	robot.position = Vector3(v[0], v[4] if v.size() > 4 else 0.0, v[1])
	robot.rotation_degrees.y = v[2]
	robot.set_light("lamp" if v.size() < 4 or (v[3] > 0.5 and v[3] < 1.5) else ("ir" if v[3] > 1.5 else "off"))
	cam = Camera3D.new()
	cam.fov = float(args.get("fov", "70"))
	add_child(cam)
	cam.make_current()
	if str(args.get("cam", "")) == "robot":
		_robot_cam = true
		cam.near = robot.camera.near
		cam.fov = robot.camera.fov
		if str(args.get("crt", "1")) != "0":
			var layer := CanvasLayer.new()
			add_child(layer)
			var rect := ColorRect.new()
			rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_crt = ShaderMaterial.new()
			_crt.shader = Shader.new()
			_crt.shader.code = CRT
			rect.material = _crt
			layer.add_child(rect)
	else:
		var c := str(args.get("cam", "1.2,1.2,1.2")).split_floats(",")
		var t := str(args.get("at", "0,0.5,-0.3")).split_floats(",")
		_cam_from = Vector3(c[0], c[1], c[2])
		_cam_at = Vector3(t[0], t[1], t[2])
		_cam_rel = args.has("rel")
		if not _cam_rel:
			cam.position = _cam_from
			cam.look_at(_cam_at)
	_frame_camera()
	if args.has("fill"):
		var f := str(args["fill"]).split_floats(",")
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(f[0], f[1], f[2])
		lamp.light_energy = f[3] if f.size() > 3 else 1.0
		lamp.omni_range = f[4] if f.size() > 4 else 4.0
		lamp.shadow_enabled = true
		robot.add_child(lamp)
	if args.has("pose"):
		var q := str(args["pose"]).split_floats(",")
		for i in q.size():
			robot._q[i] = q[i]
			robot._t_prev[i] = q[i]
			robot._arm_target[i] = q[i]
		robot._apply_pose()
	if args.has("shot"):
		_shots = Array(str(args.get("shot-at", "1")).split_floats(","))
	if args.has("act"):
		get_tree().create_timer(1.5).timeout.connect(_play.bind(str(args["act"]).split("+", false)))


func _process(delta: float) -> void:
	_clock += delta
	_wait_t = maxf(0.0, _wait_t - delta)
	_frame_camera()
	if _crt:
		_crt.set_shader_parameter("night", robot.light_mode == "ir")
	if args.has("log") and fmod(_clock, 0.5) < delta:
		var at := tunnel.to_local(robot.global_position)
		print("bench %.2f s: robot (%.2f, %.2f) heading %.1f speed %.2f m/s turn %.2f rad/s, arm %s" % [_clock, at.x, at.z,
			robot.rotation_degrees.y, robot._speed, robot._yaw_rate, str(robot._step.keys())])
	if not _shots.is_empty() and _clock >= float(_shots[0]):
		var at := float(_shots.pop_front())
		_save_shot.call_deferred(at, _shots.is_empty())


func _save_shot(at: float, last: bool) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s_%.1f.png" % [args["shot"], at]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	get_viewport().get_texture().get_image().save_png(path)
	print("bench: saved ", path)
	if last:
		get_tree().quit()


func _physics_process(delta: float) -> void:
	if _stick_t > 0.0:
		_stick_t = maxf(0.0, _stick_t - delta)
		robot.command(_stick.x if _stick_t > 0.0 else 0.0, _stick.y if _stick_t > 0.0 else 0.0, 0.0)


func _frame_camera() -> void:
	if _robot_cam:
		cam.global_transform = robot.camera.global_transform
	elif _cam_rel:
		cam.global_position = robot.to_global(_cam_from)
		cam.look_at(robot.to_global(_cam_at))


## Runs the actions one after another: each waits until the robot has finished the last.
func _play(actions: PackedStringArray) -> void:
	for a in actions:
		var name := a.get_slice(":", 0)
		if not name in ACTIONS:
			push_error("robot_bench: no action %s" % name)
			continue
		print("bench %.2f s: %s" % [_clock, a])
		call("_act_" + name, a.get_slice(":", 1) if a.contains(":") else "")
		await get_tree().process_frame
		while _stick_t > 0.0 or _wait_t > 0.0 or robot.is_working() or robot.is_moving():
			await get_tree().process_frame
	print("bench %.2f s: done" % _clock)


func _act_reach(arg: String) -> void:
	var p := arg.split_floats(",")
	robot.reach_to(Vector3(p[0], p[1], p[2]), float(p[3]) if p.size() > 3 else 180.0)


func _act_stow(_arg: String) -> void:
	robot.stow()


func _act_home(_arg: String) -> void:
	robot.start_return()


func _act_wait(arg: String) -> void:
	_wait_t = float(arg)


## Holds the stick (drive, turn) for a while, as the console does every frame.
func _act_drive(arg: String) -> void:
	_stick = Vector2(signf(float(arg)) if float(arg) != 0.0 else 1.0, 0.0)
	_stick_t = absf(float(arg))


func _act_spin(arg: String) -> void:
	_stick = Vector2(0.0, signf(float(arg)) if float(arg) != 0.0 else 1.0)
	_stick_t = absf(float(arg))


## As RobotConsole._work: the robot drives up to the fixture, the jaws do the work, the head frames it.
func _act_valve(_arg: String) -> void:
	var t := tunnel
	_interact("valve_v3", func() -> void: Sim.sim.world.set_fact("tunel.valvula_v3", "aberta"))
	robot.aim = t.to_global(TunnelSet.VALVE)
	robot.approach(t.wheel_centre(), func() -> void:
		robot.crank(t.wheel_centre(), t.wheel_axis(), 0.15, 4, 120.0, func(deg: float) -> void: t.wheel_angle += deg))


func _act_junction(_arg: String) -> void:
	var t := tunnel
	_interact("junction_vs_n1", func() -> void: Sim.sim.world.set_flag("robot.junction", true))
	robot.aim = t.to_global(TunnelSet.JUNCTION)
	robot.approach(t.cover_latch(0.0), func() -> void:
		robot.pull(func(k: float) -> Vector3: return t.cover_latch(TunnelSet.COVER_OPEN * k),
			func(k: float) -> void: t.cover_angle = TunnelSet.COVER_OPEN * k, 1.3))


func _act_port(_arg: String) -> void:
	var t := tunnel
	_interact("inspection_port", func() -> void: Sim.sim.world.set_flag("robot.inspection", true))
	robot.aim = t.to_global(TunnelSet.PORT)
	robot.approach(t.shutter_handle(0.0), func() -> void:
		robot.pull(func(k: float) -> Vector3: return t.shutter_handle(TunnelSet.SHUTTER_PULLED * k),
			func(k: float) -> void: t.shutter_lift = TunnelSet.SHUTTER_PULLED * k, 0.9))


## The Simulation is told, as the console tells it (the fixtures move only once it knows); a mission
## without that target gets the fact set directly.
func _interact(target: String, otherwise: Callable) -> void:
	if not Sim.intent({"type": "robot.interact", "target": target}).get("ok", false):
		otherwise.call()


## As RobotConsole._repeater_action (drop): the Simulation takes a repeater, the arm sets it down.
func _act_place(_arg: String) -> void:
	var k := tunnel.line_k
	var local := tunnel.to_local(robot.global_position)
	Sim.intent({"type": "robot.at", "x": local.x, "z": local.z})
	if k:
		k.expect_drop()
	var result := Sim.intent({"type": "robot.drop_repeater"})
	if not result.get("ok", false):
		print("bench: the Simulation refused the drop (%s); the arm sets one down anyway" % result.get("reason", "?"))
	robot.place("repeater", func(at: Vector3) -> void:
		if k:
			k.dropped(at))


## As RobotConsole._repeater_action (pick): the Simulation gives the repeater back, the arm takes it.
func _act_pick(_arg: String) -> void:
	var k := tunnel.line_k
	var local := tunnel.to_local(robot.global_position)
	Sim.intent({"type": "robot.at", "x": local.x, "z": local.z})
	if k:
		k.expect_pick()
	var result := Sim.intent({"type": "robot.pick_repeater"})
	if not result.get("ok", false):
		print("bench: the Simulation refused the pick (%s); the arm takes it anyway" % result.get("reason", "?"))
	robot.pick("repeater", func() -> void:
		if k:
			k.picked())
