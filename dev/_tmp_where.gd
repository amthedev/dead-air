extends Node
func _ready() -> void:
	Sim.new_game("m01")
	var st: Station = load("res://scenes/station/station.tscn").instantiate()
	add_child(st)
	await get_tree().process_frame
	print("player ", st.player.global_position, " yaw ", st.player.rotation_degrees.y)
	for k in st.consoles:
		print(k, " ", (st.consoles[k] as Node3D).global_position, " focus ", (st.consoles[k] as Console).focus.global_position if st.consoles[k] is Console else "")
	get_tree().quit()
