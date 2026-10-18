extends Node3D
## TEMP: the operator's body alone (no station), its first-person camera as Player places it, and an
## outside camera. Prints the arm's joints in the eyes' space; in a window saves both views.
##   $GODOT --path . res://dev/_tmp_bare.tscn -- --out=<dir> [--pitch=-5] [--room=0.6] [--ext=x,y,z,tx,ty,tz,fov]

var body: PlayerBody
var _cam: Camera3D
var _ext: SubViewport
var _ext_cam: Camera3D
var _t := 0.0
var _out := "dev/out/bare"
var _pitch := -5.0
var _room := 0.6
var _on_at := 0.3
var _off_at := 99.0
var _shots: Array[float] = [1.5]
var _ext_spec := PackedFloat64Array([0.9, 1.5, -1.0, 0.1, 1.3, -0.25, 40.0])
var _headless := false
var _wall: StaticBody3D
var _yaw_rate := 0.0
var _anim := ""
var _probe: Probe


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"out": _out = kv[1]
			"pitch": _pitch = float(kv[1])
			"room": _room = float(kv[1])
			"ext": _ext_spec = kv[1].split_floats(",")
			"shots":
				_shots.clear()
				for v in kv[1].split_floats(","):
					_shots.append(v)
			"on": _on_at = float(kv[1])
			"off": _off_at = float(kv[1])
			"yawrate": _yaw_rate = float(kv[1])
			"anim": _anim = kv[1]
			"search":
				for dy in [-1.0, 0.0, 1.0]:
					for dz in [0.0, 0.7, 1.4]:
						for c1 in [76.0, 84.0, 92.0]:
							for c2 in [40.0, 55.0, 70.0, 85.0]:
								for th in [10.0, 30.0, 50.0]:
									_search.append([dy, dz, c1, c2, th])
	_headless = DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(_out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.06)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.35, 0.38)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mi.mesh = plane
	add_child(floor_mi)
	var grid := StandardMaterial3D.new()
	grid.albedo_color = Color(0.45, 0.45, 0.42)
	floor_mi.material_override = grid
	body = PlayerBody.new()
	add_child(body)
	var sk2 := body._shadow_body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_probe = Probe.new()
	_probe.lamp = body._lamps[1]
	for m in body._shadow_body.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).skin:
			_probe.mi = m
	sk2.add_child(_probe)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.near = 0.03
	_cam.cull_mask = PlayerBody.first_person_mask()
	add_child(_cam)
	_cam.current = true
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


func _physics_process(delta: float) -> void:
	_t += delta
	body.rotation.y += _yaw_rate * delta
	body.drive(Vector3.ZERO, delta)
	if _anim != "":
		for ap in body._players:
			if ap.current_animation != _anim:
				ap.play(_anim)
		body._clip = _anim
	var down := clampf(-deg_to_rad(_pitch) / 1.3, 0.0, 1.0)
	var eye := body.to_local(body.steady_head_position(delta)) + Vector3(0, 0.07 - 0.06 * down, -0.13 - 0.14 * down)
	var basis := body.global_basis * Basis(Vector3.RIGHT, deg_to_rad(_pitch))
	_cam.global_transform = Transform3D(basis, body.to_global(eye))
	body.hold_light(_cam.global_transform, _cam.fov, _room, 0.6, _t >= _on_at and _t < _off_at, delta)
	if not _cand.is_empty():
		var g := PlayerBody.GLOVE.duplicate(true)
		g["curl"] = [_cand[2], _cand[3]]
		g["thumb_turn"] = [-100.0, _cand[4], 50.0]
		var glove: Array = body._gloves[1]
		HandRig.pose(glove[0], glove[1], "Right", g, 1.0, PlayerBody.CURL_REST, PlayerBody.THUMB_REST)
		var ax := HandRig.axes(glove[0], "Right")
		body._lamps[1].transform = Transform3D(_base_lamp.basis, _base_lamp.origin + (ax[0] as Vector3) * float(_cand[0]) + (ax[1] as Vector3) * float(_cand[1]))


var _busy := false
var _search: Array = []
var _cand: Array = []
var _base_lamp := Transform3D()
var _results: Array = []


func _process(_delta: float) -> void:
	if _busy:
		return
	if _ext_cam:
		var v := _ext_spec
		_ext_cam.global_position = body.global_transform * Vector3(v[0], v[1], v[2])
		_ext_cam.fov = v[6]
		_ext_cam.look_at(body.global_transform * Vector3(v[3], v[4], v[5]), Vector3.UP)
	if not _shots.is_empty() and _t >= _shots[0]:
		var at: float = _shots.pop_front()
		_busy = true
		await _report(at)
		_busy = false
		if not _headless:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(1280, int(1280.0 * img.get_height() / img.get_width()))
			img.save_png("%s/b_%03d_fp.png" % [_out, int(round(at * 100))])
			_ext.get_texture().get_image().save_png("%s/b_%03d_ext.png" % [_out, int(round(at * 100))])
	if _shots.is_empty() and not _search.is_empty() and not _busy:
		_busy = true
		_base_lamp = body._lamps[1].transform
		for c in _search:
			_cand = c
			await get_tree().physics_frame
			await get_tree().process_frame
			_probe.want = true
			await get_tree().process_frame
			await get_tree().process_frame
			_results.append([_score(_probe.result), str(c), _probe.result])
		_results.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for r in _results.slice(0, 6):
			print("best ", r[0], " ", r[1], " ", r[2])
		_search.clear()
		_busy = false
	if _shots.is_empty() and _search.is_empty() and not _busy:
		get_tree().quit()


func _score(res: String) -> float:
	var score := 0.0
	for part in res.split(" | "):
		if part.begins_with("RightFingers") or part.begins_with("RightThumb") or part.begins_with("RightHand"):
			var n := float(part.get_slice("n=", 1).get_slice(" ", 0))
			var on := float(part.get_slice("on=", 1).get_slice(" ", 0))
			var inside := float(part.get_slice("inside=", 1).get_slice(" ", 0))
			var mn := float(part.get_slice("min=", 1).get_slice(" ", 0))
			score -= maxf(mn - 0.2, 0.0) + 2.0 * maxf(-0.4 - mn, 0.0) + 0.0 * (on + inside + n)
	return score


func _report(at: float) -> void:
	var sk := body._skeleton
	var cam := _cam.global_transform.affine_inverse()
	var line := "t=%.2f hold=%.2f" % [at, body._hold]
	for bone in ["RightShoulder", "RightArm", "RightForeArm", "RightHand", "Head"]:
		var p := cam * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin)
		line += " %s=(%.3f,%.3f,%.3f)" % [bone, p.x, p.y, p.z]
	var att := body._lamps[0].get_parent() as Node3D
	var fist := cam * att.global_position
	var lens := cam * body.lens().origin
	line += " attach=(%.3f,%.3f,%.3f) lens=(%.3f,%.3f,%.3f) target=(%.3f,%.3f,%.3f)" % [fist.x, fist.y, fist.z, lens.x, lens.y, lens.z,
		(cam * body._grip_targets[0].global_position).x, (cam * body._grip_targets[0].global_position).y, (cam * body._grip_targets[0].global_position).z]
	print(line)
	_probe.want = true
	await get_tree().process_frame
	await get_tree().process_frame
	print("  probe ", _probe.result)


## Inside the skeleton's update (IK and hand turn applied): the glove's finger and thumb skin against
## the flashlight's barrel (a cylinder round its axis at the grip), in cm.
class Probe:
	extends SkeletonModifier3D
	var lamp: Node3D
	var mi: MeshInstance3D
	var want := false
	var result := ""

	func _process_modification_with_delta(_d: float) -> void:
		_go()

	func _process_modification() -> void:
		_go()

	func _go() -> void:
		if not want:
			return
		want = false
		var sk := get_skeleton()
		var skin := mi.skin
		var sec := Kit.section(lamp, 0.62)
		var axis_o: Vector3 = lamp.global_transform * (sec["center"] as Vector3)
		var axis_d: Vector3 = lamp.global_transform.basis.x.normalized()
		var r: float = float(sec["radius"]) * lamp.global_transform.basis.x.length()
		var arrays := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / verts.size()
		var poses := {}
		for i in skin.get_bind_count():
			poses[i] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(skin.get_bind_name(i))) * skin.get_bind_pose(i)
		var stats := {}
		for digit in ["RightFingers1", "RightFingers2", "RightThumb1", "RightHand"]:
			stats[digit] = [0, 0, 0, 0.0, INF]   # n, on, inside, sum d, min d
		for v in verts.size():
			var best := ""
			var bw := 0.0
			var p := Vector3.ZERO
			for j in per:
				var w := weights[v * per + j]
				if w <= 0.0:
					continue
				var name := str(skin.get_bind_name(bones[v * per + j]))
				if w > bw:
					bw = w
					best = name
				p += (poses[bones[v * per + j]] as Transform3D) * verts[v] * w
			if not stats.has(best):
				continue
			var q := p - axis_o
			var along := q.dot(axis_d)
			if absf(along) > 0.08:
				continue
			var d := ((q - axis_d * along).length() - r) * 100.0
			var s: Array = stats[best]
			s[0] += 1
			if absf(d) < 0.8:
				s[1] += 1
			if d < -0.3:
				s[2] += 1
			s[3] += d
			s[4] = minf(s[4], d)
		result = "barrel r=%.1fcm" % (r * 100.0)
		for k in stats:
			var s: Array = stats[k]
			result += " | %s n=%d on=%d inside=%d mean=%.1f min=%.1f" % [k, s[0], s[1], s[2], s[3] / maxf(s[0], 1), s[4]]
