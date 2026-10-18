extends Node
var _f := 0
func _process(_d: float) -> void:
	_f += 1
	if _f == 2:
		Sim.new_game("m02")
		add_child((load("res://scenes/station/station.tscn") as PackedScene).instantiate())
	elif _f == 6:
		var shelf := get_node("Station/Shelf2") as Node3D
		var inv := shelf.global_transform.affine_inverse()
		# thin vertical geometry (the posts): points with |x|>0.2 and |z|>0.45, by (x,z) cell
		var cells := {}
		for m in shelf.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null: continue
			var x := inv * mi.global_transform
			for p in mi.mesh.get_faces():
				var q := x * p
				if q.y > 0.8 and q.y < 1.4 and q.x > 0.15:
					var k := Vector2(snappedf(q.x, 0.01), snappedf(q.z, 0.01))
					cells[k] = int(cells.get(k, 0)) + 1
		var keys := cells.keys(); keys.sort()
		var zs := {}
		for k in keys:
			zs[k.y] = int(zs.get(k.y, 0)) + int(cells[k])
		var zk := zs.keys(); zk.sort()
		for z in zk:
			if z > 0.3: print("z=", z, " n=", zs[z])
		var xs := {}
		for k in keys:
			if k.y > 0.48: xs[k.x] = int(xs.get(k.x, 0)) + int(cells[k])
		var xk := xs.keys(); xk.sort()
		for xx in xk: print("x=", xx, " n=", xs[xx])
		get_tree().quit()
