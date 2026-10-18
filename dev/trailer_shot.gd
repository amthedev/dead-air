extends SceneTree
## Dev: one camera move for a trailer, in the real station, with no HUD. The station's own dev args
## pass through (--mission, --advance, --hellem...).
##   $GODOT --path . --write-movie out.avi --fixed-fps 30 --script res://dev/trailer_shot.gd -- \
##     --mission=m01 --shot=x0,y0,z0>x1,y1,z1@lx0,ly0,lz0>lx1,ly1,lz1:fov:seconds[:torch] [--warm=2]
## The camera eases from the first point to the second, looking from the first target to the second;
## "torch" hangs a flashlight beam on it. --warm: seconds to let the station settle before it starts.

var _cam: Camera3D
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _look0 := Vector3.ZERO
var _look1 := Vector3.ZERO
var _seconds := 4.0
var _warm := 1.5
var _torch := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			var p := arg.trim_prefix("--shot=").split(":")
			var path := p[0].split("@")
			var pos := path[0].split(">")
			var look := path[1].split(">")
			_from = _v(pos[0]); _to = _v(pos[1]); _look0 = _v(look[0]); _look1 = _v(look[1])
			_seconds = float(p[2])
			_torch = p.size() > 3 and p[3] == "torch"
			_fov = float(p[1])
		elif arg.begins_with("--warm="):
			_warm = float(arg.trim_prefix("--warm="))
	change_scene_to_file("res://scenes/station/station.tscn")


var _fov := 50.0


static func _v(s: String) -> Vector3:
	var f := s.split_floats(",")
	return Vector3(f[0], f[1], f[2])


func _process(delta: float) -> bool:
	var st := current_scene
	if st == null:
		return false
	if _cam == null:
		_cam = Camera3D.new()
		_cam.cull_mask = PlayerBody.others_mask()
		_cam.fov = _fov
		st.add_child(_cam)
		_cam.make_current()
		if _torch:
			var beam := SpotLight3D.new()
			beam.light_color = Color(1.0, 0.93, 0.8)
			beam.light_energy = 4.0
			beam.spot_range = 14.0
			beam.spot_angle = 24.0
			beam.shadow_enabled = true
			beam.position = Vector3(0.25, -0.3, 0.0)
			_cam.add_child(beam)
	for layer in root.find_children("*", "CanvasLayer", true, false):   # (no HUD, notes or subtitles, anywhere)
		(layer as CanvasLayer).visible = false
	var player = st.get("player")
	if player and player.body:   # (the operator is not in the shot)
		player.body.show_body(false)
	_t += delta
	var k := clampf((_t - _warm) / _seconds, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	_cam.global_position = _from.lerp(_to, k)
	_cam.look_at(_look0.lerp(_look1, k), Vector3.UP)
	return _t > _warm + _seconds + 0.2
