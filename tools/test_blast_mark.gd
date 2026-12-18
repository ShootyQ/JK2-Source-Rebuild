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
	print("PASS: blast covers flat and sloped adjacent tiles")
	quit()
