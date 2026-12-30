# godot --headless --script tools/test_force_network.gd
# Two ENet peers in one tree. Step the Force clocks explicitly for exact comparisons.
extends SceneTree

const PLAYER := preload("res://scenes/player/jk_player.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func spawn(parent: Node, id: int, powers: Dictionary) -> Node:
	var pawn := PLAYER.instantiate()
	pawn.name = str(id)
	pawn.force_rank = 8
	pawn.force_powers = powers
	# Spawn manually without the lobby spawner. Avoid sending movement before
	# the other subtree exists, and keep the real player collision shapes.
	pawn.get_node("MultiplayerSynchronizer").free()
	if id != 1:
		pawn.position.z = -6
		pawn.rotation.y = PI
	parent.add_child(pawn)
	pawn.set_physics_process(false)
	pawn.set_process(false)
	# Only server replicas belong in this shared physics world's target list.
	if not pawn.multiplayer.is_server():
		pawn.remove_from_group("players")
		pawn.collision_layer = 0
		pawn.collision_mask = 0
	return pawn


func settle() -> void:
	for i in 6:
		await physics_frame


func run() -> void:
	var server := ENetMultiplayerPeer.new()
	var client := ENetMultiplayerPeer.new()
	server.set_bind_ip("127.0.0.1")
	if server.create_server(0) != OK:
		quit(1)
		return
	var arena := Node3D.new()
	var replica := Node3D.new()
	root.add_child(arena)
	root.add_child(replica)
	var remote := SceneMultiplayer.new()
	var authority := SceneMultiplayer.new()
	set_multiplayer(authority, arena.get_path())
	set_multiplayer(remote, replica.get_path())
	authority.multiplayer_peer = server
	var host = spawn(arena, 1, {"pull": 4, "lightning": 4, "speed": 4, "grip": 4, "throw": 4, "destruction": 4})
	host._force.cast_power("speed")
	if client.create_client("127.0.0.1", server.host.get_local_port()) != OK:
		quit(1)
		return
	remote.multiplayer_peer = client
	for i in 180:
		await physics_frame
		if remote.get_unique_id() in authority.get_peers():
			break
	var id := remote.get_unique_id()
	if not id in authority.get_peers():
		push_error("ENet connection timed out")
		quit(1)
		return
	var light := {"absorb": 4, "healing": 4, "blinding": 4, "speed": 4, "persuasion": 4, "jump": 4}
	var guest = spawn(arena, id, light)
	var observer = spawn(replica, 1, host.force_powers)
	var local = spawn(replica, id, light)
	await settle()
	check(guest._force.stars("protection") == 4 and local._force.equipped_list.has("protection"), "Light bonus")
	check(host._force.stars("deadly_sight") == 4 and observer._force.equipped_list.has("deadly_sight"), "Dark bonus")
	check(observer._force.speed_timer == 15.5 and observer.force_mana == 380, "Late join missed Speed")
	check(not observer._arena_audio.channels.has("force"), "No late join cast replay")
	observer._force._request_cast.rpc_id(1, "pull", 1, 0, id, 0)
	local._force._request_cast.rpc_id(1, "grip", 1, 0, 1, 0)
	await settle()
	host._force.tick(0.0)
	guest._force.tick(0.0)
	check(host.force_mana == 380 and guest.force_mana == 400, "Invalid caster or build")
	check(not host._force.cast_power("pull", id, 0) and host.force_mana == 380, "Saber immunity")
	local._sync_weapon.rpc(3)
	await settle()
	check(host._force.cast_power("pull", id, 0), "Disarm failed")
	await settle()
	local._select_weapon(3)
	check(host.has_node("ForcePull") and observer.has_node("ForcePull"), "Replicated Pull")
	if observer.has_node("ForcePull"):
		var pivot := observer.get_node("ForcePull").get_child(0)
		check(not pivot.find_children("*", "MeshInstance3D", true, false).is_empty(), "Disarmed weapon visual")
		check(pivot.find_children("*", "CollisionObject3D", true, false).is_empty(), "Visual only")
	check(not local.has_weapon(3) and not guest.has_weapon(3) and local._swap_state == 0, "Disarmed inventory")
	check(local.current_weapon == 1 and guest.current_weapon == 1 and local.velocity == Vector3.ZERO, "Disarm without yank")
	local._sync_weapon.rpc(2)
	await settle()
	local._force.cast_power("absorb")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(guest.force_mana == 200 and local._force.absorb_timer == 20, "Remote Absorb")
	check(local._arena_audio.channels.get("force") is AudioStreamPlayer and guest._arena_audio.channels.get("force") is AudioStreamPlayer3D, "Cast sound on owner and host")
	host._force.cast_power("lightning")
	await settle()
	check(guest.force_mana == 213 and local.force_mana == 213 and local.health == 100, "Absorb refund")
	check(guest._force._light_fx.intake_left > 0 and local._force._light_fx.intake_left > 0, "Absorb effect on both peers")
	check(not host._force.cast_power("lightning"), "Lightning rate")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(5, 5, 1)
	wall.add_child(shape)
	wall.position.z = -3
	arena.add_child(wall)
	await settle()
	host._force.tick(0.5)
	check(not host._force.cast_power("pull", id, 0) and guest.has_weapon(2), "Absorb should block Pull")
	host._force.cast_power("lightning")
	await settle()
	check(guest.force_mana == 213, "Lightning passed through cover")
	check(not host._force.cast_power("grip", id, 0) and host.force_mana == 337, "Covered Grip charged Force")
	local._force.cast_power("blinding", 1, 0)
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(guest.force_mana == 213 and host._force.blinded_timer == 0, "Client bypassed cover")
	wall.free()
	await settle()
	check(host._force.cast_power("grip", id, 0), "Grip before Blind")
	await settle()
	check(local._force.is_gripped() and guest._force.is_gripped(), "Absorb still allows immobilization")
	check(local._force._dark_fx.struggling and guest._force._dark_fx.struggling, "Replicated struggle")
	check(observer._force._remote_grip == guest._force.gripped_timer and observer._force._remote_cooldown > 0, "Grip and cooldown display")
	local._force.cast_power("blinding", 1, 0)
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(observer._force.blinded_timer == 16 and host._force.blinded_timer == 16, "Remote Blind")
	check(not local._force.is_gripped() and not guest._force.is_gripped(), "Blind must interrupt outgoing Grip")
	check(not local._force._dark_fx.struggling and not guest._force._dark_fx.struggling, "Grip visual clears on both peers")
	check(observer._force._remote_grip == 0, "Interrupted Grip HUD timer")
	check(not host._force.cast_power("lightning"), "Blind blocks Lightning")
	local._force._request_cast.rpc_id(1, "blinding", 3, 0, 1, 0)
	await settle()
	guest._force.tick(1.0)
	check(guest.force_mana == 117, "Replay or regeneration")
	local._force._serial = 4  # Count the manually submitted request in the owner sequence.
	local._force._request_cast.rpc_id(1, "healing", 4, 0)
	await settle()
	guest._force.tick(0.0)
	check(guest.force_mana == 117, "Insufficient energy")
	guest.take_damage(1000)
	await settle()
	check(local.is_dead and local._force.absorb_timer == 0, "Death cleanup")
	guest._rpc_respawn.rpc(Vector3.ZERO, Vector3.ZERO)
	await settle()
	check(not local.is_dead and local.force_mana == 400 and local.has_weapon(3), "Respawn")
	local._force._request_cast.rpc_id(1, "speed", 5, 0)
	await settle()
	guest._force.tick(0.0)
	check(guest.force_mana == 400, "Previous-life request")
	guest.take_damage(80)
	await settle()
	local._force.cast_power("healing")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(guest.health == 100 and local.health == 100 and local.force_mana == 200, "Remote heal")
	check(local._force._heal_flash > 0, "Remote heal feedback")
	check(local._force.cast_power("speed") and local._force.speed_timer > 0, "Speed prediction")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(local._force.speed_timer == 0 and local.force_mana == 200, "Cooldown must correct prediction")
	guest._force.tick(0.5)
	local._force.cast_power("speed")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(guest._force.speed_timer == 15.5 and local.force_mana == 182, "Speed confirmation")
	guest.is_in_water = true
	guest._water_surface_y = 1.0
	local._force.cast_power("jump")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(local.force_mana == 162 and local.velocity.y > 27, "Remote breach")
	check(local.has_node("ForceBreach") and guest.has_node("ForceBreach"), "Replicated breach")
	check(local._force._launch_flash > 0 and guest._force._launch_flash == 0, "Local launch lens")
	guest.is_in_water = false
	local._force._report_impact.rpc_id(1, 26.0, -1.0, local._force._life)
	await settle()
	check(guest.health < 100 and guest.health == local.health, "Remote ceiling damage")
	local._force.cast_power("protection")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(local.force_mana == 0 and local._force.protection_timer == 50 and local._force.protection_shields == 200, "Partial-cost Protection")
	var hp: float = guest.health
	guest.take_damage(200, 1, "Lightsaber")
	await settle()
	check(local._force.protection_shields == 0 and guest.health == hp, "Remote shield depletion")
	guest.take_damage(50, 1, "E-11 Rifle")
	check(guest.health == hp and guest._force.deflects_blaster(), "Bolt after depletion")
	guest._force.tick(50.0)
	await settle()
	check(not local._force.deflects_blaster(), "Protection expired")
	guest._force.tick(13.0)
	await settle()
	local._force.cast_power("persuasion")
	await settle()
	guest._force.tick(0.0)
	await settle()
	check(not guest.visible and local.visible and local._force.persuasion_timer == 40, "Persuasion viewer split")
	host._force.seeing_timer = 1
	guest._force.tick(0.0)
	check(guest.visible, "Seeing reveals opponent")
	host._force.tick(17.0)
	guest.position = Vector3(0, 0, -9)
	guest._force.tick(41.0)
	await settle()
	local.velocity = Vector3.ZERO
	var before: float = guest.health + guest.shields
	check(host._force.cast_power("destruction"), "Launch Destruction")
	check(guest.health + guest.shields == before, "No hitscan damage")
	await settle()
	check(observer._force._orbs.size() == 1, "Remote orb")
	for frame in 25:
		await physics_frame
	check(observer._force._orbs.is_empty() and host._force._orbs.is_empty(), "Impact cleanup")
	check(guest.health + guest.shields == before - 80 and guest.health == local.health, "Single projectile hit")
	check(local.velocity.z < -5 and local.velocity.y > 0, "Owner knockback")
	var world := preload("res://scripts/maps/oasis_interactions.gd").new()
	var mirror := preload("res://scripts/maps/oasis_interactions.gd").new()
	world.name = "Props"
	mirror.name = "Props"
	arena.add_child(world)
	world.ammo_respawn = 1.0
	var grid_site := ["ramp_grid",guest.head.global_position + Vector3.LEFT*1.6,Vector3.RIGHT,
		PackedVector3Array([Vector3(10,1,0),Vector3(16,1,0),Vector3(10,2,3),Vector3(16,2,3),Vector3(10,3,6),Vector3(16,3,6)])]
	world.build([grid_site,["rack",Vector3(0,0.7,-5),0.0,4.0,0.8,1.2],["power",Vector3(0,1,-5)],["rail",Vector3(1,1,-5)],["energy",Vector3(-1,1,-5)],["scrap",Vector3(8,3,-4)],["pack",Vector3(20,1,0),true]])
	world.grid._pulse(true)
	world.bodies[0].gravity_scale = 0
	world.items[2].force_pull(guest)
	var bag := world.items[3]
	bag.loot = {"skin":"bubbles","guns":4,"energy":17,"power":12,"rail":2,"thermal":1}
	bag.active = true
	bag.timer = 25.0
	world.publish_item(bag)
	replica.add_child(mirror)
	await settle()
	await settle()
	check(mirror.grid != null and mirror.grid.powered, "Late peer gets armed ramp")
	world.grid.lockout = 0
	mirror.grid.request.rpc_id(1)
	await settle()
	await settle()
	check(not world.grid.powered and not mirror.grid.powered, "Peer toggles ramp off")
	check(mirror.items.size() == 4 and not mirror.items[2].active and local.ammo == 170, "Late pickup snapshot")
	check(mirror.items[3].loot == bag.loot and mirror.items[3].visible, "Late peer sees correct pack")
	for pawn in [guest,local]:
		pawn.position.z = -9
		pawn.rotation.y = PI
		pawn.force_powers.pull = 4
		pawn._force._rebuild_equipped_list()
	local._force.cast_power("pull", -1, 0)
	await settle()
	guest._force.tick(0)
	await settle()
	check(guest.power_cells == 48 and local.power_cells == 48 and not mirror.items[0].active, "Owner Pull collection")
	world.items[1].force_pull(guest)
	world.items[1].force_pull(guest)
	world.bodies[0].launch_at(Vector3(8,3,-12),1)
	await settle()
	await settle()
	check(local.rail_charges == 6 and guest.rail_charges == 6, "Single rail pack")
	check(mirror.bodies[0].position.z < -4.1, "Replicated launch")
	world.bodies[0].sleeping = true
	for i in 65:
		await physics_frame
	check(mirror.bodies[0].global_position.distance_to(world.bodies[0].global_position) < 0.05, "Final rest pose")
	check(mirror.items[0].active and mirror.items[0].get_meta("pull_version") == 2, "Replicated respawn")
	check(not host._force.cast_power("pull", -1, 0), "Stale item version")
	var original_energy: int = host.ammo
	guest.missing_weapons = 1 << 2
	local.missing_weapons = 1 << 2
	bag.force_pull(guest)
	bag.force_pull(host)
	await settle()
	check(host.ammo == original_energy and guest.ammo == 187 and local.ammo == 187, "Only first peer gets pack")
	check(local.has_weapon(2) and local.power_cells == 60 and local.rail_charges == 8 and local.grenades == guest.grenades, "Loot synchronized")
	check(not mirror.items[3].visible and mirror.items[3].loot.is_empty(), "Claim replicated")
	local._sync_weapon.rpc(4)
	local._bow.begin()
	local._bow.release(false)
	await settle()
	check(guest.current_weapon == 4 and guest.power_cells == 59 and local.power_cells == 59, "Server-confirmed crossbow shot")
	guest.disarm_to(host)
	await settle()
	check(not local.has_weapon(4) and not guest.has_weapon(4) and local.current_weapon == 1, "Crossbow disarm")
	guest._rpc_sync_vitals.rpc(55, 0, false)
	guest.collect_supply("bacta", 0)
	await settle()
	check(local.bacta == 1 and local.health == 55, "Guest tank pickup")
	local._request_bacta.rpc_id(1, local._force._life)
	local._request_bacta.rpc_id(1, local._force._life)
	await settle()
	check(local.bacta == 0 and guest.bacta == 0 and guest.health == 85 and local.health == 85, "Single host-confirmed Bacta use")
	host.position = Vector3(0, 0, -4)
	host._rpc_sync_vitals.rpc(100, 100, false)
	local._sync_weapon.rpc(5)
	await settle()
	var origin: Vector3 = guest.global_position + Vector3.UP
	var aim: Vector3 = host.global_position + Vector3.UP
	local._rail._request.rpc_id(1, origin, aim, true, local._force._life)
	local._rail._request.rpc_id(1, origin, aim, true, local._force._life)
	for frame in 20:
		await physics_frame
	check(local.rail_charges == 7 and guest.rail_charges == 7, "One confirmed charge")
	var shot = guest._rail.shots.get(1)
	check(shot != null and shot.target == host and local._rail.shots.has(1), "Sticky replicated")
	if shot:
		host.position.x += 2.0
		shot.remaining = 0.01
		await settle()
		check(guest._rail.shots.is_empty() and local._rail.shots.is_empty(), "Charge removed on both peers")
		check(host.health + host.shields == 100 and observer.shields == host.shields, "One moving target hit")
	guest.disarm_to(host)
	await settle()
	check(not local.has_weapon(5) and local.current_weapon == 1, "Rail disarm")
	host._rpc_sync_vitals.rpc(100, 100, false)
	local._sync_weapon.rpc(8)
	await settle()
	aim = host.global_position + Vector3.UP
	var cells: int = guest.power_cells
	for i in 2:
		local._conc._request.rpc_id(1, origin, aim, true, local._force._life)
	await settle()
	check(guest.power_cells == cells - 4 and local.power_cells == guest.power_cells, "One confirmed concussion shot")
	check(host.health + host.shields == 100 and observer.shields == host.shields, "Focused hit replicated")
	guest.disarm_to(host)
	await settle()
	check(not local.has_weapon(8) and local.current_weapon == 1, "Concussion disarm")
	local._sync_weapon.rpc(10)
	await settle()
	cells = guest.power_cells
	for i in 2:
		local._arsenal._request.rpc_id(1, 10, true, origin, Vector3.UP, local._force._life)
	await settle()
	check(guest.power_cells == cells - 3 and local.power_cells == guest.power_cells, "One confirmed Repeater volley")
	var slab := StaticBody3D.new()
	var slab_shape := CollisionShape3D.new()
	slab_shape.shape = BoxShape3D.new()
	slab_shape.shape.size = Vector3(4, 0.1, 4)
	slab.add_child(slab_shape)
	arena.add_child(slab)
	slab.global_position = guest.global_position - Vector3.UP * 0.05
	local._sync_weapon.rpc(9)
	await settle()
	guest._arsenal._ready_at = 0
	local._arsenal._request.rpc_id(1, 9, true, origin, Vector3.FORWARD, local._force._life)
	await settle()
	check(guest.sequencers == 2 and local.sequencers == 2, "One confirmed placement")
	check(guest._arsenal.mines.size() == 1 and local._arsenal.mines.size() == 1, "Placed charge replicated")
	guest._arsenal._ready_at = 0
	local._arsenal._request.rpc_id(1, 9, true, origin, Vector3.FORWARD, local._force._life)
	await settle()
	check(local._arsenal.notice() == "CHARGE ALREADY HERE" and guest.sequencers == 2, "Owner receives placement rejection")
	guest._arsenal._finish.rpc(1, false)
	await settle()
	check(local._arsenal.mines.is_empty(), "Remote charge cleanup")
	arena.free()
	replica.free()
	client.close()
	server.close()
	await create_timer(0.4).timeout
	if failures == 0:
		print("PASS: Force ENet authority, late join, movement, costs, effects and respawn")
	quit(1 if failures else 0)
