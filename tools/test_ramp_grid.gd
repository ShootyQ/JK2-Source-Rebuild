extends SceneTree

class Runner extends CharacterBody3D:
	var head := Node3D.new()
	var is_dead := false
	var damage := 0.0
	func _ready() -> void:
		add_child(head)
		head.position.y = 1.6
		add_to_group("players")
	func take_damage(amount: float, _owner: int, _weapon: String) -> void:
		damage += amount


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	preload("res://scripts/settings/user_settings.gd").ensure_loaded()
	# The control is on a different level. Its visible side faces the
	# upper deck, away from the ramp. Ports are unevenly spaced.
	var verts: Array[Vector3] = [Vector3(-2,0,0),Vector3(2,0,0),Vector3(2,-4,12),Vector3(-2,-4,12),
		Vector3(-0.5,4,1),Vector3(0.5,4,1),Vector3(0.5,5,1),Vector3(-0.5,5,1),
		Vector3(-2,3,1),Vector3(2,3,1),Vector3(2,3,-3),Vector3(-2,3,-3)]
	var stations := [1.6,5.4,10.6]
	for z: float in stations:
		for x in [-2,2]:
			for dy in [-0.7,0.7]:
				for dz in [-0.55,0.55]:
					verts.append(Vector3(x,1.15-z/3.0+dy,z+dz))
	var groups := {"fdeck":[[0,0,1,0,2,0],[0,0,2,0,3,0],[8,0,9,0,10,0],[8,0,10,0,11,0]],
		"btn":[[4,0,5,0,6,0],[4,0,6,0,7,0]]}
	var site := preload("res://scripts/maps/ramp_sites.gd").find(groups,verts)
	assert(site.size() == 4 and site[3].size() == 6)
	assert(site[1].is_equal_approx(Vector3(0,4.5,0.915)) and site[2] == Vector3.FORWARD)
	for i in 6:
		var end: Vector3 = site[3][i]
		var z: float = stations[i/2]
		assert(is_equal_approx(end.z,z) and is_equal_approx(end.y,1.15-z/3.0) and absf(end.x) == 2)
	assert(preload("res://scripts/maps/ramp_sites.gd").find({"fdeck":groups.fdeck},verts).is_empty())
	var arena := preload("res://scripts/maps/oasis_interactions.gd").new()
	var map := Node3D.new()
	root.add_child(map)
	map.add_child(arena)
	arena.build([site])
	var grid := arena.grid
	grid.set_physics_process(false)
	assert(grid.marker.text == "[E] ARM GRID")
	var operator := Runner.new()
	root.add_child(operator)
	operator.position = Vector3(0,3,-1)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	wall_shape.shape.size = Vector3(4,3,0.2)
	wall.position = Vector3(0,4.5,1.1)
	wall.add_child(wall_shape)
	map.add_child(wall)
	# Scan the actual collision openings when the OBJ corners are missing.
	for x in [-2.1,2.1]:
		for span in [Vector2(0,1),Vector2(2.2,4.8),Vector2(6,10),Vector2(11.2,12)]:
			var block := StaticBody3D.new()
			var collision := CollisionShape3D.new()
			collision.shape = BoxShape3D.new()
			collision.shape.size = Vector3(0.2,8,span.y-span.x)
			block.position = Vector3(x,0,(span.x+span.y)*0.5)
			block.add_child(collision)
			map.add_child(block)
	await physics_frame
	await physics_frame
	var scanned := preload("res://scripts/maps/ramp_sites.gd").find(groups,verts.slice(0,12),map.get_world_3d().direct_space_state)
	assert(scanned.size() == 4 and scanned[1].distance_to(site[1]) < 0.01)
	for i in 6:
		assert(absf(scanned[3][i].z - stations[i/2]) < 0.12)
	var runners := []
	for i in 3:
		var runner := Runner.new()
		root.add_child(runner)
		runner.position = Vector3(0,-stations[i]/3.0,stations[i])
		runners.append(runner)
	await physics_frame
	if DisplayServer.get_name() == "headless":
		grid.request.rpc_id(1)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		root.push_input(key)
	assert(grid.powered and grid.arcs.visible)
	for i in 20:
		grid._physics_process(1.0/60)
	assert(not grid.arcs.visible)
	for runner in runners:
		assert(runner.damage == 35)
	operator.position = runners[1].position
	for i in 39:
		grid._physics_process(1.0/60)
	assert(operator.damage == 0)
	grid.request.rpc_id(1)
	assert(grid.powered)
	runners[2].position.y += 3
	grid._physics_process(1.0/60)
	assert(operator.damage == 35 and runners[1].damage == 70 and runners[2].damage == 35)
	operator.position = Vector3(0,3,-1)
	var barrier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	barrier.position = operator.head.global_position.lerp(grid.panel.global_position,0.5)
	barrier.add_child(shape)
	map.add_child(barrier)
	await physics_frame
	await physics_frame
	grid.request.rpc_id(1)
	assert(grid.powered, "Cannot disarm through a wall")
	barrier.free()
	await physics_frame
	grid.request.rpc_id(1)
	assert(not grid.powered and not grid.arcs.visible)
	print("PASS: ramp ports, toggle range, damage window, one-second repeat, height and disarm")
	quit()
