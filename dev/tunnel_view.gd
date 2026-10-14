extends Node3D
## Dev: the robot's tunnel world seen from a free camera (checks Sala K and its props).
##   --mission=m02 --cam=x,y,z --at=x,y,z [--flag=a,b] (world flags, e.g. k.cut; a=value sets a value,
##   e.g. carry.m03=aurora for Teo's group on the Line K platform)
##   [--fact=a=b,...] (world facts, as a night carried them in)
func _ready() -> void:
	var args := {"mission": "m02", "cam": "-8.0,1.6,-10.0", "at": "-11.5,1.0,-12.0"}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p.size() > 1:
			args[p[0]] = p[1]
	Sim.new_game(args["mission"])
	for f in str(args.get("flag", "")).split(",", false):
		Sim.sim.world.set_flag(f.get_slice("=", 0), f.get_slice("=", 1) if f.contains("=") else true)
	for f in str(args.get("fact", "")).split(",", false):   # world facts, e.g. tunel.valvula_v3=aberta
		Sim.sim.world.set_fact(f.get_slice("=", 0), f.get_slice("=", 1))
	var tunnel := TunnelSet.new()
	add_child(tunnel)
	tunnel.robot.headlight.visible = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	add_child(cam)
	var c := (args["cam"] as String).split_floats(",")
	var t := (args["at"] as String).split_floats(",")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(t[0], t[1], t[2]))
	cam.make_current()
