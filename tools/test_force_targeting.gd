# Run with a display to exercise captured input, both camera modes and HUD drawing.
extends SceneTree

const PLAYER := preload("res://scenes/player/jk_player.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func spawn(id: int, position: Vector3) -> Node:
	var pawn := PLAYER.instantiate()
	pawn.name = str(id)
	pawn.position = position
	pawn.force_rank = 8
	pawn.force_powers = {"pull": 4, "grip": 4, "throw": 4, "seeing": 4}
	root.add_child(pawn)
	pawn.set_physics_process(false)
	return pawn


func action(system: Node, key: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = key
	event.pressed = pressed
	system.handle_input(event)
	system.tick(0.0)


func run() -> void:
	var host = spawn(1, Vector3.ZERO)
	var enemy = spawn(2, Vector3(0, 0, -6))
	var fs = host._force
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for third in [false, true]:
		host.is_third_person = third
		host._apply_camera_mode()
		await physics_frame
		await physics_frame
		action(fs, "force_pull_key", true)
		check(fs._lock == enemy and host.force_mana == 400, "Pull should lock without spending")
		host._update_hud(false)
		await RenderingServer.frame_post_draw
		if OS.get_environment("TARGET_SCREEN") != "":
			root.get_texture().get_image().save_png(OS.get_environment("TARGET_SCREEN"))
		enemy.position.z = -30
		action(fs, "force_pull_key", false)
		check(host.force_mana == 400 and not fs.is_aiming(), "Range loss")
		action(fs, "force_pull_key", true)
		check(fs._aim_hint == "OUT OF RANGE", "Range feedback")
		fs.cycle_power(1)
		check(not fs.is_aiming(), "Cycle should cancel")
		enemy.position.z = -6
		await physics_frame
		fs.equipped_index = fs.equipped_list.find("throw")
		action(fs, "force_cast", true)
		check(fs._lock == enemy, "Throw lock")
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(4, 5, 1)
		wall.add_child(shape)
		wall.position.z = -3
		root.add_child(wall)
		await physics_frame
		action(fs, "force_cast", false)
		check(host.force_mana == 400, "Wall on release")
		action(fs, "force_cast", true)
		check(fs._lock == null, "Acquired through cover")
		fs.cancel_aim()
		wall.free()
		await physics_frame
	fs.equipped_index = fs.equipped_list.find("grip")
	action(fs, "force_cast", true)
	check(fs._lock == enemy, "Grip lock")
	enemy._force.persuasion_timer = 10
	action(fs, "force_cast", false)
	check(host.force_mana == 400, "Hidden target")
	fs.seeing_timer = 10
	action(fs, "force_cast", true)
	check(fs._lock == enemy, "Seeing reveal")
	enemy._force.reset_life()
	action(fs, "force_cast", false)
	check(host.force_mana == 400, "Stale target life")
	action(fs, "force_cast", true)
	action(fs, "force_cast", false)
	check(enemy._force.is_gripped() and host.force_mana == 350, "Grip release")
	check(not fs.is_aiming(), "Release must clear reticle")
	if failures == 0:
		print("PASS: captured targeting, both cameras, range, cancellation, concealment and release")
	quit(1 if failures else 0)
