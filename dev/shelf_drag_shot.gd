extends Node
## Dev: the operator dragging the archive shelf off door K-49 (Allan 17/10), in the real station,
## played in real frames (his gloves reach the upright through ConsoleArms; the shelf moves only once
## both are on it). PNGs from his own eyes at the given real seconds after he takes hold, and from a
## third-person witness camera with --witness=1.
##   tools/godot_slot.sh $GODOT --path . --resolution 1280x720 res://dev/shelf_drag_shot.tscn -- \
##       --out=dev/out/shelf/drag --at=0,0.2,0.4,0.6,0.9,1.5,2.5,4,6 [--witness=1] [--cam=x,y,z --look=x,y,z]

var args := {"out": "dev/out/shelf/drag", "at": "0,0.2,0.4,0.6,0.9,1.5,2.5,4,6", "witness": "0",
	"cam": "-8.0,1.7,-1.6", "look": "-10.4,1.0,-2.8"}
var station: Station
var _frames := 0
var _t := -INF
var _shots: Array[float] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			args[p[0]] = p[1]
	for s in str(args["at"]).split_floats(","):
		_shots.append(s)
	_shots.sort()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + str(args["out"]).get_base_dir()))


func _process(delta: float) -> void:
	_frames += 1
	if _frames == 2:
		Sim.new_game("m02")
		station = (load("res://scenes/station/station.tscn") as PackedScene).instantiate()
		add_child(station)
	elif _frames == 8:
		var mara := station.hellem()
		if mara:
			mara.global_position = MaraActor.SPOTS["home"]["pos"]   # (out of the archive)
		var gap := station.get_node("ShelfGap") as Interactable
		gap.use(station.player)   # the look through the gap
		var grip := station.get_node("Shelf2/Grip") as ShelfGrip
		station.player.global_position = grip.focus.global_position - Vector3(0, 1.55, 0)
		grip.interactable.use(station.player)   # he steps up to it
		if str(args["witness"]) == "1":
			var c := str(args["cam"]).split_floats(",")
			var l := str(args["look"]).split_floats(",")
			var cam := Camera3D.new()
			add_child(cam)
			cam.global_position = Vector3(c[0], c[1], c[2])
			cam.look_at(Vector3(l[0], l[1], l[2]), Vector3.UP)
			cam.fov = 60
			cam.current = true
		_t = 0.0
	elif _t != -INF:
		_t += delta
		if not _shots.is_empty() and _t >= _shots[0]:
			var at: float = _shots.pop_front()
			var img := get_viewport().get_texture().get_image()
			var path := "res://%s_%s.png" % [args["out"], ("%.2f" % at)]
			img.save_png(ProjectSettings.globalize_path(path))
			var grip := station.get_node("Shelf2/Grip") as ShelfGrip
			print("shot %s  t=%.2f  move=%s  e=%.3f  left=%s right=%s" % [path, _t, station._shelf_move, station._shelf_e,
				grip.touching("left"), grip.touching("right")])
			if _shots.is_empty():
				get_tree().quit()
