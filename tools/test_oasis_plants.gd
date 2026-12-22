extends SceneTree


class Fixture extends "res://scripts/maps/auto_collision_map.gd":
	func _ready() -> void:
		pass


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var fixture := Fixture.new()
	var mesh := MeshInstance3D.new()
	mesh.name = "MapMesh"
	fixture.add_child(mesh)
	root.add_child(fixture)

	# Two triangular pools. Each box includes a dry corner outside its triangle.
	var verts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(0, 0, 10)]
	var uvs: Array[Vector2] = []
	var tris := []
	fixture._build_mesh_from_groups({"water": [[0, -1, 1, -1, 2, -1]]}, verts, uvs, [], tris)
	for i in 3:
		verts[i] += Vector3(12, 6, 0)
	fixture._build_mesh_from_groups({"water": [[0, -1, 1, -1, 2, -1]]}, verts, uvs, [], tris)
	fixture._spawn_water_volumes(tris, AABB(Vector3(-20, -8, -20), Vector3(40, 16, 40)), null, 0, null, 5)

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(60, 0.5, 60)
	floor_body.position.y = -0.25
	floor_body.add_child(shape)
	fixture.add_child(floor_body)
	await physics_frame
	await physics_frame
	var pickup := Vector3(5, 0.5, 5)
	preload("res://scripts/maps/oasis_plants.gd").dress(fixture, [["health", pickup]])
	var palms := fixture.find_children("DatePalm*", "Node3D", false, false)
	var ferns := fixture.find_children("AzureFern*", "Node3D", false, false)
	var pool = fixture.get_node("WaterVolume_0")
	var ok := not palms.is_empty() and not ferns.is_empty()
	for plant in palms + ferns:
		var pos: Vector3 = plant.to_global(Vector3(-0.026, -0.1, 0.028) if plant in palms else Vector3(-0.004, 0, 0.038))
		ok = ok and pos.y < 0 and pos.y > -0.13
		ok = ok and not pool.contains_surface(Vector2(pos.x, pos.z)) and pos.x < 12
		ok = ok and pos.distance_to(pickup) >= 2 and plant.find_children("*", "CollisionObject3D", true, false).is_empty()
	print("Lower bank palms %d, ferns %d, placement valid %s" % [palms.size(), ferns.size(), ok])
	quit(0 if ok else 1)
