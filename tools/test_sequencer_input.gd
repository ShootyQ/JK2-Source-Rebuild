# Run with a display and --max-fps 60. The server cooldown uses real time.
extends SceneTree

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: mouse capture requires a display")
		quit()
		return
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(16,0.2,16)
	floor_body.add_child(shape)
	floor_body.position.y = -0.1
	world.add_child(floor_body)
	var pawn = preload("res://scenes/player/jk_player.tscn").instantiate()
	pawn.name = "1"
	world.add_child(pawn)
	await physics_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var key := InputEventKey.new()
	key.physical_keycode = KEY_9
	key.keycode = KEY_9
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)
	await create_timer(0.65).timeout
	check(pawn.current_weapon == 9 and pawn._swap_state == 0, "Slot 9 draw")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	await physics_frame
	check(pawn.sequencers == 2 and pawn._arsenal.mines.size() == 1, "Level left click")
	click.pressed = false
	root.push_input(click)
	await create_timer(0.8).timeout
	# A fixed simulation step can advance faster than the server clock.
	while Time.get_ticks_msec() < pawn._arsenal._ready_at:
		await process_frame
	pawn.head.rotation.x = -1.2
	click.pressed = true
	click.button_index = MOUSE_BUTTON_MIDDLE
	root.push_input(click)
	await physics_frame
	check(pawn.sequencers == 1 and pawn._arsenal.mines.size() == 2, "Downward middle click")
	await create_timer(1.75).timeout
	check(pawn._arsenal.mines.has(1) and not pawn._arsenal.mines.has(2), "Proximity triggers first")
	await create_timer(0.8).timeout
	check(pawn._arsenal.mines.is_empty(), "Timed blast")
	world.queue_free()
	await process_frame
	if failures == 0:
		print("PASS: Sequencer slot, mouse input and both detonations")
	quit(int(failures > 0))
