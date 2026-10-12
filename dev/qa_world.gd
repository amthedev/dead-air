extends Node
## Dev runner for WorldQa (dev/world_qa.gd): builds one world and prints its problems.
##   $GODOT --headless --path . res://dev/qa_world.tscn -- --target=bridge|yard|metro|tunnel|station [--mission=m02] --nomerge
## Prints one line per problem and "qa_world: <target> problems=N objects=N".


func _ready() -> void:
	var args := {"target": "bridge", "mission": "m01"}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "true"
	Sim.new_game(str(args["mission"]))
	var root := WorldQa.build(str(args["target"]))
	add_child(root)
	await get_tree().process_frame
	await get_tree().process_frame
	var qa := WorldQa.new()
	qa.prepare(root)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var found := qa.problems()
	for line in found:
		print(line)
	print("qa_world: %s problems=%d objects=%d" % [args["target"], found.size(), qa.object_count()])
	get_tree().quit()
