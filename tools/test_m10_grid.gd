# godot --headless --script tools/test_m10_grid.gd -- path/to/canyon_oasis.obj
extends SceneTree

class TestMap extends "res://scripts/maps/auto_collision_map.gd":
	func _ready() -> void:
		pass


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0] if args.size() else "res://assets/models/maps/canyon_oasis.obj"
	if not FileAccess.file_exists(path):
		print("SKIP: supply a converted Canyon Oasis OBJ")
		quit()
		return
	var map := TestMap.new()
	map.name = "canyon_oasis"
	var surface := MeshInstance3D.new()
	surface.name = "MapMesh"
	map.add_child(surface)
	root.add_child(map)
	surface.mesh = map._load_obj_split(path).solid_mesh
	surface.create_trimesh_collision()
	surface.get_child(0).get_child(0).shape.backface_collision = true
	await physics_frame
	await physics_frame
	var data: Array = map.get_meta("grid_source")
	var space := map.get_world_3d().direct_space_state
	var site := preload("res://scripts/maps/ramp_sites.gd").find(data[0],data[1],space)
	assert(site.size() == 5 and site[1].distance_to(Vector3(-4.945,11.75,-32.75)) < 0.02)
	var arena := preload("res://scripts/maps/oasis_interactions.gd").new()
	map.add_child(arena)
	arena.build([site])
	var grid := arena.grid
	grid.set_physics_process(false)
	var operator := preload("res://tools/test_ramp_grid.gd").Runner.new()
	map.add_child(operator)
	operator.position = Vector3(-2.6,10,-32.5)
	grid.request.rpc_id(1)
	assert(grid.powered, "Upper landing cannot activate the switch")
	var runners := []
	for i in range(0,6,2):
		var last := grid.arcs.ends[i]
		for j in range(1,25):
			var p := grid.arcs.crossing(i,j/24.0)
			assert(space.intersect_ray(PhysicsRayQueryParameters3D.create(last,p)).is_empty(), "Blocked arc")
			last = p
			if j in [5,12,19]:
				var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p+Vector3.DOWN*3))
				assert(not ground.is_empty() and absf(p.y-ground.position.y-1.1) < 0.02)
				var runner := preload("res://tools/test_ramp_grid.gd").Runner.new()
				map.add_child(runner)
				runner.position = ground.position
				runners.append(runner)
	grid._physics_process(1.0/60)
	for runner in runners:
		assert(runner.damage == 35)
	assert(operator.damage == 0)
	print("PASS: m10 wall switch, three clear arc paths and nine deck hits")
	quit()
