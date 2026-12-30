extends Node3D

const LoadingScreen := preload("res://scripts/ui/loading_screen.gd")
const WaterFX := preload("res://scripts/water_fx.gd")
const DEFAULT_PORT: int = 7777
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/jk_player.tscn")
const MAPS_DIR: String = "res://scenes/maps"
const MENU_FONT := preload("res://assets/ui/fonts/Volkhov-Bold.ttf")
var _menu_audio := preload("res://scripts/audio/menu_audio.gd").new()
var _intro := preload("res://scripts/ui/studio_intro.gd").new()
const MENU_BG_PATH: String = "res://assets/ui/jk_menu_bg.jpg"

@onready var lobby_ui: Control = $LobbyUI
@onready var legacy_panel: Control = get_node_or_null("LobbyUI/Panel")
@onready var map_container: Node3D = $MapContainer
@onready var players_container: Node3D = $Players

var _loading: LoadingScreen
var _map_paths: Array[String] = []
const Profiles := preload("res://scripts/player/character_profiles.gd")
const Editor := preload("res://scripts/ui/character_editor.gd")
const UserSettings := preload("res://scripts/settings/user_settings.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
var _profiles := Profiles.new()
var _waiting_profiles := {}
@onready var _spawner: MultiplayerSpawner = $MultiplayerSpawner
const BUILD_VERSION: String = "v0.6.0"
var _map_option: OptionButton = null
var _profile_label: Label
var _version_label: Label = null
var _ip_input: LineEdit = null
var _status_label: Label = null
var _mp_drawer: PanelContainer = null
var _pause_layer: CanvasLayer = null
var _settings_menu: CanvasLayer = null
var _scoreboard_layer: CanvasLayer = null
var _scoreboard_rows: VBoxContainer = null
var _killfeed_layer: CanvasLayer = null
var _killfeed_box: VBoxContainer = null
var _scores: Dictionary = {} # peer_id (int) -> stats Dictionary
var _current_map: Node3D = null
var _spawn_index: int = 0


const MENU_THEME := preload("res://Destined for Greatness.mp3")
const ARENA_THEME := preload("res://Red Canyon Ruins.mp3")
var _music := AudioStreamPlayer.new()
var _transition: Tween


func _play_theme(theme: AudioStreamMP3) -> void:
	theme.loop = true
	if _transition:
		_transition.kill()
	_transition = create_tween()
	if _music.stream != theme:
		if _music.playing:
			_transition.tween_property(_music, "volume_db", -50.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_transition.tween_callback(func():
			_music.stream = theme
			_music.volume_db = -50
			_music.play()
		)
	_transition.tween_property(_music, "volume_db", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _ready() -> void:
	UserSettings.ensure_loaded()
	add_child(_menu_audio)
	lobby_ui.hide()
	_intro.reveal_menu.connect(lobby_ui.show)
	add_child(_intro)
	_music.bus = &"Music"
	add_child(_music)
	_play_theme(MENU_THEME)
	var layer := CanvasLayer.new()
	layer.name = "LoadingLayer"
	layer.layer = 100
	add_child(layer)
	_loading = LoadingScreen.new()
	layer.add_child(_loading)
	_loading.hide()
	_profiles.restore()
	_spawner.spawn_function = _make_player
	_build_jk_home_screen()
	_build_pause_menu()
	_settings_menu = SettingsMenu.new()
	_settings_menu.menu_audio = _menu_audio
	_settings_menu.name = "SettingsMenuLayer"
	add_child(_settings_menu)
	_build_scoreboard_ui()
	_build_killfeed_ui()
	_populate_map_list()
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _unhandled_input(event: InputEvent) -> void:
	if _loading.visible or (_settings_menu != null and _settings_menu.visible):
		return
	if event.is_action_pressed("ui_cancel"):
		if _current_map != null and _pause_layer != null:
			_set_pause_menu(not _pause_layer.visible)
			get_viewport().set_input_as_handled()
			return
	if _current_map != null and _scoreboard_layer != null:
		if event.is_action_pressed("scoreboard"):
			_scoreboard_layer.visible = true
			_refresh_scoreboard_ui()
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_released("scoreboard"):
			_scoreboard_layer.visible = false
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and not event.echo:
		var ke := event as InputEventKey
		if ke.pressed and (ke.keycode == KEY_F11 or (ke.keycode == KEY_ENTER and ke.alt_pressed)):
			_toggle_fullscreen()


func _toggle_fullscreen() -> void:
	var win := get_window()
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
		win.size = Vector2i(1280, 720)
	else:
		win.mode = Window.MODE_FULLSCREEN


func _open_settings() -> void:
	if _settings_menu != null:
		_settings_menu.open_menu()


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

	var settings_btn := _create_jk_menu_button("Settings & Keybinds", 28)
	settings_btn.pressed.connect(_open_settings)
	vbox.add_child(settings_btn)

	var fs_btn := _create_jk_menu_button("Toggle Fullscreen (F11)", 26)
	fs_btn.pressed.connect(_toggle_fullscreen)
	vbox.add_child(fs_btn)

	var menu_btn := _create_jk_menu_button("Main Menu", 30)
	menu_btn.pressed.connect(_return_to_main_menu)
	vbox.add_child(menu_btn)

	var quit_btn := _create_jk_menu_button("Quit to Desktop", 30)
	quit_btn.pressed.connect(_quit_with_sound)
	vbox.add_child(quit_btn)


func _quit_with_sound() -> void:
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _set_pause_menu(open: bool) -> void:
	if _pause_layer == null:
		return
	_pause_layer.visible = open
	if open and _scoreboard_layer != null:
		_scoreboard_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _return_to_main_menu() -> void:
	_play_theme(MENU_THEME)
	_loading.hide()
	players_container.process_mode = Node.PROCESS_MODE_INHERIT
	_set_pause_menu(false)
	if _settings_menu != null:
		_settings_menu.visible = false
	if _scoreboard_layer != null:
		_scoreboard_layer.visible = false
	if _killfeed_box != null:
		for c in _killfeed_box.get_children():
			c.queue_free()
	_scores.clear()
	_waiting_profiles.clear()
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
	center_box.anchor_top = 0.29
	center_box.anchor_bottom = 0.82
	center_box.offset_left = -320.0
	center_box.offset_right = 320.0
	center_box.offset_top = 0.0
	center_box.offset_bottom = 0.0
	center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_box.add_theme_constant_override("separation", 10)
	lobby_ui.add_child(center_box)

	var solo_btn := _create_jk_menu_button("Solo Practice", 54)
	solo_btn.pressed.connect(_on_solo_button_pressed)
	center_box.add_child(solo_btn)

	var choose := _create_jk_menu_button("Choose Character", 54)
	choose.pressed.connect(_choose_character)
	center_box.add_child(choose)

	var mp_btn := _create_jk_menu_button("Multiplayer", 54)
	mp_btn.pressed.connect(_on_toggle_mp_drawer)
	center_box.add_child(mp_btn)

	# Sleek collapsible Multiplayer drawer (Host / Join IP) right under "Multiplayer"
	_mp_drawer = _build_multiplayer_drawer()
	_mp_drawer.visible = false
	center_box.add_child(_mp_drawer)

	var settings_btn := _create_jk_menu_button("Settings", 54)
	settings_btn.pressed.connect(_open_settings)
	center_box.add_child(settings_btn)

	var quit_btn := _create_jk_menu_button("Quit", 54)
	quit_btn.pressed.connect(_quit_with_sound)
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

	_profile_label = _create_jk_label("", 24)
	_profile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom_bar.add_child(_profile_label)
	_update_profile_label()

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

	_version_label = Label.new()
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version_label.add_theme_font_size_override("font_size", 17)
	_version_label.add_theme_color_override("font_color", Color(0.95, 0.28, 0.14, 0.96))
	_version_label.add_theme_color_override("font_outline_color", Color(0.05, 0.01, 0.01, 0.96))
	_version_label.add_theme_constant_override("outline_size", 5)
	ver_wrap.add_child(_version_label)
	if not is_in_group("graphics_listeners"):
		add_to_group("graphics_listeners")
	_refresh_version_label()


func apply_graphics_quality() -> void:
	_refresh_version_label()


func _refresh_version_label() -> void:
	if _version_label == null:
		return
	var git_tag: String = _read_git_build_info()
	var header: String = "%s (%s)" % [BUILD_VERSION, git_tag] if not git_tag.is_empty() else BUILD_VERSION
	var renderer_name: String = "Forward+" if UserSettings.is_forward_plus() else "GL Compat"
	var quality_name: String = UserSettings.quality_label()
	_version_label.text = "%s\n%s • %s" % [header, renderer_name, quality_name]


func _read_git_build_info() -> String:
	var git_dir: String = ProjectSettings.globalize_path("res://.git")
	var head_path: String = git_dir.path_join("HEAD")
	if not FileAccess.file_exists(head_path):
		return ""
	var head: String = FileAccess.get_file_as_string(head_path).strip_edges()
	if head.begins_with("ref:"):
		var ref_rel: String = head.substr(4).strip_edges()
		var branch: String = ref_rel.get_file()
		var sha: String = ""
		var ref_path: String = git_dir.path_join(ref_rel)
		if FileAccess.file_exists(ref_path):
			sha = FileAccess.get_file_as_string(ref_path).strip_edges().left(7)
		if not sha.is_empty():
			return "%s @ %s" % [branch, sha]
		return branch
	return head.left(7)


func _update_profile_label() -> void:
	_profile_label.text = "%s   /   %s" % [_profiles.nickname, _profiles.entries[_profiles.selected].name]


func _choose_character() -> void:
	var editor := Editor.new()
	editor.menu_audio = _menu_audio
	lobby_ui.hide()
	add_child(editor)
	editor.closed.connect(func():
		editor.queue_free()
		_update_profile_label()
		lobby_ui.show()
	)
	editor.open(_profiles)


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
	_menu_audio.bind(btn)
	btn.add_theme_font_override("font", MENU_FONT)
	var bronze := ShaderMaterial.new()
	bronze.shader = preload("res://shaders/menu_bronze.gdshader")
	bronze.set_shader_parameter("line_height", MENU_FONT.get_height(font_size))
	btn.material = bronze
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
	btn.add_theme_color_override("font_color", Color("ed972c"))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.48, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.44, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.97, 0.82, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
	btn.add_theme_constant_override("outline_size", 6)

	# Light up outline into a warm golden halo + gentle scale pop when hovered!
	btn.mouse_entered.connect(func(): _set_button_lit(btn, true))
	btn.mouse_exited.connect(func(): _set_button_lit(btn, false))
	btn.focus_entered.connect(func(): _set_button_lit(btn, true))
	btn.focus_exited.connect(func(): _set_button_lit(btn, false))
	return btn


func _set_button_lit(btn: Button, lit: bool) -> void:
	btn.pivot_offset = btn.size * 0.5
	if lit:
		btn.add_theme_color_override("font_outline_color", Color("672701"))
		btn.add_theme_constant_override("outline_size", 8)
	else:
		btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
		btn.add_theme_constant_override("outline_size", 6)
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(1.05, 1.05) if lit else Vector2.ONE, 0.09)


func _create_jk_label(text_val: String, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_override("font", MENU_FONT)
	lbl.text = text_val
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.68, 0.24, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01, 0.96))
	lbl.add_theme_constant_override("outline_size", 5)
	return lbl


func _create_jk_option_button() -> OptionButton:
	var opt := OptionButton.new()
	_menu_audio.bind(opt)
	opt.item_selected.connect(func(_index): _menu_audio.confirm())
	opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opt.add_theme_font_override("font", MENU_FONT)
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
	if _loading.visible or _current_map != null:
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(DEFAULT_PORT, max_clients)
	if err != OK:
		if _status_label != null:
			_mp_drawer.show()
			_status_label.text = "Failed to host on port %d (err %d)" % [DEFAULT_PORT, err]
		return

	multiplayer.multiplayer_peer = peer
	_begin_loading(max_clients == 1)
	_load_map()


func _on_join_button_pressed() -> void:
	var ip := _ip_input.text.strip_edges() if _ip_input != null else ""
	if ip.is_empty():
		ip = "127.0.0.1"

	if _loading.visible or _current_map != null:
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, DEFAULT_PORT)
	if err != OK:
		if _status_label != null:
			_status_label.text = "Failed to connect to %s:%d" % [ip, DEFAULT_PORT]
		return

	multiplayer.multiplayer_peer = peer
	_begin_loading(false)
	_loading.stage(0.02, "Connecting to host...")


func _begin_loading(solo: bool) -> void:
	var idx := clampi(_map_option.selected, 0, _map_paths.size() - 1)
	_loading.begin(_map_paths[idx], solo)
	lobby_ui.hide()
	players_container.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _on_connected_to_server() -> void:
	_load_map()


func _load_failed(message: String) -> void:
	_return_to_main_menu()
	_mp_drawer.show()
	_status_label.text = message


func _on_connection_failed() -> void:
	_load_failed("Connection failed. Check IP / firewall (UDP %d)." % DEFAULT_PORT)


func _on_server_disconnected() -> void:
	_load_failed("Disconnected from host.")


@rpc("any_peer", "call_remote", "reliable")
func _request_character(nickname: String, model: String, saber: String, rank: int, powers: Dictionary = {}, pack := "outlander") -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id <= 1 or players_container.has_node(str(id)) or _waiting_profiles.has(id):
		return
	var display := Profiles.clean(nickname)
	var clean_rank := clampi(rank, 0, 8)
	var data := {
		"nickname": display if not display.is_empty() else "Jedi",
		"model": model if Profiles.MODELS.has(model) else "bear",
		"saber": saber if Profiles.SABERS.has(saber) else "bear",
		"rank": clean_rank,
		"pack": Profiles.pack_id(pack),
		"powers": Profiles.sanitize_powers(clean_rank, powers),
	}
	if players_container.has_node("1"):
		_spawn_player(id, data)
	else:
		_waiting_profiles[id] = data


func _on_peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		var p := players_container.get_node_or_null(str(peer_id))
		if p:
			p.queue_free()
		_waiting_profiles.erase(peer_id)
		_scores.erase(peer_id)
		_rpc_sync_scoreboard.rpc(_scores)


func _present_stage(value: float, message: String) -> void:
	_loading.stage(value, message)
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


func _load_map() -> void:
	var peer := multiplayer.multiplayer_peer
	var path := _map_paths[clampi(_map_option.selected, 0, _map_paths.size() - 1)]
	await _present_stage(0.08, "Loading arena...")
	if multiplayer.multiplayer_peer != peer:
		return
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		_load_failed("Could not open " + path.get_file())
		return
	var progress := []
	while ResourceLoader.load_threaded_get_status(path, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_loading.stage(0.08 + 0.26 * float(progress[0]), "Loading arena...")
		await get_tree().process_frame
		if multiplayer.multiplayer_peer != peer:
			return
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene == null or not scene.can_instantiate():
		_load_failed("Could not load " + path.get_file())
		return

	# Converted maps build meshes and collision in _ready on the main thread.
	await _present_stage(0.35, "Building terrain...")
	if multiplayer.multiplayer_peer != peer:
		return
	_current_map = scene.instantiate() as Node3D
	if _current_map == null:
		_load_failed("Invalid map " + path.get_file())
		return
	map_container.add_child(_current_map)
	var mesh := _current_map.get_node_or_null("MapMesh") as MeshInstance3D
	if mesh != null and mesh.mesh == null:
		_load_failed("Missing map geometry for " + path.get_file())
		return

	await _present_stage(0.65, "Preparing water effects...")
	if multiplayer.multiplayer_peer != peer:
		return
	await WaterFX.prepare(self)
	if multiplayer.multiplayer_peer != peer:
		return
	await _present_stage(0.75, "Preparing explosions...")
	if multiplayer.multiplayer_peer != peer:
		return
	await preload("res://scripts/weapons/blast_warmup.gd").prepare(self)
	if multiplayer.multiplayer_peer != peer:
		return
	await _present_stage(0.83, "Loading characters...")
	if multiplayer.multiplayer_peer != peer:
		return
	if multiplayer.is_server():
		_spawn_player(1, _profiles.public_data())
		for id in _waiting_profiles:
			_spawn_player(id, _waiting_profiles[id])
		_waiting_profiles.clear()
	else:
		var data := _profiles.public_data()
		_request_character.rpc_id(1, data.nickname, data.model, data.saber, data.rank, data.get("powers", {}), data.pack)
		var deadline := Time.get_ticks_msec() + 30000
		while not players_container.has_node(str(multiplayer.get_unique_id())):
			if Time.get_ticks_msec() >= deadline:
				_load_failed("Timed out waiting for the host to spawn your character.")
				return
			await get_tree().process_frame
			if multiplayer.multiplayer_peer != peer:
				return

	await _present_stage(1.0, "Ready")
	if multiplayer.multiplayer_peer != peer:
		return
	if DisplayServer.get_name() != "headless":
		var fade := create_tween()
		fade.tween_property(_loading, "modulate:a", 0.0, 0.32)
		await fade.finished
		if multiplayer.multiplayer_peer != peer:
			return
	_play_theme(ARENA_THEME)
	_loading.hide()
	players_container.process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_next_spawn_transform() -> Transform3D:
	if _current_map:
		var spawns := _current_map.get_node_or_null("SpawnPoints")
		if spawns and spawns.get_child_count() > 0:
			var marker := spawns.get_child(_spawn_index % spawns.get_child_count()) as Node3D
			_spawn_index += 1
			if marker:
				return marker.global_transform
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0))


func _spawn_player(peer_id: int, data: Dictionary) -> void:
	_spawner.spawn({"id": peer_id, "profile": data, "spawn": get_next_spawn_transform()})
	_ensure_score_entry(peer_id, data.nickname)
	_scores[peer_id]["name"] = data.nickname
	_rpc_sync_scoreboard.rpc(_scores)


# MultiplayerSpawner runs this before _ready on every peer, including late joiners.
func _make_player(data: Dictionary) -> Node:
	var player := PLAYER_SCENE.instantiate()
	player.name = str(data.id)
	player.character_id = data.profile.model
	player.saber_id = data.profile.saber
	player.pack_id = Profiles.pack_id(data.profile.get("pack"))
	player.player_name = data.profile.nickname
	player.force_rank = data.profile.rank
	player.force_powers = Profiles.sanitize_powers(data.profile.rank, data.profile.get("powers", {}))
	player.transform = data.spawn
	return player


func _ensure_score_entry(peer_id: int, fallback_name: String = "") -> Dictionary:
	if not _scores.has(peer_id):
		var display := fallback_name
		if display.is_empty():
			var p := players_container.get_node_or_null(str(peer_id))
			display = String(p.get("player_name")) if p != null else ("Jedi-%d" % (peer_id % 1000))
		_scores[peer_id] = {
			"name": display,
			"kills": 0,
			"deaths": 0,
			"damage": 0,
			"streak": 0,
			"best_streak": 0,
			"saber_kills": 0,
			"det_kills": 0,
		}
	return _scores[peer_id]


func record_damage(attacker_id: int, victim_id: int, amount: float) -> void:
	if not multiplayer.is_server() or amount <= 0.0:
		return
	if attacker_id > 0 and attacker_id != victim_id:
		var entry := _ensure_score_entry(attacker_id)
		entry["damage"] = int(entry["damage"]) + int(round(amount))
		_rpc_sync_scoreboard.rpc(_scores)


func record_kill(attacker_id: int, victim_id: int, weapon_name: String) -> void:
	if not multiplayer.is_server():
		return
	var v_entry := _ensure_score_entry(victim_id)
	v_entry["deaths"] = int(v_entry["deaths"]) + 1
	v_entry["streak"] = 0

	var feed_line := ""
	if attacker_id > 0 and attacker_id != victim_id:
		var a_entry := _ensure_score_entry(attacker_id)
		a_entry["kills"] = int(a_entry["kills"]) + 1
		a_entry["streak"] = int(a_entry["streak"]) + 1
		a_entry["best_streak"] = maxi(int(a_entry["best_streak"]), int(a_entry["streak"]))
		if weapon_name == "Lightsaber":
			a_entry["saber_kills"] = int(a_entry["saber_kills"]) + 1
		elif weapon_name == "Thermal Detonator":
			a_entry["det_kills"] = int(a_entry["det_kills"]) + 1
		feed_line = "%s  [%s]  %s" % [String(a_entry["name"]), weapon_name, String(v_entry["name"])]
	else:
		feed_line = "%s  [Self-Detonated]" % String(v_entry["name"])

	_rpc_sync_scoreboard.rpc(_scores)
	_rpc_kill_feed.rpc(feed_line)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_scoreboard(data: Dictionary) -> void:
	_scores = data.duplicate(true)
	if _scoreboard_layer != null and _scoreboard_layer.visible:
		_refresh_scoreboard_ui()


@rpc("authority", "call_local", "reliable")
func _rpc_kill_feed(line: String) -> void:
	if _killfeed_box == null:
		return
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.03, 0.78)
	sb.border_color = Color(0.86, 0.46, 0.16, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = line
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56, 1.0))
	panel.add_child(lbl)
	_killfeed_box.add_child(panel)

	while _killfeed_box.get_child_count() > 4:
		_killfeed_box.get_child(0).queue_free()

	get_tree().create_timer(5.5).timeout.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
	)


func _build_killfeed_ui() -> void:
	_killfeed_layer = CanvasLayer.new()
	_killfeed_layer.name = "KillFeedLayer"
	_killfeed_layer.layer = 40
	add_child(_killfeed_layer)

	_killfeed_box = VBoxContainer.new()
	_killfeed_box.anchor_left = 0.65
	_killfeed_box.anchor_right = 0.985
	_killfeed_box.anchor_top = 0.055
	_killfeed_box.anchor_bottom = 0.30
	_killfeed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_killfeed_box.add_theme_constant_override("separation", 5)
	_killfeed_layer.add_child(_killfeed_box)


func _build_scoreboard_ui() -> void:
	_scoreboard_layer = CanvasLayer.new()
	_scoreboard_layer.name = "ScoreboardLayer"
	_scoreboard_layer.layer = 45
	_scoreboard_layer.visible = false
	add_child(_scoreboard_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.88)
	sb.border_color = Color(0.88, 0.58, 0.18, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := _create_jk_label("ARENA SCOREBOARD", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	vbox.add_child(_make_score_row(
		["PLAYER", "KILLS", "DEATHS", "K/D", "DAMAGE", "STREAK (BEST)", "SABER", "DET"],
		Color(0.32, 0.88, 1.0, 0.95),
		true
	))
	vbox.add_child(HSeparator.new())

	_scoreboard_rows = VBoxContainer.new()
	_scoreboard_rows.add_theme_constant_override("separation", 4)
	vbox.add_child(_scoreboard_rows)


func _make_score_row(cols: Array, col_color: Color, is_header: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var weights := [2.4, 0.9, 1.0, 0.9, 1.1, 1.5, 0.9, 0.8]
	for i in range(cols.size()):
		var lbl := Label.new()
		lbl.text = str(cols[i])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.size_flags_stretch_ratio = weights[i] if i < weights.size() else 1.0
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14 if is_header else 16)
		lbl.add_theme_color_override("font_color", col_color)
		row.add_child(lbl)
	return row


func _refresh_scoreboard_ui() -> void:
	if _scoreboard_rows == null:
		return
	for c in _scoreboard_rows.get_children():
		c.queue_free()

	var entries: Array = []
	for pid in _scores.keys():
		var e: Dictionary = (_scores[pid] as Dictionary).duplicate()
		e["peer_id"] = int(pid)
		entries.append(e)

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		return int(a["damage"]) > int(b["damage"])
	)

	var local_id := multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 1
	for e in entries:
		var k := int(e["kills"])
		var d := int(e["deaths"])
		var kd_str := "%.2f" % (float(k) / float(maxi(1, d)))
		var streak_str := "%d (%d)" % [int(e["streak"]), int(e["best_streak"])]
		var is_me := (int(e["peer_id"]) == local_id)
		var row_col := Color(1.0, 0.86, 0.40, 1.0) if is_me else Color(0.88, 0.92, 0.96, 0.95)
		var name_str := ("%s (YOU)" % String(e["name"])) if is_me else String(e["name"])
		_scoreboard_rows.add_child(_make_score_row(
			[name_str, k, d, kd_str, int(e["damage"]), streak_str, int(e["saber_kills"]), int(e["det_kills"])],
			row_col,
			false
		))
