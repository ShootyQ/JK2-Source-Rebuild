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
	key.keycode = KEY_8
	key.physical_keycode = KEY_8
	key.pressed = true
	check(key.is_action_pressed("weapon_concussion"), "Slot eight binding")
	pawn._sync_weapon.rpc(8)
	var rifle = pawn._conc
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
	check(pawn.current_weapon == 8 and pawn._fp_blasters.has(8) and pawn._tp_blasters.has(8), "Both rifle views")
	var before: float = pawn.health + pawn.shields
	pawn.power_cells = 8
	rifle.fire(false)
	check(pawn.power_cells == 4 and pawn.health + pawn.shields < before, "Primary splash and cost")
	rifle._request.rpc_id(1, pawn.head.global_position, Vector3(0,1,-3), false, pawn._force._life)
	check(pawn.power_cells == 4, "Server cooldown")
	rifle._ready_at = 0
	pawn._fire_cooldown = 0
	before = pawn.health + pawn.shields
	rifle.fire(true)
	check(pawn.power_cells == 0 and pawn.health + pawn.shields == before, "Focused shot has no splash")
	pawn.missing_weapons = 1 << 8
	pawn.collect_supply("concussion", 0)
	check(pawn.has_weapon(8) and pawn.power_cells == 24 and pawn.pack_contents().guns & (1 << 8), "Rifle pickup and pack")
	await create_timer(1.5).timeout
	check(rifle.get_child_count() == 0, "Beam and wave cleanup")
	if not failed:
		print("PASS: concussion views, fire modes, cooldown, supply, loot and effect cleanup")
	quit(1 if failed else 0)
