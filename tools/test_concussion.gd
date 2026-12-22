extends SceneTree

const Audio := preload("res://scripts/audio/jk_audio.gd")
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
	var voice = pawn._arena_audio.channels.get("weapon")
	check(voice != null and voice.stream == Audio.load_wav("concuss5.wav") and voice.playing, "Primary voice")
	var impacts := []
	for child in pawn.get_children():
		if child is AudioStreamPlayer3D and child.stream == Audio.load_wav("expl_09.wav"):
			impacts.append(child.get_instance_id())
			check(absf(child.global_position.z + 2.0) < 0.05 and child.bus == &"SFX", "Impact at wall")
	check(impacts.size() == 1, "One spatial impact")
	check(pawn.power_cells == 4 and pawn.health + pawn.shields < before, "Primary splash and cost")
	rifle._request.rpc_id(1, pawn.head.global_position, Vector3(0,1,-3), false, pawn._force._life)
	check(pawn.power_cells == 4, "Server cooldown")
	for frame in 60:
		await process_frame
		if rifle.has_node("IonBurst"):
			break
	check(rifle.has_node("IonBurst") and rifle.has_node("ShockFront"), "Blue burst and shock front")
	var shell = rifle.get_node_or_null("IonShell")
	check(shell != null and shell.mesh is SphereMesh, "Primary 3D shock shell")
	check(rifle.find_children("Plasma*", "MeshInstance3D", false, false).size() == 7, "Seven expanding plasma lobes")
	rifle._ready_at = 0
	pawn._fire_cooldown = 0
	before = pawn.health + pawn.shields
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	check(click.is_action_pressed("secondary_attack"), "Middle-click binding")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if DisplayServer.get_name() != "headless":
		pawn._unhandled_input(click)
	else:
		rifle.fire(true) # Headless displays cannot capture the pointer.
	var alt = pawn._arena_audio.channels.get("concussion_alt")
	var pressure = pawn._arena_audio.channels.get("pressure")
	check(alt != null and alt.stream == Audio.load_wav(pawn._arena_audio._secondary_sound) and alt.playing, "Focused voice")
	check(pressure == null and alt.bus == &"SFX", "One unlayered secondary sound")
	check(pawn.power_cells == 0 and pawn.health + pawn.shields == before, "Focused shot has no splash")
	check(rifle.find_children("PressureWave*", "MeshInstance3D", false, false).size() == 6, "Six safety waves")
	for child in pawn.get_children():
		if child is AudioStreamPlayer3D and child.stream == Audio.load_wav("expl_09.wav"):
			check(child.get_instance_id() in impacts, "No new impact sound on safety fire")
	await create_timer(0.12).timeout
	check(rifle.find_children("IonBurst*", "MeshInstance3D", false, false).size() == 1, "No safety blast")
	await process_frame
	await process_frame
	check(rifle.get_node("Plasma1").global_position.z > -1.65, "Blast travels away from wall")
	check(rifle.find_children("IonShell*", "MeshInstance3D", false, false).size() == 1, "No secondary shell")
	pawn.missing_weapons = 1 << 8
	pawn.collect_supply("concussion", 0)
	check(pawn.has_weapon(8) and pawn.power_cells == 24 and pawn.pack_contents().guns & (1 << 8), "Rifle pickup and pack")
	await create_timer(2.5).timeout
	check(rifle.get_child_count() == 0, "Beam and wave cleanup")
	world.queue_free()
	await process_frame
	await process_frame
	if not failed:
		print("PASS: concussion views, fire modes, cooldown, supply, loot and effect cleanup")
	quit(1 if failed else 0)
