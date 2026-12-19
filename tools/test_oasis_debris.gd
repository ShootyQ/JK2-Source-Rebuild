# godot --headless --script tools/test_oasis_debris.gd
extends SceneTree

const Map := preload("res://scripts/maps/auto_collision_map.gd")
const Debris := preload("res://scripts/maps/oasis_debris.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var map := Map.new()
	var floor_mesh := MeshInstance3D.new()
	map.add_child(floor_mesh)
	var points: Array[Vector3] = [
		Vector3.ZERO, Vector3(20, 2, 0), Vector3(20, 2, 4), Vector3(0, 0, 4),
		Vector3(0, 5, 0), Vector3(20, 7, 0)]
	var uv: Array[Vector2] = [Vector2.ZERO]
	var groups := {"floor": [[0,0,1,0,2,0], [0,0,2,0,3,0]], "clif2b": [[0,0,4,0,5,0], [0,0,5,0,1,0]]}
	var mesh := map._build_solid_mesh_organic(groups, {}, points, uv, [], [])
	floor_mesh.mesh = mesh
	var before := mesh.get_faces()
	var first := Debris.new()
	first.build(floor_mesh, -10.0)
	var second := Debris.new()
	second.collect(mesh, -10.0)
	check(not first.stones.is_empty() and first.stones == second.stones, "Reproducible ramp scatter")
	check(first.stones.size() == first.shadows.size(), "One footprint per rock")
	for t in first.shadows:
		var p := t.origin
		check(p.z > 0 and p.z < 0.5 and p.x > 0 and p.x < 20, "Stay beside the wall")
		check(absf(p.y - p.x * 0.1 - 0.003) < 0.001, "Follow the slope")
	check(mesh.get_faces() == before, "Intact terrain")
	check(floor_mesh.find_children("*", "CollisionObject3D", true, false).is_empty(), "Visual only")
	var wet := Debris.new()
	wet.collect(mesh, 3.0)
	check(wet.stones.is_empty(), "No submerged debris")
	points[4].y -= 10.0
	points[5].y -= 10.0
	var drop := Debris.new()
	drop.collect(map._build_solid_mesh_organic(groups, {}, points, uv, [], []), -10.0)
	check(drop.stones.is_empty(), "No debris on drop edges")
	map.free()
	if failures == 0:
		print("PASS: dry wall scatter, slope contact, reproducibility, drops and collision")
	quit(1 if failures else 0)
