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
##   --probe=dev/out/bench/name.csv   every frame: the fixtures (wheel, hasps, cover, shutter, fuse), the
##       grip, the jaws' angles and how each jaw meets what it works: the exact gap (mm, negative: into
##       it) to the handwheel rim's tube and to the shutter's handle bar, and in/near what is round the
##       grip (the jaws' collision pieces: "in" into it, "near" within 4 mm); the robot's sounds with
##       their time go to name_sounds.txt. The robot's sounds play from it, as the console's speaker
##       plays them (its motors too).
##   --act=<action>[+<action>...]   from 1.5 s, one after the other (each waits for the last to finish):
##       reach:x,y,z[,tool] (robot space)  stow  drive:seconds (negative: back)  spin:seconds (positive:
##       right)  wait:seconds  home (backs up its own trail, as the console's R)
##       valve  junction  port  fuse (Sala K's, --mission=m02)  (as the robot console's E works them:
##           TunnelSet.work drives up and the arm does it; the Simulation is told when it takes effect)
##       work:<target>  any robot target, as E works it (sala_k_rack, lab_tape, k_cells ...)
##       place  (a repeater beside the right track; needs --mission=m04 in the K gallery)
##       pick  (takes back the repeater beside it, as the console's G does: place+pick)
## The bench is meant to grow: add an action to ACTIONS and a func _act_<name>(arg: String).

const ACTIONS := ["reach", "stow", "drive", "spin", "wait", "home", "valve", "junction", "port", "fuse", "work", "place", "pick"]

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
var _probe: FileAccess
var _sounds: FileAccess
var _rim := {}                    # the handwheel's rim tube, fitted in its joint's own space
var _motor: AudioStreamPlayer3D
var _faces := {}                  # mesh instance -> its triangles' corners (the jaws, for the probe)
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
	# macOS stops drawing a covered window (or one on another desktop): the Movie Maker would record
	# nothing. On top, and brought to the front.
	get_window().always_on_top = true
	DisplayServer.window_move_to_foreground()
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
	if args.has("probe"):
		_start_probe(str(args["probe"]))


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
	if _probe:
		_probe_frame()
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


## As the robot console's E: TunnelSet.work drives the robot up and the arm does the work; the
## Simulation is told the moment it takes effect (`done`), as the console tells it, and a mission
## without that target gets the fixture's fact set directly.
func _act_valve(_arg: String) -> void:
	_work("valve_v3", func() -> void: Sim.sim.world.set_fact("tunel.valvula_v3", "aberta"))


func _act_junction(_arg: String) -> void:
	_work("junction_vs_n1", func() -> void: Sim.sim.world.set_flag("robot.junction", true))


func _act_port(_arg: String) -> void:
	_work("inspection_port", func() -> void: Sim.sim.world.set_flag("robot.inspection", true))


func _act_fuse(arg: String) -> void:   # fuse (K's, marked B), fuse:a or fuse:k (a station one: again puts it back)
	if arg == "":
		_work("sala_k_fuse", func() -> void: Sim.sim.world.set_flag("k.cut", true))
		return
	var target := "sala_k_fuse_" + arg
	_work(target, func() -> void:
		var flag := "fuse.out." + target
		Sim.sim.world.set_flag(flag, not Sim.sim.world.is_flag(flag)))


func _act_work(arg: String) -> void:
	_work(arg, Callable())


func _work(target: String, otherwise: Callable) -> void:
	tunnel.work(robot, target, func() -> void:
		print("bench %.2f s: %s takes effect" % [_clock, target])
		if not Sim.intent({"type": "robot.interact", "target": target}).get("ok", false) and otherwise.is_valid():
			otherwise.call())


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


# ---------------------------------------------------------------- the probe (--probe)

func _start_probe(path: String) -> void:
	process_priority = 10   # after the robot and its tunnel: what this frame shows
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	_probe = FileAccess.open(path, FileAccess.WRITE)
	_probe.store_line("t,rx,rz,heading,step,wheel,latch_top,latch_bottom,cover,shutter,fuse,gx,gy,gz,jaw_a,jaw_b,jaw_c,"
		+ "rim_a,rim_b,rim_c,bar_a,bar_b,bar_c,touch_a,touch_b,touch_c,strain,motor")
	_sounds = FileAccess.open(path.get_basename() + "_sounds.txt", FileAccess.WRITE)
	# The robot's sounds through a speaker of the bench's own (as the console's): logged, and played.
	robot.noise.connect(func(sound: String, volume_db: float, pitch: float) -> void:
		_sounds.store_line("%.3f %s %.1f dB pitch %.2f" % [_clock, sound, volume_db, pitch])
		_sounds.flush()
		AudioDirector.play_at(sound, robot.global_position + Vector3(0, 0.5, 0), self, volume_db, pitch))
	_motor = AudioStreamPlayer3D.new()
	_motor.stream = AudioDirector.stream("motor")
	_motor.bus = "SFX"
	robot.add_child(_motor)
	_motor.position = Vector3(0, 0.5, 0)
	if tunnel.handwheel:
		_rim = _fit_rim(tunnel.handwheel)


## The rim's tube in the handwheel joint's own space: the circle through its middle (fitted, it sits a
## few mm off the pivot), its radius and how far along the axis it stands, and the tube's radius.
func _fit_rim(pivot: Node3D) -> Dictionary:
	var to_local := pivot.global_transform.affine_inverse()
	var axis := (pivot.global_basis.inverse() * tunnel.wheel_axis()).normalized()
	var u := (Vector3.UP - axis * Vector3.UP.dot(axis)).normalized()
	if u.length() < 0.5:
		u = Vector3.RIGHT
	var w := axis.cross(u)
	var pts := PackedVector3Array()
	for mi in pivot.find_children("*", "MeshInstance3D", true, false):
		var xf := to_local * (mi as MeshInstance3D).global_transform
		for v in (mi as MeshInstance3D).mesh.get_faces():
			pts.append(xf * v)
	var rmax := 0.0
	for p in pts:
		rmax = maxf(rmax, (p - axis * p.dot(axis)).length())
	var bins := {}
	for p in pts:
		var pl := p - axis * p.dot(axis)
		if pl.length() < rmax - 0.035:
			continue
		var b := int(floor((rad_to_deg(atan2(pl.dot(w), pl.dot(u))) + 180.0) / 10.0))
		if not bins.has(b):
			bins[b] = [INF, -INF, INF, -INF]
		var e: Array = bins[b]
		e[0] = minf(e[0], pl.length())
		e[1] = maxf(e[1], pl.length())
		e[2] = minf(e[2], p.dot(axis))
		e[3] = maxf(e[3], p.dot(axis))
	var widths: Array = []
	for b in bins:
		widths.append(float(bins[b][1]) - float(bins[b][0]))
	widths.sort()
	var usual: float = widths[widths.size() / 2]
	# Kasa fit of the tube's middle (bins at a spoke's foot left out: wider there).
	var sxx := 0.0; var sxy := 0.0; var syy := 0.0; var sx := 0.0; var sy := 0.0; var n := 0.0
	var sxz := 0.0; var syz := 0.0; var sz := 0.0
	var depth := 0.0
	var half := 0.0
	for b in bins:
		var e: Array = bins[b]
		if float(e[1]) - float(e[0]) > usual * 1.25:
			continue
		var ang := deg_to_rad(b * 10.0 - 175.0)
		var r := (float(e[0]) + float(e[1])) * 0.5
		var x := r * cos(ang)
		var y := r * sin(ang)
		var z := x * x + y * y
		sxx += x * x; sxy += x * y; syy += y * y; sx += x; sy += y; n += 1.0
		sxz += x * z; syz += y * z; sz += z
		depth += (float(e[2]) + float(e[3])) * 0.5
		half += (float(e[1]) - float(e[0])) * 0.25 + (float(e[3]) - float(e[2])) * 0.25
	var m := Basis(Vector3(sxx, sxy, sx), Vector3(sxy, syy, sy), Vector3(sx, sy, n))   # (columns: symmetric)
	var sol := m.inverse() * Vector3(-sxz, -syz, -sz)
	var c := Vector2(-sol.x * 0.5, -sol.y * 0.5)
	var radius := sqrt(c.length_squared() - sol.z)
	var fit := {"axis": axis, "u": u, "w": w, "c": u * c.x + w * c.y + axis * depth / n, "r": radius, "tube": half / n}
	print("bench: rim fitted: radius %.4f m, tube %.4f m, off the pivot by %.1f mm" % [radius, half / n, c.length() * 1000.0])
	return fit


## The gap (metres; negative: in it) from `p` (world) to the rim's tube.
func _rim_gap(p: Vector3) -> float:
	var v := tunnel.handwheel.global_transform.affine_inverse() * p - (_rim["c"] as Vector3)
	var axis: Vector3 = _rim["axis"]
	var a := v.dot(axis)
	var pl := (v - axis * a).length()
	return Vector2(pl - float(_rim["r"]), a).length() - float(_rim["tube"])


## The gap (metres; negative: in it) from `p` (world) to the shutter's handle bar.
func _bar_gap(p: Vector3) -> float:
	var v := tunnel.port_shutter.global_transform.affine_inverse() * p - TunnelSet.HANDLE
	if absf(v.x) > 0.12:
		return INF
	return Vector2(v.y, v.z).length() - TunnelSet.HANDLE_R


func _probe_frame() -> void:
	var grip: Vector3 = robot.to_global(robot._fk(robot._q)[3])
	var jaws: Array = []
	var rim: Array = []
	var bar: Array = []
	var touch: Array = []
	var near: Array = robot._meshes_near(grip, 0.25)
	var q: Array = robot._pose_now()
	for i in 3:
		var pivot: Node3D = robot._arm_joints[3 + i]
		var r := INF
		var b := INF
		for mi in pivot.find_children("*", "MeshInstance3D", true, false):
			var xf := (mi as MeshInstance3D).global_transform
			if not _faces.has(mi):
				_faces[mi] = (mi as MeshInstance3D).mesh.get_faces()
			for v: Vector3 in _faces[mi]:
				var p := xf * v
				if p.distance_to(grip) > 0.2:
					continue
				if not _rim.is_empty():
					r = minf(r, _rim_gap(p))
				b = minf(b, _bar_gap(p))
		jaws.append("%.1f" % robot._q[4 + i])
		rim.append("%.1f" % (r * 1000.0) if is_finite(r) else "")
		bar.append("%.1f" % (b * 1000.0) if is_finite(b) else "")
		var state := ""
		if robot._touches(i, robot._jaw_xf(q, i), near):
			state = "in"
			for m in near:   # (what it is in)
				if robot._touches(i, robot._jaw_xf(q, i), [m]):
					state += ":" + str((m as Node).name)
			var p: Array = q.duplicate()   # and how deep: the mm its fingertip opens until it is out
			var deg := 0.0
			while deg < 30.0 and robot._touches(i, robot._jaw_xf(p, i), near):
				deg += 0.25
				p[4 + i] = float(q[4 + i]) - deg
			state += ":%.1fmm" % (deg_to_rad(deg) * float(robot._jaw_lever[i]) * 1000.0)
		elif robot._touches(i, robot._jaw_xf(q, i), near, {}, true):
			state = "near"
		touch.append(state)
	var at := tunnel.to_local(robot.global_position)
	var step := ""
	for k in ["strain", "grip", "release", "retreat", "hold", "path", "at", "pose", "call", "wait"]:
		if robot._step.has(k):
			step = k
			break
	if step == "" and not robot._approach.is_empty():
		step = "drive"
	_probe.store_line("%.3f,%.3f,%.3f,%.2f,%s,%.2f,%.2f,%.2f,%.2f,%.4f,%s,%.4f,%.4f,%.4f,%s,%s,%s,%s,%.2f,%.2f" % [_clock, at.x, at.z,
		robot.rotation_degrees.y, step, tunnel.wheel_angle, tunnel.latch_angles[0], tunnel.latch_angles[1], tunnel.cover_angle,
		tunnel.shutter_lift, "%.4f/%.4f/%.4f" % [tunnel.fuse_outs["fuse_a"], tunnel.fuse_outs["fuse_k"], tunnel.fuse_outs["fuse"]], grip.x, grip.y, grip.z, ",".join(jaws), ",".join(rim), ",".join(bar), ",".join(touch),
		robot._strain, robot.motor_level])
	var level: float = robot.motor_level
	if level > 0.02:
		_motor.volume_db = linear_to_db(level) - 14.0
		_motor.pitch_scale = 0.8 + 0.8 * level
		if not _motor.playing:
			_motor.play()
	elif _motor.playing:
		_motor.stop()
