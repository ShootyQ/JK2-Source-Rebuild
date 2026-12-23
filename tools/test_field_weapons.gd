extends SceneTree

var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var pawn = preload("res://scenes/player/jk_player.tscn").instantiate()
	pawn.name = "1"
	const Visual := preload("res://scripts/weapons/blaster_visual.gd")
	check(Visual._field_models.is_empty(), "No field models during scene parsing")
	world.add_child(pawn)
	check(Visual._field_models.size() == 2, "Hand models shared across player views")
	pawn.set_physics_process(false)
	var kit = pawn._arsenal
	var arena := preload("res://scripts/maps/oasis_interactions.gd").new()
	world.add_child(arena)
	arena.build([["sequencer", Vector3(3,1,-4)], ["repeater", Vector3(-3,1,-4)]])
	check(Visual._field_models.size() == 3, "Stack loaded on pickup creation")
	var stack = arena.items[0]
	var gun = arena.items[1]
	check(stack._display.get_child(0).scene_file_path == "res://SequencerPickup.glb", "Stack visual")
	pawn.sequencers = 29
	stack.force_pull(pawn)
	check(pawn.sequencers == 30 and not stack.active and stack.timer == arena.ammo_respawn, "Stack caps and respawns")
	pawn.missing_weapons = 1 << 10
	pawn.power_cells = 0
	gun.force_pull(pawn)
	check(pawn.has_weapon(10) and pawn.power_cells == 24 and gun.timer == arena.weapon_respawn, "Repeater and power pickup")
	for slot in [9, 10]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_9 if slot == 9 else KEY_0
		key.keycode = key.physical_keycode
		key.pressed = true
		check(key.is_action_pressed("weapon_sequencer" if slot == 9 else "weapon_repeater"), "Key %d" % slot)
		pawn._sync_weapon.rpc(slot)
		pawn._update_hud(false)
		check(pawn.jk_hud.force_info.counts[slot-1] == (30 if slot == 9 else 24), "HUD count")
		var path := "res://onesequencer.glb" if slot == 9 else "res://RailGun (2).glb"
		for parts in [pawn._fp_blasters, pawn._tp_blasters]:
			check(parts[slot].root.get_node("ModelPivot").get_child(0).scene_file_path == path, "Held model")
	kit.fire(false)
	check(pawn.power_cells == 23, "Single shot")
	kit._repeater_tick = 0
	pawn._fire_cooldown = 0
	kit.fire(true)
	check(pawn.power_cells == 20 and get_nodes_in_group("force_projectile").size() == 4, "Triple shot")
	var bolts := get_nodes_in_group("force_projectile")
	if bolts.size() == 4:
		var a: Vector3 = bolts[1].velocity
		var b: Vector3 = bolts[2].velocity
		var c: Vector3 = bolts[3].velocity
		check(absf((a-b).cross(c-b).dot(a.normalized())) > 1, "Triangular spread")
	pawn._sync_weapon.rpc(9)
	var eye: Vector3 = pawn.head.global_position
	kit._ready_at = 0
	pawn._fire_cooldown = 0
	kit.fire(false)
	check(kit.notice() == "NO SURFACE IN REACH" and pawn._fire_cooldown == 0, "Rejected click gives feedback without cooldown")
	check(kit.mines.is_empty() and pawn.sequencers == 30, "No surface, no cost")
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(8, 0.2, 8)
	floor_body.add_child(shape)
	floor_body.position.y = -0.1
	world.add_child(floor_body)
	await physics_frame
	await physics_frame
	kit._request.rpc_id(1, 9, true, eye, Vector3.FORWARD, pawn._force._life)
	check(kit.mines.size() == 1 and pawn.sequencers == 29, "Placement cost")
	if kit.mines.has(1):
		var model = kit.mines[1].model
		check(model.scene_file_path == "res://onesequencer.glb" and absf(model.global_position.y - 0.061) < 0.003, "Flat base")
		check(model.global_position.z < -1.0 and kit.notice().begins_with("PROXIMITY"), "Level aim lays charge ahead")
		kit._ready_at = 0
		kit._request.rpc_id(1, 9, true, eye, Vector3.FORWARD, pawn._force._life)
		check(kit.notice() == "CHARGE ALREADY HERE" and pawn.sequencers == 29, "Overlap rejection")
		pawn.position.x = 3
		kit._physics_process(2.0)
		check(kit.mines.size() == 1 and absf(model.global_position.x) < 0.01, "Armed and stationary")
		pawn.position.x = 0
		kit._physics_process(0.1)
		check(kit.mines.is_empty() and pawn.health + pawn.shields < 200, "Proximity damage")
	var loot: Dictionary = pawn.pack_contents()
	check(loot.sequencer == 29 and (loot.guns & (1 << 10)) != 0, "Backpack contents")
	floor_body.position = eye + Vector3.FORWARD * 2
	floor_body.rotation.x = PI / 2
	await physics_frame
	await physics_frame
	kit._ready_at = 0
	pawn._fire_cooldown = 0
	pawn.is_third_person = false
	pawn._apply_camera_mode()
	await physics_frame
	kit.fire(false)
	check(kit.mines.has(2), "Timed wall placement")
	if kit.mines.has(2):
		var normal: Vector3 = kit.mines[2].model.global_basis.y
		check(normal.is_equal_approx(Vector3.BACK), "Wall alignment")
		kit._physics_process(2.8)
		check(kit.mines.has(2), "Timer waits")
		kit._physics_process(0.25)
		check(kit.mines.is_empty(), "Timed charge cleanup")
	world.queue_free()
	await process_frame
	if not failed:
		print("PASS: Sequencer and Repeater pickups, views, HUD, firing, placement and loot")
	quit(int(failed))
