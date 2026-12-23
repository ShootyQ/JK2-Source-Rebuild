extends SceneTree

const Bow := preload("res://scripts/weapons/crossbow.gd")
var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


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
	key.physical_keycode = KEY_4
	key.keycode = KEY_4
	key.pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	check(key.is_action_pressed("weapon_crossbow") and click.is_action_pressed("secondary_attack") and not click.is_action_pressed("aim_ads"), "Controls")
	check(Bow.count_for(349, 24) == 1 and Bow.count_for(350, 24) == 3 and Bow.count_for(700, 24) == 5 and Bow.count_for(999, 4) == 3, "Thresholds")
	pawn._sync_saber_swing.rpc(2)
	check(pawn._attack_timer == 0.9 and pawn._swing_combo == 2, "Heavy attack")
	pawn._sync_weapon.rpc(4)
	check(pawn._fp_blasters[4].root.get_node("ModelPivot").get_child(0).mesh.get_surface_count() > 0 and pawn._tp_blasters.has(4), "Crossbow mesh")
	var bow = pawn._bow
	pawn.power_cells = 0
	bow.begin()
	bow.release(true)
	check(bow.started < 0 and get_nodes_in_group("force_projectile").is_empty(), "Empty cell lockout")
	pawn.power_cells = 24
	bow.begin()
	var voice: AudioStreamPlayer = pawn._arena_audio.channels.charge
	check(voice.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Charge loop enabled")
	await create_timer(1.3).timeout
	check(voice.playing and bow.count() == 5, "Hold beyond full charge")
	bow.release(false)
	check(not voice.playing, "Release stops charge loop")
	var shots := get_nodes_in_group("force_projectile")
	check(shots.size() == 5 and pawn.power_cells == 19 and pawn.ammo == 150, "Charged spread")
	if shots.size() == 5:
		check(shots[0].wall_bounces == 0, "Primary does not bounce")
		check(shots[0].velocity.normalized().dot(shots[4].velocity.normalized()) < 0.99, "Fan")
	for shot in shots:
		shot.free()
	bow.reset()
	pawn._fire_cooldown = 0
	bow.release(true)
	shots = get_nodes_in_group("force_projectile")
	check(shots.size() == 1 and pawn.power_cells == 18, "Alternate fire")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position = Vector3(5, 1, -2)
	world.add_child(wall)
	if shots.size() == 1:
		var bolt = shots[0]
		bolt.set_physics_process(false)
		bolt.position = Vector3(5,1,0)
		bolt.velocity = Vector3.FORWARD * 72
		await physics_frame
		await physics_frame
		bolt._physics_process(0.04)
		check(bolt.velocity.z > 0 and bolt.wall_bounces == 3, "Ricochet")
		# The shipped maps use CSG collision, unlike the imported Oasis trimesh.
		var cavern := preload("res://scenes/maps/test_cavern.tscn").instantiate()
		world.add_child(cavern)
		await process_frame
		await physics_frame
		await physics_frame
		for remaining in [2, 1, 0]:
			bolt.position = Vector3(10, 8, 1)
			bolt.velocity = Vector3.RIGHT * 72
			bolt._physics_process(0.03)
			check(bolt.velocity.x < 0 and bolt.wall_bounces == remaining and not bolt.is_queued_for_deletion(), "Cavern wall bounce")
		bolt.position = Vector3(10, 8, 1)
		bolt.velocity = Vector3.RIGHT * 72
		bolt._physics_process(0.03)
		check(bolt.is_queued_for_deletion(), "Stop after four bounces")
	pawn._fire_cooldown = 0
	bow.reset()
	bow.begin()
	pawn._select_weapon(2)
	check(bow.started < 0 and not voice.playing and pawn.power_cells == 18, "Cancel")
	bow.reset()
	pawn._fire_cooldown = 0
	pawn._force.blinded_timer = 1
	bow.begin()
	check(bow.started < 0, "Blind charge lockout")
	pawn._force.blinded_timer = 0
	pawn._sync_inventory(1 << 4, 1)
	check(not pawn.has_weapon(4) and not (pawn.pack_contents().guns & 16), "Disarmed pack")
	pawn.collect_supply("crossbow", 20)
	check(pawn.has_weapon(4) and pawn.power_cells == 42 and (pawn.pack_contents().guns & 16) != 0, "Crossbow pickup")
	world.queue_free()
	await create_timer(0.4).timeout
	if not failed:
		print("PASS: crossbow controls, heavy swing, model, charge, spread, bounce, inventory")
	quit(1 if failed else 0)
