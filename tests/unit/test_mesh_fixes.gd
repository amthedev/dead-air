extends GutTest
## MeshFixes on synthetic meshes: Meshy's crumpled shading (Allan: "itens todo enrugados") and
## the loose flakes a thin part turns into.


## A flat 1 m panel of 20×20 cells whose points are nudged up and down by a few millimetres and
## whose normals are smooth: it shades crumpled, like a decimated Meshy panel.
func _crumpled_panel() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var h := []
	for j in n + 1:
		var row := []
		for i in n + 1:
			row.append(rng.randf_range(-0.004, 0.004))
		h.append(row)
	for j in n:
		for i in n:
			var p := func(a: int, b: int) -> Vector3: return Vector3(float(a) / n, float(b) / n, h[b][a])
			for v in [p.call(i, j), p.call(i, j + 1), p.call(i + 1, j), p.call(i + 1, j), p.call(i, j + 1), p.call(i + 1, j + 1)]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	root.add_child(mi)
	return root


func test_smoothing_irons_out_the_crumples() -> void:
	var root := _crumpled_panel()
	var before := MeshFixes.crumple_index(root)
	assert_eq(MeshFixes.smooth_crumples(root), 1)
	var after := MeshFixes.crumple_index(root)
	assert_gt(before, 1.0, "the nudged panel shades crumpled")
	assert_lt(after, before * 0.5, "smoothed: %.2f° → %.2f°" % [before, after])
	root.free()


func test_smoothing_keeps_a_hard_edge() -> void:
	# Two faces of a box meeting at 90°: they must not be averaged into a rounded edge.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0),
			Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 0, -1), Vector3(1, 0, -1), Vector3(1, 1, 0), Vector3(1, 1, -1)]:
		st.add_vertex(v)
	st.index()
	st.generate_normals()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	root.add_child(mi)
	MeshFixes.smooth_crumples(root)
	var arrays := (mi.mesh as ArrayMesh).surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for nn in normals:
		assert_true(absf(nn.x) > 0.99 or absf(nn.z) > 0.99, "each corner keeps its own face's normal: %s" % nn)
	root.free()


func test_loose_flakes_are_dropped() -> void:
	var root := _crumpled_panel()
	var mi := root.get_child(0) as MeshInstance3D
	var arrays := (mi.mesh as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base := v.size()
	v.append_array([Vector3(2, 2, 0), Vector3(2, 2.01, 0), Vector3(2.01, 2, 0)])   # a 5 mm flake, apart
	idx.append_array([base, base + 1, base + 2])
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	assert_eq(MeshFixes.drop_islands(root, 0.01), 1, "only the flake goes")
	root.free()
