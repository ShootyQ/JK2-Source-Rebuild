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
	pawn.missing_weapons = 0
	pawn.power_cells = 100
	pawn._sync_weapon.rpc(10)
	await create_timer(0.7).timeout
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = true
		var start: int = pawn.power_cells
		Input.parse_input_event(click)
		var frame := Engine.get_physics_frames()
		while Engine.get_physics_frames() - frame < 120:
			await physics_frame
		click.pressed = false
		Input.parse_input_event(click)
		var spent: int = start - pawn.power_cells
		print("Button ", button, " cells in 120 ticks: ", spent)
		check(spent >= 19 and spent <= 21 if button == MOUSE_BUTTON_LEFT else spent >= 18 and spent <= 21 and spent % 3 == 0, "Held fire cadence")
		await create_timer(0.5).timeout
	world.queue_free()
	await process_frame
	quit(int(failures > 0))
