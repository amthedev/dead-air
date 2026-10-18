extends Node
## TEMP (operator finishing pass): runs one case in the real station and saves, every 0.1 s, the
## player's own view and an outside view (SubViewport, others_mask), plus numbers per frame.
##   $GODOT --path . res://dev/_tmp_op.tscn -- --case=torch --out=<dir>
## Headless (--headless) only the numbers are written.

var _case := "torch"
var _out := "dev/out/op"
var _station: Station
var _t: float = 0.0
var _steps: Array = []
var _length: float = 3.0
var _shots: Array[float] = []
var _ext: SubViewport
var _ext_cam: Camera3D
var _ext_at := Vector3.ZERO
var _ext_look := Vector3.ZERO
var _ext_fov := 40.0
var _rows: PackedStringArray = []
var _headless := false
var _console: Console


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--case="):
			_case = arg.trim_prefix("--case=")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_headless = DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(_out)
	Sim.new_game("m01")
	_station = load("res://scenes/station/station.tscn").instantiate()
	add_child(_station)
	if not _headless:
		get_window().size = Vector2i(1280, 720)
		_ext = SubViewport.new()
		_ext.size = Vector2i(1280, 720)
		_ext.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_ext)
		_ext_cam = Camera3D.new()
		_ext_cam.cull_mask = PlayerBody.others_mask()
		_ext.add_child(_ext_cam)
		_ext_cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	_setup()


func _at(t: float, f: Callable) -> void:
	_steps.append([t, f])


func _every(a: float, b: float, step: float) -> void:
	var t := a
	while t <= b + 0.0001:
		_shots.append(t)
		t += step


func _place(pos: Vector3, yaw_deg: float, pitch_deg: float = 0.0) -> void:
	var p := _station.player
	p.global_position = pos
	p.rotation_degrees.y = yaw_deg
	p._pitch = deg_to_rad(pitch_deg)
	p.head.rotation.x = p._pitch


## The outside camera relative to the player: `off` in the player's space (x right, z back).
func _ext_rel(off: Vector3, look_off: Vector3, fov: float) -> void:
	_ext_at = off
	_ext_look = look_off
	_ext_fov = fov


func _setup() -> void:
	var p := _station.player
	match _case:
		"torch":   # standing in the corridor, switch on, hold, switch off
			_length = 4.2
			_place(Vector3(0.0, 0.05, -4.6), 0.0, -5.0)
			_ext_rel(Vector3(1.3, 1.5, -0.9), Vector3(0.15, 1.3, -0.25), 40.0)
			_at(0.5, func() -> void: p.light_on = true)
			_at(2.6, func() -> void: p.light_on = false)
			_every(0.4, 1.5, 0.1)
			_every(2.0, 2.0, 0.1)
			_every(2.6, 3.6, 0.1)
		"torch_side":   # the hold from the side and from behind
			_length = 2.6
			_place(Vector3(0.0, 0.05, -4.6), 0.0, 0.0)
			_ext_rel(Vector3(1.6, 1.45, -0.25), Vector3(0.1, 1.35, -0.25), 35.0)
			_at(0.3, func() -> void: p.light_on = true)
			_every(2.0, 2.0, 0.1)
			_at(2.1, func() -> void: _ext_rel(Vector3(0.7, 1.75, 1.2), Vector3(0.15, 1.35, -0.3), 40.0))
			_every(2.4, 2.4, 0.1)
		"idle":   # standing still: front and side, 6 s
			_length = 7.0
			_place(Vector3(0.0, 0.05, -4.6), 0.0, 0.0)
			_ext_rel(Vector3(0.0, 1.1, -2.6), Vector3(0.0, 1.0, 0.0), 40.0)
			_every(1.0, 7.0, 1.0)
		"idle_side":
			_length = 7.0
			_place(Vector3(0.0, 0.05, -4.6), 0.0, 0.0)
			_ext_rel(Vector3(2.6, 1.1, 0.0), Vector3(0.0, 1.0, 0.0), 40.0)
			_every(1.0, 7.0, 1.5)
		"walkwall":   # torch on, walking up to the corridor's end wall
			_length = 5.0
			_place(Vector3(-11.0, 0.05, 0.2), 90.0, -5.0)
			_ext_rel(Vector3(1.2, 1.6, 0.6), Vector3(0.1, 1.3, -0.5), 45.0)
			p.light_on = true
			_at(1.5, func() -> void: Input.action_press("move_forward"))
			_every(1.4, 5.0, 0.2)
		"turn":   # torch on, turning quickly on the spot
			_length = 3.0
			_place(Vector3(0.0, 0.05, -4.6), 0.0, -5.0)
			_ext_rel(Vector3(0.0, 2.2, 1.6), Vector3(0.0, 1.3, -0.3), 45.0)
			p.light_on = true
			_at(1.2, func() -> void: set_meta("turn", 3.0))
			_at(2.0, func() -> void: set_meta("turn", 0.0))
			_every(1.1, 2.6, 0.1)
		"power", "radio", "robot", "cameras":
			_length = 4.0
			_console = _station.consoles[_case]
			_at(0.2, func() -> void: p.enter_focus(_console))
			_every(1.0, 3.8, 0.1)
			if _case == "power":
				_at(1.2, func() -> void: Sim.intent({"type": "power.switch", "load": Sim.sim.power.ids()[1], "on": not Sim.sim.power.is_switched(Sim.sim.power.ids()[1])}))
				_at(2.6, func() -> void: Sim.intent({"type": "power.switch", "load": Sim.sim.power.ids()[1], "on": not Sim.sim.power.is_switched(Sim.sim.power.ids()[1])}))
			elif _case == "radio":
				_at(1.2, func() -> void: (_console as RadioConsole).tune_by(0.05))
				_at(2.6, func() -> void: (_console as RadioConsole).tune_by(-0.05))
			elif _case == "cameras":
				_at(1.2, func() -> void: (_console as CameraBank)._toggle_zoom(1))
	_shots.sort()


func _process(delta: float) -> void:
	_t += delta
	while not _steps.is_empty() and _t >= float(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	var p := _station.player
	if has_meta("turn") and float(get_meta("turn")) != 0.0:
		p._look(float(get_meta("turn")) * delta, 0.0)
	if _ext_cam:
		var xf := p.global_transform
		var flat := Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin)
		_ext_cam.global_position = flat * _ext_at
		_ext_cam.fov = _ext_fov
		_ext_cam.look_at(flat * _ext_look, Vector3.UP)
	_measure()
	if not _shots.is_empty() and _t >= _shots[0]:
		var at := _shots.pop_front() as float
		if not _headless:
			await RenderingServer.frame_post_draw
			var tag := "%s_%04d" % [_case, int(round(at * 100.0))]
			var img := get_viewport().get_texture().get_image()
			img.resize(1280, int(1280.0 * img.get_height() / img.get_width()))
			img.save_png("%s/%s_fp.png" % [_out, tag])
			_ext.get_texture().get_image().save_png("%s/%s_ext.png" % [_out, tag])
	if _t >= _length:
		var f := FileAccess.open("%s/%s.csv" % [_out, _case], FileAccess.WRITE)
		f.store_string("\n".join(_rows))
		get_tree().quit()


func _measure() -> void:
	var p := _station.player
	var b := p.body
	var sk := b._skeleton
	var hips := sk.get_bone_global_pose(sk.find_bone("Hips"))
	var hips_w := sk.global_transform * hips
	var fwd := -p.global_transform.basis.z
	var hfwd := hips_w.basis.z   # the model faces its own +Z
	hfwd.y = 0.0
	var yaw := rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(hfwd.x, hfwd.z)))
	var head := b.head_position()
	var local_head := p.global_transform.affine_inverse() * head
	var lens := b.lens()
	var cam := p.camera.global_transform
	var aim := rad_to_deg((-lens.basis.z).angle_to(-cam.basis.z))
	var lens_local := cam.affine_inverse() * lens.origin
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	var hand_local := cam.affine_inverse() * hand
	var shoulder_r := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightArm")).origin
	var shoulder_l := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftArm")).origin
	var sh := shoulder_r - shoulder_l
	var sh_yaw := rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(-sh.z, sh.x)))
	var shc := cam.affine_inverse() * shoulder_r
	var fist := cam.affine_inverse() * b._lamps[0].get_parent().global_position
	var elbow := cam.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightForeArm")).origin)
	var row := "%.2f,hips_yaw=%.1f,sh_yaw=%.1f,head=%.3f/%.3f/%.3f,hold=%.2f,aim_err=%.1f,lens=%.3f/%.3f/%.3f,hand=%.3f/%.3f/%.3f,beam=%s,sh=%.3f/%.3f/%.3f,fist=%.3f/%.3f/%.3f,elbow=%.3f/%.3f/%.3f" % [
		_t, yaw, sh_yaw, local_head.x, local_head.y, local_head.z, b._hold, aim, lens_local.x, lens_local.y, lens_local.z,
		hand_local.x, hand_local.y, hand_local.z, str(p.flashlight.visible), shc.x, shc.y, shc.z, fist.x, fist.y, fist.z, elbow.x, elbow.y, elbow.z]
	if _console:
		row += ",arms=%s" % str(p.arms.visible)
		for i in 2:
			var bone := p.arms._skeleton.find_bone(["LeftHand", "RightHand"][i])
			var w := p.arms._skeleton.global_transform * p.arms._skeleton.get_bone_global_pose(bone).origin
			row += ",wrist%d=%.3f/%.3f/%.3f" % [i, w.x, w.y, w.z]
		var want := _console.hand_targets(p.camera.global_transform)
		for k in ["left", "right"]:
			if want.get(k) != null:
				row += ",%s=%.3f/%.3f/%.3f" % [k, want[k].x, want[k].y, want[k].z]
	_rows.append(row)
