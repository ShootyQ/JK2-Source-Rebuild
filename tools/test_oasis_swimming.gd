# Run with godot --headless --script tools/test_oasis_swimming.gd
extends SceneTree

const Player := preload("res://scripts/player/jk_player.gd")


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

	# One flooded passage below the basin and a dry passage under the raised pool.
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(5, 0.5, 5)
	roof.position = Vector3(-3, -1, 2)
	roof.add_child(shape)
	root.add_child(roof)
	var deck := roof.duplicate() as StaticBody3D
	deck.position = Vector3(15, 3, 2)
	root.add_child(deck)

	# A ledge beneath the pool centroid must not truncate the deeper water beside it.
	var shelf := roof.duplicate() as StaticBody3D
	shelf.position = Vector3(4, -1.5, 3)
	root.add_child(shelf)

	var player := preload("res://scenes/player/jk_player.tscn").instantiate() as Player
	player.name = "1"
	root.add_child(player)
	player.set_physics_process(false)

	# Exercise area signals without allowing movement input or gravity to move the feet.
	for sample in [
		[Vector3(15, 0.1, 2), false, "dry under upper pool"],
		[Vector3(15, 4.5, 2), true, "upper pool"],
		[Vector3(8, -0.1, 8), false, "dry ground"],
		[Vector3(8, -0.9, 8), false, "dry corner within box"],
		[Vector3(2, -0.2, 2), false, "ankle depth"],
		[Vector3(2, -0.8, 2), true, "enter pool"],
		[Vector3(2, -0.45, 2), true, "stay swimming"],
		[Vector3(2, -0.15, 2), false, "walk out"],
		[Vector3(2, -5, 2), true, "deep pool"],
		[Vector3(1, -8, 6), true, "bottom beside shelf"],
		[Vector3(-2, -5, 2), true, "roofed tunnel"],
		[Vector3(-9, -4, 2), false, "open dry lowland"],
		[Vector3(2, -0.9, 2), true, "re-enter"],
		[Vector3(8, -0.9, 8), false, "dry while still overlapping both areas"],
		[Vector3(2, 3, 2), false, "above surface"]
	]:
		player.global_position = sample[0]
		for i in 4:
			await physics_frame
		player._refresh_swimming()
		print(sample[2], " swim=", player.is_in_water, " overlaps=", player._water_areas.size())
		if player.is_in_water != sample[1]:
			push_error("Unexpected swimming state at %s" % sample[2])
			quit(1)
			return
	# Drive the actual entry and wake path with deterministic wave ages.
	fixture.set_physics_process(false)
	fixture._water_material = ShaderMaterial.new()
	fixture._water_material.shader = load("res://shaders/flowing_water.gdshader")
	player.position = Vector3(1, -0.8, 2)
	player.velocity.y = -12.0
	for i in 4:
		await physics_frame
	player._refresh_swimming(0.15)
	if fixture._wave_count != 1 or fixture._wave_motion[0].z <= 1.0:
		push_error("Missing impact ring")
		quit(1)
		return
	player.position.x += 0.8
	player._refresh_swimming(0.15)
	if fixture._wave_count != 2 or fixture._wave_motion[0].x < 0.99:
		push_error("Missing directional wake")
		quit(1)
		return
	var normal_wake := fixture._wave_motion[0].z
	player._force.speed_timer = 1.0
	player.position.x += 0.8
	player._refresh_swimming(0.15)
	if fixture._wave_count != 3 or fixture._wave_motion[0].z <= normal_wake:
		push_error("Missing shallow Speed wake")
		quit(1)
		return
	player._refresh_swimming(0.15)
	player.position = Vector3(1, -8, 6)
	player._refresh_swimming(0.15)
	if fixture._wave_count != 3:
		push_error("Idle or deep swimmer emitted a wake")
		quit(1)
		return
	for i in 14:
		fixture.add_water_wave(Vector3.ZERO, Vector2.RIGHT, 0.5)
	fixture._physics_process(0.1)
	if fixture._water_material.get_shader_parameter("wave_count") != fixture.MAX_WAVES:
		push_error("Wave budget exceeded")
		quit(1)
		return
	fixture._physics_process(1.3)
	if fixture._water_material.get_shader_parameter("wave_count") != 0:
		push_error("Waves failed to expire")
		quit(1)
		return
	print("PASS: splash, wake direction, idle, dive, cap and decay")
	quit()
