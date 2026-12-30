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


func solid(parent: Node3D, size: Vector3, center: Vector3, tilt := 0.0) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = center
	body.rotation.x = tilt
	parent.add_child(body)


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
	# Rotated, descending 4 m ledge, with an outer wall and an open drop.
	var ramp := Node3D.new()
	map.add_child(ramp)
	ramp.position = Vector3(40, 5, 0)
	ramp.rotation.y = 0.58
	solid(ramp, Vector3(4, 0.2, 16), Vector3(2, -0.1, 0), 0.18)
	solid(ramp, Vector3(1, 8, 16), Vector3(-0.5, 0, 0))
	await physics_frame
	await physics_frame
	var rows := []
	for z in [-3, 0, 3]:
		var spot := ramp.to_global(Vector3(0.32, 0.36 - tan(0.18) * z, z))
		rows.append(["shield", [spot.x, spot.y, spot.z], null])
	rows.append(["fullshield", [10, 0.35, -5], null])
	var placed := Layout.generate(map, {"items":rows})
	for i in 3:
		var local := ramp.to_local(placed[i][1])
		check(absf(local.x - 2) < 0.15 and absf(local.z - (i-1)*3) < 0.01, "Ramp center and spacing %s" % local)
		check(absf(local.y + tan(0.18)*local.z - 0.36) < 0.01, "Ramp height")
	check(placed[3][0] == "fullshield" and placed[3][1].is_equal_approx(Vector3(10,0.35,-5)), "Original flat placement")
	check(placed.filter(func(row): return row[0] == "shield").size() == 3, "No duplicate generated shields")
	# A broader bend and an angled wall defeated the first ledge probe.
	var wide := Node3D.new()
	map.add_child(wide)
	wide.position = Vector3(-40, 6, 0)
	wide.rotation.y = -0.71
	solid(wide, Vector3(8, 0.2, 18), Vector3(4, -0.1, 0), 0.15)
	solid(wide, Vector3(1, 8, 18), Vector3(-0.5, 0, 0))
	wide.get_child(1).rotation.z = 0.45
	await physics_frame
	await physics_frame
	var moved := Layout._ledge_center(map.get_world_3d().direct_space_state, wide.to_global(Vector3(1.6, 0, 0)))
	check(absf(wide.to_local(moved).x - 4.0) < 0.2, "Wide bevel ramp %s" % moved)
	var ramp_plane := PlaneMesh.new()
	ramp_plane.size = Vector2(8, 18)
	ramp_plane.subdivide_width = 7
	var st := SurfaceTool.new()
	for height in [0.0, -2.0]:
		st.append_from(ramp_plane, 0, Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(4, height, 0)))
	var faces := preload("res://scripts/maps/oasis_faces.gd").new(st.commit(), wide.global_transform)
	wide.get_child(0).set_meta("oasis_faces", faces)
	var space := map.get_world_3d().direct_space_state
	for sample in [Vector3(4,0,-4), Vector3(0.55,0,2), Vector3(0.7,0,5)]:
		var seed := wide.to_global(sample)
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(seed + Vector3.UP, seed - Vector3.UP))
		var local := wide.to_local(Layout._supply_center(space, ground))
		check(absf(local.x - 4) < 0.02 and absf(local.z - sample.z) < 0.02, "Split ramp %s" % local)
	wide.free()
	ramp.free()
	var entries := Layout.generate(map)
	check(entries.size() == 42, "Layout size %d" % entries.size())
	check(entries.filter(func(row): return row[0] == "fullshield").size() == 1, "One full shield on the generated layout")
	var arena := Arena.new()
	map.add_child(arena)
	arena.build(entries)
	check(arena.bodies.size() == 14 and arena.items.size() == 28, "Mixed props and pickups")
	arena.queue_free()
	await physics_frame
	var imported := Layout.generate(map, {
		"items": [["rail", [4,1,2], 0.8], ["detonator", [5,1,2], 0.8], ["rifle", [6,1,2], 0.8]],
		"racks": [[[5,0.8,2], 0.0, 4.0, 0.8, 1.2]]
	})
	arena = Arena.new()
	map.add_child(arena)
	arena.build(imported)
	check(arena.items.size() == 28, "Replace generated items and reserve missing guns")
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
	pawn.shields = 8
	pawn.collect_supply("fullshield", 0)
	check(pawn.shields == 100 and pawn.health == 60, "Full shield")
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
