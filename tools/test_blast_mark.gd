extends SceneTree

const Mark := preload("res://scripts/weapons/blast_mark.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# Floor tiles meet at the impact point, with the right tile rising away.
	for side in [-1, 1]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var tile := BoxShape3D.new()
		tile.size = Vector3(3, 0.2, 6)
		shape.shape = tile
		shape.position = Vector3(1.5 * side, -0.1, 0)
		body.add_child(shape)
		body.rotation.z = 0.28 if side == 1 else 0.0
		root.add_child(body)
	await physics_frame
	await physics_frame
	var patch := Mark.project(root.world_3d.direct_space_state, Vector3.ZERO, Vector3.UP)
	if patch == null:
		push_error("No projected blast")
		quit(1)
		return
	var arrays := patch.surface_get_arrays(0)
	var left := false
	var right := false
	var seam := false
	for index in arrays[Mesh.ARRAY_INDEX]:
		var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
		left = left or (point.x < -1 and point.y < 0.06)
		right = right or (point.x > 1 and point.y > 0.25)
		seam = seam or (absf(point.x) < 0.02 and point.y > 0.0)
	if not (left and right and seam):
		push_error("Scorch did not cover both sides of the seam")
		quit(1)
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	plane.subdivide_width = 7
	var st := SurfaceTool.new()
	st.append_from(plane, 0, Transform3D.IDENTITY)
	st.append_from(plane, 0, Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(0,4,-0.4)))
	var faces := preload("res://scripts/maps/oasis_faces.gd").new(st.commit(), Transform3D.IDENTITY)
	var wrap := Mark.terrain(faces, Vector3.ZERO)
	var high := false
	var wide := false
	for v in wrap.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		high = high or v.y > 1.0
		wide = wide or v.x > 1.2
		if v.abs()[v.abs().max_axis_index()] > Mark.SIZE * 0.5 + 0.001:
			push_error("Scorch exceeded clip box")
			quit(1)
			return
	if not (high and wide):
		push_error("Terrain scorch missed wall or adjacent tile")
		quit(1)
		return
	var ground := StaticBody3D.new()
	root.add_child(ground)
	ground.add_to_group("oasis_terrain")
	ground.set_meta("oasis_faces", faces)
	var fx := Node3D.new()
	root.add_child(fx)
	preload("res://scripts/weapons/concussion_fx.gd")._blast(fx, Vector3.UP * 0.09, Vector3.UP, 4.5)
	for layer in ["ShockFront", "IonBurst"]:
		var disc = fx.get_node(layer)
		if not disc.mesh is ArrayMesh or disc.mesh.get_aabb().size.y < 4.0 or disc.mesh.get_aabb().size.x < 7.9:
			push_error("Ion effect did not wrap the floor and adjacent wall: " + layer)
			quit(1)
			return
	print("PASS: adjacent tiles and both ion layers across a corner")
	quit()
