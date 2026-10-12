extends Node3D
## Dev: one city set (WorldQa.build: bridge | yard | metro | tunnel) seen from --cam=x,y,z towards
## --at=x,y,z with its own camera turned off. --open holds the Linha Norte elevator open.
func _ready() -> void:
	var a := {"set": "metro", "cam": "2,1.6,2", "at": "-1.5,1.1,-3"}
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	Sim.new_game("m01")
	var set := WorldQa.build(str(a["set"]))
	add_child(set)
	if set is LinhaNorte and a.has("open"):
		(set as LinhaNorte)._open_until = Time.get_ticks_msec() + 60000
	if set is CitySet:
		var tick := Timer.new()
		tick.wait_time = 0.2
		tick.autostart = true
		tick.timeout.connect(func() -> void: (set as CitySet).sync(Sim.sim))
		add_child(tick)
	var cam := Camera3D.new()
	add_child(cam)
	var c := (a["cam"] as String).split_floats(",")
	var t := (a["at"] as String).split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(t[0], t[1], t[2]))
	cam.make_current()
