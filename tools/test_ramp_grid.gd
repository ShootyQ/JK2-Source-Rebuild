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
	var verts: Array[Vector3] = [Vector3(-2,0,0),Vector3(2,0,0),Vector3(2,-4,12),Vector3(-2,-4,12),
		Vector3(-0.5,1,-2),Vector3(0.5,1,-2),Vector3(0.5,2,-2)]
	for z in [2,6,10]:
		for x in [-2,2]:
			verts.append(Vector3(x,1-z/3.0,z))
	var groups := {"fdeck":[[0,0,1,0,2,0],[0,0,2,0,3,0]],"btn":[[4,0,5,0,6,0]]}
	var site := preload("res://scripts/maps/ramp_sites.gd").find(groups,verts)
	assert(site.size() == 4 and site[3].size() == 6)
	var bare := preload("res://scripts/maps/ramp_sites.gd").find({"fdeck":groups.fdeck},verts)
	assert(bare == site and site[1].x > 1 and site[1].z < 0.5)
	assert(not preload("res://scripts/maps/ramp_sites.gd").find({"unknown":groups.fdeck},verts).is_empty())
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
	var runners := []
	for i in 3:
		var runner := Runner.new()
		root.add_child(runner)
		runner.position = Vector3(0,-(2+4*i)/3.0,2+4*i)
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
	operator.position = Vector3.ZERO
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
