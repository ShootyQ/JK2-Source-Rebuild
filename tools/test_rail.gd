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
	world.add_child(pawn)
	pawn.set_physics_process(false)
	var key := InputEventKey.new()
	key.keycode = KEY_5
	key.physical_keycode = KEY_5
	key.pressed = true
	check(key.is_action_pressed("weapon_rail"), "Slot five binding")
	pawn._sync_weapon.rpc(5)
	var launcher = pawn._rail
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 8, 0.04)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0, 1, -2)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	check(pawn.current_weapon == 5 and pawn._fp_blasters.has(5) and pawn._tp_blasters.has(5), "Both launcher views")
	var before: float = pawn.health + pawn.shields
	launcher.fire(false)
	var first = launcher.shots[1]
	check(is_equal_approx(first.velocity.length(), 24.0), "Reduced travel speed")
	check(first.get_child(0).scale.is_equal_approx(Vector3.ONE * 2), "Large visual")
	var smoke: CPUParticles3D = first.trail
	check(smoke.emitting and not smoke.local_coords, "World-space smoke")
	check(launcher.shots.size() == 1 and pawn.rail_charges == 2, "Launch costs one")
	launcher._request.rpc_id(1, pawn.head.global_position, Vector3(0,1,-3), false, pawn._force._life)
	check(pawn.rail_charges == 2, "Host cooldown")
	for i in 8:
		await physics_frame
	check(launcher.shots.is_empty() and pawn.health + pawn.shields < before and pawn.velocity.z > 0, "Impact splash and self push")
	check(is_instance_valid(smoke) and not smoke.emitting, "Residual smoke after blast")
	launcher._ready_at = 0
	pawn._fire_cooldown = 0
	launcher.fire(true)
	for i in 8:
		await physics_frame
	var shot = launcher.shots.get(2)
	check(shot != null and shot.attached and shot.remaining > 2.5, "Secondary sticks on impact")
	if shot:
		check(shot.trail == null, "Smoke stops at attachment")
		shot.remaining = 0.005
		await physics_frame
		await physics_frame
		check(launcher.shots.is_empty(), "Fuse expires")
	pawn.rail_charges = 0
	launcher._ready_at = 0
	launcher._request.rpc_id(1, pawn.head.global_position, Vector3(0,1,-3), false, pawn._force._life)
	check(launcher.shots.is_empty(), "Dry fire")
	pawn.missing_weapons = 1 << 5
	pawn.collect_supply("detonator", 0)
	check(pawn.has_weapon(5) and pawn.rail_charges == 3 and pawn.pack_contents().guns & (1 << 5), "Rack and loot")
	pawn.grenades = 9
	pawn.collect_supply("thermal", 0)
	check(pawn.grenades == 10, "Belt respects cap")
	await create_timer(3.4).timeout
	check(not is_instance_valid(smoke), "Smoke cleanup")
	if not failed:
		print("PASS: rail visuals, impacts, sticky fuse, ammo, belt, cooldown, loot")
	quit(1 if failed else 0)
