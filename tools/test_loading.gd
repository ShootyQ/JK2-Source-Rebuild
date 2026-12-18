# godot --headless --script tools/test_loading.gd
# Omit --headless to exercise the actual offscreen draws and fade.
extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var lobby := preload("res://scenes/main.tscn").instantiate()
	root.add_child(lobby)
	current_scene = lobby
	if lobby.lobby_ui.visible or not lobby._intro.visible:
		push_error("Expected studio intro before lobby")
		quit(1)
		return
	var intro = lobby._intro
	var mark: TextureRect = intro.get_node("Curtain/Mark")
	intro.sequence.pause()
	intro.sequence.custom_step(0.9)
	if mark.texture != intro.UMD or mark.modulate.a < 0.99:
		push_error("Missing UMD startup card")
		quit(1)
		return
	intro.sequence.custom_step(2.35)
	if mark.texture != intro.XYCORE or mark.modulate.a < 0.99 or lobby.lobby_ui.visible:
		push_error("Expected Xycore before menu")
		quit(1)
		return
	var skip := InputEventKey.new()
	skip.keycode = KEY_SPACE
	skip.pressed = true
	root.push_input(skip)
	await process_frame
	if not lobby.lobby_ui.visible or lobby._loading.visible:
		push_error("Intro skip activated a control or failed to reveal lobby")
		quit(1)
		return
	var audio = lobby._menu_audio
	var multiplayer_button: Button = lobby.lobby_ui.get_node("MainMenuStack").get_child(2)
	multiplayer_button.mouse_entered.emit()
	if not audio.hover.playing or audio.hover.bus != &"SFX":
		push_error("Missing menu hover sound")
		quit(1)
		return
	multiplayer_button.pressed.emit()
	if not audio.select.playing or audio.select.bus != &"SFX" or audio.select.stream == audio.hover.stream or not lobby._mp_drawer.visible:
		push_error("Missing separate selection sound")
		quit(1)
		return
	lobby._on_toggle_mp_drawer()
	await lobby._transition.finished
	if not _playing(lobby._music, lobby.MENU_THEME):
		return
	for path in ["res://scenes/maps/test_cavern.tscn", "res://scenes/maps/canyon_chasm.tscn"]:
		var index: int = lobby._map_paths.find(path)
		if index < 0:
			push_error("Map missing from lobby")
			quit(1)
			return
		lobby._map_option.select(index)
		lobby._on_solo_button_pressed()
		lobby._on_solo_button_pressed()
		if not lobby._loading.visible or lobby.lobby_ui.visible:
			push_error("Loading overlay failed to appear")
			quit(1)
			return
		var deadline := Time.get_ticks_msec() + 60000
		var progress := 0.0
		while lobby._loading.visible:
			if Time.get_ticks_msec() > deadline or lobby._loading._progress < progress:
				push_error("Loading stalled or went backwards")
				quit(1)
				return
			progress = lobby._loading._progress
			await process_frame
		if lobby._current_map == null or lobby._current_map.scene_file_path != path \
				or lobby.players_container.get_child_count() != 1 or root.get_camera_3d() == null \
				or not lobby.players_container.can_process() or lobby._loading._progress != 1.0:
			push_error("Arena or player failed to become ready")
			quit(1)
			return
		await lobby._transition.finished
		if not _playing(lobby._music, lobby.ARENA_THEME):
			return
		if lobby.players_container.get_child(0)._sfx_player.bus != &"SFX":
			push_error("Gameplay sounds bypass SFX")
			quit(1)
			return
		print("PASS: ", path)
		lobby._return_to_main_menu()
		await lobby._transition.finished
		if not _playing(lobby._music, lobby.MENU_THEME):
			return
		await process_frame
		if not lobby.lobby_ui.visible or lobby._loading.visible or lobby.players_container.get_child_count() > 0:
			push_error("Could not return to lobby")
			quit(1)
			return
	lobby.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit()


func _playing(player: AudioStreamPlayer, theme: AudioStreamMP3) -> bool:
	if player.playing and player.bus == &"Music" and player.stream == theme and theme.loop:
		return true
	push_error("Expected looping music " + theme.resource_path)
	quit(1)
	return false
