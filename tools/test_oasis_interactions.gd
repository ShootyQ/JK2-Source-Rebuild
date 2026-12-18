extends SceneTree

const Arena := preload("res://scripts/maps/oasis_interactions.gd")
const Layout := preload("res://scripts/maps/oasis_layout.gd")
var failures := 0


class Fixture extends "res://scripts/maps/auto_collision_map.gd":
	var splashes := 0
	func _ready() -> void:
		pass
	func add_water_wave(_pos: Vector3, _dir: Vector2, _strength: float) -> void:
		splashes += 1


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func run() -> void:
	var map := Fixture.new()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "MapMesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(48,48)
	plane.subdivide_width = 12
	plane.subdivide_depth = 12
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plane.get_mesh_arrays())
	surface.surface_set_name(0, "fdeck")
	floor_mesh.mesh = surface
	map.add_child(floor_mesh)
	root.add_child(map)
	floor_mesh.create_trimesh_collision()
	var verts: Array[Vector3] = [Vector3(6, 1, 6), Vector3(14, 1, 6), Vector3(6, 1, 14)]
	var uvs: Array[Vector2] = []
	var tris := []
	map._build_mesh_from_groups({"water": [[0,-1,1,-1,2,-1]]}, verts, uvs, [], tris)
	map._spawn_water_volumes(tris, AABB(Vector3(-24,-2,-24),Vector3(48,10,48)), null,1,null,6)
	await physics_frame
	await physics_frame
	var entries := Layout.generate(map)
	check(entries.size() == 38, "Layout size %d" % entries.size())
	var arena := Arena.new()
	map.add_child(arena)
	arena.build(entries)
	check(arena.bodies.size() == 14 and arena.items.size() == 24, "Mixed props and pickups")
	arena.queue_free()
	await physics_frame
	var imported := Layout.generate(map, {
		"items": [["rail", [4,1,2], 0.8], ["detonator", [5,1,2], 0.8], ["rifle", [6,1,2], 0.8]],
		"racks": [[[5,0.8,2], 0.0, 4.0, 0.8, 1.2]]
	})
	arena = Arena.new()
	map.add_child(arena)
	arena.build(imported)
	check(arena.items.size() == 24, "Replace generated items and reserve missing guns")
	check(arena.items[1].kind == "detonator" and arena.items[1].position.is_equal_approx(Vector3(5,1.11,2)), "Original launcher position")
	var pack := arena.items[0]
	check(pack.kind == "rail" and pack.position.is_equal_approx(Vector3(4,1.11,2)), "Shelf clearance")
	var anchor := pack.position
	pack._process(1.5)
	check(is_equal_approx(pack._display.rotation.y, PI / 2) and pack.position == anchor, "Visual spin only")
	check(arena.ammo_respawn == 10 and arena.weapon_respawn == 20, "Supply cooldowns")
	arena.queue_free()
	await physics_frame
	arena = Arena.new()
	arena.pickup_respawn = 0.35
	arena.debris_respawn = 1.2
	map.add_child(arena)
	arena.build([["rock",Vector3(7,3,7)],["health",Vector3(0,0.5,-4)],["shield",Vector3(0,0.5,0)],["switch",Vector3(0,0.7,-7)],["pack",Vector3.ZERO,true],["bacta",Vector3(9,1,0)]])
	var pawn = preload("res://scenes/player/jk_player.tscn").instantiate()
	pawn.name = "1"
	pawn.force_rank = 8
	pawn.force_powers = {"pull":4}
	root.add_child(pawn)
	pawn.set_physics_process(false)
	pawn.health = 60
	pawn.shields = 70
	for i in 8:
		await physics_frame
	check(pawn.shields == 95 and not arena.items[1].active, "Walk over shield")
	check(pawn._force.cast_power("pull",-1,0) and pawn.health == 85, "Pull health")
	pawn._force.tick(0.5)
	check(pawn._force.cast_power("pull",-3,0) and arena.items[2].lit, "Pull switch")
	pawn.position.x = 3
	for i in 49:
		await physics_frame
	check(arena.items[0].active and arena.items[1].active, "Pickup respawn")
	check(map.splashes == 1, "Exact water entry %d" % map.splashes)
	var body := arena.bodies[0]
	body.launch_at(Vector3(12,1,7),1)
	for i in 80:
		await physics_frame
	check(body.position.distance_to(Vector3(7,3,7)) < 0.5, "Debris returns")
	var tank := arena.items[4]
	tank.force_pull(pawn)
	check(pawn.health == 85 and pawn.bacta == 1 and not tank.active, "Store Bacta")
	pawn._request_bacta.rpc_id(1, pawn._force._life)
	check(pawn.health == 100 and pawn.bacta == 0, "Bacta healing cap")
	for i in 6:
		pawn.collect_supply("bacta", 0)
	pawn._request_bacta.rpc_id(1, pawn._force._life)
	check(pawn.bacta == 5 and not tank.can_force_pull(pawn), "Full health preserves inventory")
	pawn._sync_weapon(1)
	pawn.pack_id = "sparkle"
	pawn.ammo = 41
	pawn.grenades = 2
	pawn.power_cells = 24
	pawn.rail_charges = 3
	pawn.missing_weapons = 1 << 3
	pawn.take_damage(1000)
	var bag := arena.items[3]
	check(bag.active and bag.loot.skin == "sparkle" and bag._pack is Node3D and not bag._pack is Sprite3D, "Pack from saber death")
	pawn._rpc_respawn(Vector3.ZERO,Vector3.ZERO)
	check(pawn.bacta == 0, "Reset carried tanks")
	pawn.missing_weapons = (1 << 2) | (1 << 3)
	bag.force_pull(pawn)
	bag.force_pull(pawn)
	check(pawn.has_weapon(2) and not pawn.has_weapon(3) and pawn.ammo == 191 and not bag.active, "One claim with only owned guns")
	check(pawn.grenades == 7 and pawn.rail_charges == 6 and pawn.power_cells == 48, "Snapshot survives respawn")
	arena.drop_pack(pawn)
	pawn.ammo = 299
	pawn.position = bag.global_position - Vector3.UP * 0.45
	arena._physics_process(0.1)
	check(not bag.active and pawn.ammo == 300 and pawn.grenades == 10, "Walk over and cap")
	arena.drop_pack(pawn)
	pawn.position.x += 5
	arena._physics_process(0.5)
	check(not bag.active and bag.loot.is_empty(), "Unclaimed bag expires")
	if failures == 0:
		pawn.queue_free()
		map.queue_free()
		await create_timer(0.4).timeout
		print("PASS: layout, supplies, switch, respawn, water and dropped weapons")
	quit(1 if failures else 0)
