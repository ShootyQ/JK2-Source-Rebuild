extends SceneTree

const Settings := preload("res://scripts/settings/user_settings.gd")
const Player := preload("res://scenes/player/jk_player.tscn")
var failures := 0
var hud_draws := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func key(code: Key, alt := true, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = pressed
	event.keycode = code
	event.physical_keycode = code
	event.alt_pressed = alt
	return event


func test_preferences() -> void:
	# Never change the player's saved settings in tests.
	var path := "user://test-bars-%d.json" % OS.get_process_id()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"bindings": {
		"force_jump_key": {"type":"key", "code":KEY_F5},
		"force_speed_key": {"type":"key", "code":KEY_6},
		"force_pull_key": {"type":"mouse", "code":MOUSE_BUTTON_XBUTTON1}}}))
	file.close()
	Settings.load_from_disk(path)
	Settings.apply_all()
	check(Settings.binding_label("force_jump_key") == "Alt+1", "Default migration")
	check(Settings.binding_label("force_pull_key") == "Mouse 4", "Legacy mouse shortcut")
	check(key(KEY_6, false).is_action_pressed("force_speed_key") and not key(KEY_6, false).is_action_pressed("slot_thermal"), "Keep custom number")
	Settings.bindings.force_jump_key.code = KEY_F5
	Settings.bindings.force_seeing_key.code = KEY_MASK_ALT | KEY_R
	Settings.render_percent = 70
	Settings.save_to_disk(path)
	Settings.reset_defaults(false)
	Settings.load_from_disk(path)
	Settings.apply_all()
	check(is_equal_approx(root.scaling_3d_scale, 0.7), "3D resolution survives reload")
	check(Settings.binding_label("force_jump_key") == "F5", "Intentional F5 survives reload")
	check(key(KEY_R).is_action_pressed("force_seeing_key") and not key(KEY_R, false).is_action_pressed("force_seeing_key"), "Custom Alt chord")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Settings.reset_defaults(false)
	check(is_equal_approx(root.scaling_3d_scale, 1.0), "Reset restores native rendering")


func test_hud_cache() -> void:
	var hud := preload("res://scenes/ui/jk_hud.tscn").instantiate()
	root.add_child(hud)
	hud.draw_layer.draw.connect(func(): hud_draws += 1)
	for i in 10:
		hud.update_stats(100 if i < 5 else 50, 100, 100, 100, true, false, false)
		await RenderingServer.frame_post_draw
	check(hud_draws == 2, "Idle HUD only rebuilds on health change")
	Settings.apply_action("force_jump_key")
	hud.update_stats(50, 100, 100, 100, true, false, false)
	await RenderingServer.frame_post_draw
	check(hud_draws == 3, "Binding update invalidates the HUD")
	hud.free()


func run() -> void:
	Settings.ensure_loaded()
	Settings.reset_defaults(false)
	test_preferences()
	if DisplayServer.get_name() != "headless":
		await test_hud_cache()
	var host = Player.instantiate()
	host.name = "1"
	host.force_rank = 8
	host.force_powers = {"jump":2, "speed":2, "pull":2, "seeing":2,
		"throw":4, "grip":4, "lightning":4, "destruction":4}
	root.add_child(host)
	host.set_physics_process(false)
	var fs = host._force
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	check(Settings.binding_label("force_speed_key") == "Alt+2", "Key label")
	check(Settings.conflict("force_speed_key","key",KEY_2) != "", "Protect weapon key")
	check(Settings.conflict("force_lightning_key","key",KEY_MASK_ALT | KEY_7) == "", "Exclusive alignments")
	check(fs.get_hud_summary().slots.size() == 9, "Bonus icon")
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sprint := key(KEY_2)
		sprint.shift_pressed = true
		host._unhandled_input(sprint)
		check(host._swap_state == 0 and fs.speed_timer > 0 and host.force_mana == 380, "Alt+2 casts Speed only")
		host._unhandled_input(key(KEY_4))
		check(fs.is_aiming() and host._swap_state == 0, "Alt+4 aims Pull")
		host._unhandled_input(key(KEY_4,false,false))
		check(fs._released, "Alt released first")
		fs.cancel_aim()
		host._unhandled_input(key(KEY_7))
		check(fs._channel_action == "force_lightning_key", "Direct Lightning")
		host._unhandled_input(key(KEY_7,false,false))
		check(fs._channel_action.is_empty(), "Stop Lightning")
		host._unhandled_input(key(KEY_6))
		check(fs.is_aiming() and not host._grenade_charging, "Alt+6 aims Grip without priming")
		fs.cancel_aim()
		host._unhandled_input(key(KEY_6, false))
		check(host._grenade_charging, "6 primes Thermal")
		host._unhandled_input(key(KEY_G, false, false))
		check(host._grenade_charging, "Releasing G does not drop a Thermal primed with 6")
		host._grenade_charging = false
		host.force_mana = 1
		host._unhandled_input(key(KEY_3))
		check(fs.get_hud_summary().denied and fs.seeing_timer == 0, "Low Force")
		host.current_weapon = 1
		host._unhandled_input(key(KEY_2,false))
		check(host._pending_weapon == 2 and host._swap_state != 0, "Plain 2 switches weapon")
	else:
		print("SKIP captured input without a display")
	host.queue_free()
	await process_frame
	if not failures:
		print("PASS: Force action bars")
	quit(int(failures > 0))
