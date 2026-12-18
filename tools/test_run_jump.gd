extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func run() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(100, 1, 100)
	ground.add_child(shape)
	ground.position.y = -0.5
	root.add_child(ground)
	var pawn = preload("res://scenes/player/jk_player.tscn").instantiate()
	pawn.name = "1"
	pawn.force_rank = 8
	pawn.force_powers = {"jump": 4, "speed": 4}
	root.add_child(pawn)
	Input.action_press("move_forward")
	for i in 30:
		await physics_frame
	var walk: float = -pawn.velocity.z
	Input.action_press("run")
	for i in 30:
		await physics_frame
	check(walk > 0 and walk < -pawn.velocity.z and is_equal_approx(-pawn.velocity.z, pawn.base_speed), "Hold to run")
	check(not pawn._force.is_speed_active() and pawn.force_mana == 400, "Run spent Force")
	for boosted in [false, true]:
		if boosted:
			check(pawn._force.cast_power("speed"), "Direct Force Speed failed")
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		check(is_equal_approx(pawn.velocity.y, pawn.jump_velocity) and not pawn._force.charging_jump(), "Normal running jump")
		Input.action_release("jump")
		for i in 55:
			await physics_frame
		check(pawn.is_on_floor() and pawn.force_mana >= (380 if boosted else 400), "Landing and Force cost")
		check(not pawn.has_node("ForceDust"), "Normal jump should not trigger Force visuals")
		if boosted:
			check(pawn._speed_view > 0.9 and pawn.camera.fov > 84 and pawn.camera.fov <= 90, "Speed lens")
	Input.action_release("run")
	Input.action_release("move_forward")
	for i in 45:
		await physics_frame
	check(pawn._speed_view == 0 and absf(pawn.camera.fov - 84) < 0.1, "Idle Speed lens")
	check(pawn._force.cast_power("jump") and pawn.has_node("ForceDust"), "Dry Force launch")
	if failures == 0:
		print("PASS: walking, running and normal jumping with and without Force Speed")
	quit(1 if failures else 0)
