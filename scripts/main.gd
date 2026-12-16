extends Node3D

const DEFAULT_PORT: int = 7777
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/jk_player.tscn")
const MAPS_DIR: String = "res://scenes/maps"
const MENU_BG_PATH: String = "res://assets/ui/jk_menu_bg.jpg"

@onready var lobby_ui: Control = $LobbyUI
@onready var legacy_panel: Control = get_node_or_null("LobbyUI/Panel")
@onready var map_container: Node3D = $MapContainer
@onready var players_container: Node3D = $Players

var _map_paths: Array[String] = []
var _char_ids: Array[String] = ["bear", "carlson"]
var _map_option: OptionButton = null
var _char_option: OptionButton = null
var _ip_input: LineEdit = null
var _status_label: Label = null
var _mp_drawer: PanelContainer = null
var _pause_layer: CanvasLayer = null
var _current_map: Node3D = null
var _spawn_index: int = 0


func _ready() -> void:
	_build_jk_home_screen()
	_build_pause_menu()
	_populate_map_list()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if not lobby_ui.visible and _pause_layer != null:
			_set_pause_menu(not _pause_layer.visible)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_F11 or (ke.keycode == KEY_ENTER and ke.alt_pressed):
			_toggle_fullscreen()


func _toggle_fullscreen() -> void:
	var win := get_window()
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
		win.size = Vector2i(1280, 720)
	else:
		win.mode = Window.MODE_FULLSCREEN


func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseMenuLayer"
	_pause_layer.layer = 50
	_pause_layer.visible = false
	add_child(_pause_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.68)
	_pause_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.02, 0.92)
	sb.border_color = Color(0.88, 0.58, 0.18, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := _create_jk_label("PAUSED", 38)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var resume_btn := _create_jk_menu_button("Resume Game", 30)
	resume_btn.pressed.connect(func(): _set_pause_menu(false))
	vbox.add_child(resume_btn)

	var fs_btn := _create_jk_menu_button("Toggle Fullscreen (F11)", 26)
	fs_btn.pressed.connect(_toggle_fullscreen)
	vbox.add_child(fs_btn)

	var menu_btn := _create_jk_menu_button("Main Menu", 30)
	menu_btn.pressed.connect(_return_to_main_menu)
	vbox.add_child(menu_btn)

	var quit_btn := _create_jk_menu_button("Quit to Desktop", 30)
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)


func _set_pause_menu(open: bool) -> void:
	if _pause_layer == null:
		return
	_pause_layer.visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _return_to_main_menu() -> void:
	_set_pause_menu(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	for child in players_container.get_children():
		child.queue_free()
	if _current_map != null:
		_current_map.queue_free()
		_current_map = null
	_spawn_index = 0
	if _status_label != null:
		_status_label.text = "Ready to host or join."
	lobby_ui.visible = true


func _load_menu_texture() -> Texture2D:
	if ResourceLoader.exists(MENU_BG_PATH):
		var res := load(MENU_BG_PATH)
		if res is Texture2D:
			return res as Texture2D
	var abs_path := ProjectSettings.globalize_path(MENU_BG_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _build_jk_home_screen() -> void:
	if legacy_panel != null:
		legacy_panel.visible = false

	# 1. Full-bleed 16:9 remastered JK background artwork
	var bg := TextureRect.new()
	bg.name = "JKMenuBackground"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = _load_menu_texture()
	lobby_ui.add_child(bg)

	# 2. Classic floating center menu stack (below the JEDI KNIGHT banner logo)
	var center_box := VBoxContainer.new()
	center_box.name = "MainMenuStack"
	center_box.set_anchors_preset(Control.PRESET_CENTER)
	center_box.anchor_left = 0.5
	center_box.anchor_right = 0.5
	center_box.anchor_top = 0.34
	center_box.anchor_bottom = 0.80
	center_box.offset_left = -260.0
	center_box.offset_right = 260.0
	center_box.offset_top = 0.0
	center_box.offset_bottom = 0.0
	center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_box.add_theme_constant_override("separation", 10)
	lobby_ui.add_child(center_box)

	var solo_btn := _create_jk_menu_button("Solo Practice", 52)
	solo_btn.pressed.connect(_on_solo_button_pressed)
	center_box.add_child(solo_btn)

	var mp_btn := _create_jk_menu_button("Multiplayer", 52)
	mp_btn.pressed.connect(_on_toggle_mp_drawer)
	center_box.add_child(mp_btn)

	# Sleek collapsible Multiplayer drawer (Host / Join IP) right under "Multiplayer"
	_mp_drawer = _build_multiplayer_drawer()
	_mp_drawer.visible = false
	center_box.add_child(_mp_drawer)

	var quit_btn := _create_jk_menu_button("Quit", 52)
	quit_btn.pressed.connect(func(): get_tree().quit())
	center_box.add_child(quit_btn)

	# 3. Classic bottom bar: Character selector (left), Arena Map selector (center), Version (right)
	var bottom_bar := HBoxContainer.new()
	bottom_bar.name = "BottomBar"
	bottom_bar.anchor_left = 0.04
	bottom_bar.anchor_right = 0.96
	bottom_bar.anchor_top = 0.86
	bottom_bar.anchor_bottom = 0.96
	bottom_bar.add_theme_constant_override("separation", 24)
	bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	lobby_ui.add_child(bottom_bar)

	# Character picker
	var char_wrap := HBoxContainer.new()
	char_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_wrap.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(char_wrap)

	var char_lbl := _create_jk_label("Player:", 24)
	char_wrap.add_child(char_lbl)

	_char_option = _create_jk_option_button()
	_char_option.add_item("Bear (Purple Saber)", 0)
	_char_option.add_item("Carlson (Green Saber)", 1)
	_char_option.selected = 0
	char_wrap.add_child(_char_option)

	# Map picker
	var map_wrap := HBoxContainer.new()
	map_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	map_wrap.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(map_wrap)

	var map_lbl := _create_jk_label("Arena:", 24)
	map_wrap.add_child(map_lbl)

	_map_option = _create_jk_option_button()
	map_wrap.add_child(_map_option)

	# Classic bottom-right crimson-amber version tag (homage to OG v0.9.9!)
	var ver_wrap := VBoxContainer.new()
	ver_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver_wrap.alignment = BoxContainer.ALIGNMENT_END
	bottom_bar.add_child(ver_wrap)

	var ver_lbl := Label.new()
	ver_lbl.text = "v0.4.0\nGODOT 4 MP"
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver_lbl.add_theme_font_size_override("font_size", 18)
	ver_lbl.add_theme_color_override("font_color", Color(0.95, 0.28, 0.14, 0.96))
	ver_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.01, 0.01, 0.96))
	ver_lbl.add_theme_constant_override("outline_size", 5)
	ver_wrap.add_child(ver_lbl)


func _build_multiplayer_drawer() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.04, 0.02, 0.84)
	sb.border_color = Color(0.86, 0.56, 0.18, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var host_btn := _create_jk_menu_button("Host Game (UDP 7777)", 26)
	host_btn.pressed.connect(_on_host_button_pressed)
	vbox.add_child(host_btn)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	vbox.add_child(join_row)

	_ip_input = LineEdit.new()
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.placeholder_text = "Host IP (default 127.0.0.1)"
	_ip_input.add_theme_font_size_override("font_size", 18)
	_ip_input.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56, 1.0))
	var ip_sb := StyleBoxFlat.new()
	ip_sb.bg_color = Color(0.12, 0.07, 0.03, 0.90)
	ip_sb.border_color = Color(0.72, 0.46, 0.16, 0.85)
	ip_sb.set_border_width_all(1)
	ip_sb.set_corner_radius_all(4)
	ip_sb.content_margin_left = 10
	ip_sb.content_margin_right = 10
	_ip_input.add_theme_stylebox_override("normal", ip_sb)
	join_row.add_child(_ip_input)

	var join_btn := _create_jk_menu_button("Join", 26)
	join_btn.pressed.connect(_on_join_button_pressed)
	join_row.add_child(join_btn)

	_status_label = Label.new()
	_status_label.text = "Ready to host or join."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42, 0.92))
	vbox.add_child(_status_label)

	return panel


func _create_jk_menu_button(label_text: String, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Completely clean transparent button styles — only the chiseled text floats on the artwork!
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)

	btn.add_theme_font_size_override("font_size", font_size)
	# Unselected: deep burnished bronze-amber | Hover: radiant molten gold!
	btn.add_theme_color_override("font_color", Color(0.76, 0.46, 0.14, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.48, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.44, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.97, 0.82, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
	btn.add_theme_constant_override("outline_size", 7)

	# Light up outline into a warm golden halo + gentle scale pop when hovered!
	btn.mouse_entered.connect(func(): _set_button_lit(btn, true))
	btn.mouse_exited.connect(func(): _set_button_lit(btn, false))
	btn.focus_entered.connect(func(): _set_button_lit(btn, true))
	btn.focus_exited.connect(func(): _set_button_lit(btn, false))
	return btn


func _set_button_lit(btn: Button, lit: bool) -> void:
	btn.pivot_offset = btn.size * 0.5
	if lit:
		btn.add_theme_color_override("font_outline_color", Color(0.95, 0.52, 0.06, 0.95))
		btn.add_theme_constant_override("outline_size", 10)
	else:
		btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
		btn.add_theme_constant_override("outline_size", 7)
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(1.05, 1.05) if lit else Vector2.ONE, 0.09)


func _create_jk_label(text_val: String, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.68, 0.24, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
	lbl.add_theme_constant_override("outline_size", 5)
	return lbl


func _create_jk_option_button() -> OptionButton:
	var opt := OptionButton.new()
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.add_theme_font_size_override("font_size", 20)
	opt.add_theme_color_override("font_color", Color(0.96, 0.72, 0.28, 1.0))
	opt.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.54, 1.0))
	opt.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
	opt.add_theme_constant_override("outline_size", 4)

	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.09, 0.05, 0.02, 0.76)
	normal_sb.border_color = Color(0.74, 0.46, 0.14, 0.85)
	normal_sb.set_border_width_all(2)
	normal_sb.set_corner_radius_all(4)
	normal_sb.content_margin_left = 12
	normal_sb.content_margin_right = 12
	normal_sb.content_margin_top = 6
	normal_sb.content_margin_bottom = 6

	var hover_sb := normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = Color(0.16, 0.09, 0.03, 0.88)
	hover_sb.border_color = Color(1.0, 0.80, 0.30, 1.0)

	opt.add_theme_stylebox_override("normal", normal_sb)
	opt.add_theme_stylebox_override("hover", hover_sb)
	opt.add_theme_stylebox_override("pressed", hover_sb)
	opt.add_theme_stylebox_override("focus", hover_sb)
	return opt


func _on_toggle_mp_drawer() -> void:
	if _mp_drawer != null:
		_mp_drawer.visible = not _mp_drawer.visible


func _populate_map_list() -> void:
	_map_paths.clear()
	var dir := DirAccess.open(MAPS_DIR)
	if dir:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".tscn"):
				_map_paths.append("%s/%s" % [MAPS_DIR, fname])
			fname = dir.get_next()
		dir.list_dir_end()
	_map_paths.sort()
	if _map_paths.is_empty():
		_map_paths.append("res://scenes/maps/canyon_chasm.tscn")

	if _map_option != null:
		_map_option.clear()
		for i in range(_map_paths.size()):
			var label := _map_paths[i].get_file().get_basename().replace("_", " ").capitalize()
			_map_option.add_item(label, i)
		# Default to Canyon Oasis if present
		var default_idx := 0
		for i in range(_map_paths.size()):
			if _map_paths[i].to_lower().contains("oasis"):
				default_idx = i
				break
		_map_option.selected = default_idx


func _on_solo_button_pressed() -> void:
	_start_host(1)


func _on_host_button_pressed() -> void:
	_start_host(16)


func _start_host(max_clients: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(DEFAULT_PORT, max_clients)
	if err != OK:
		if _status_label != null:
			_status_label.text = "Failed to host on port %d (err %d)" % [DEFAULT_PORT, err]
		return

	multiplayer.multiplayer_peer = peer
	_load_map()
	lobby_ui.visible = false
	_spawn_player(1)


func _on_join_button_pressed() -> void:
	var ip := _ip_input.text.strip_edges() if _ip_input != null else ""
	if ip.is_empty():
		ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, DEFAULT_PORT)
	if err != OK:
		if _status_label != null:
			_status_label.text = "Failed to connect to %s:%d" % [ip, DEFAULT_PORT]
		return

	if _status_label != null:
		_status_label.text = "Connecting to %s:%d..." % [ip, DEFAULT_PORT]
	multiplayer.multiplayer_peer = peer


func _on_connected_to_server() -> void:
	_load_map()
	lobby_ui.visible = false


func _on_connection_failed() -> void:
	if _status_label != null:
		_status_label.text = "Connection failed. Check IP / firewall (UDP %d)." % DEFAULT_PORT
	multiplayer.multiplayer_peer = null


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		_spawn_player(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		var p := players_container.get_node_or_null(str(peer_id))
		if p:
			p.queue_free()


func _load_map() -> void:
	if _current_map != null:
		return
	var idx := 0
	if _map_option != null and _map_paths.size() > 0:
		idx = clampi(_map_option.selected, 0, _map_paths.size() - 1)
	var scene: PackedScene = load(_map_paths[idx])
	if scene == null:
		if _status_label != null:
			_status_label.text = "Failed to load map: %s" % _map_paths[idx]
		return
	_current_map = scene.instantiate()
	map_container.add_child(_current_map)


func _spawn_player(peer_id: int) -> void:
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.name = str(peer_id)
	if _char_option != null and _char_ids.size() > 0:
		player.set("character_id", _char_ids[clampi(_char_option.selected, 0, _char_ids.size() - 1)])
	players_container.add_child(player, true)

	var spawn_pos := Vector3(0.0, 1.5, 0.0)
	if _current_map:
		var spawns := _current_map.get_node_or_null("SpawnPoints")
		if spawns and spawns.get_child_count() > 0:
			var marker := spawns.get_child(_spawn_index % spawns.get_child_count()) as Node3D
			_spawn_index += 1
			if marker:
				spawn_pos = marker.global_position
				player.global_rotation = marker.global_rotation
	player.global_position = spawn_pos
