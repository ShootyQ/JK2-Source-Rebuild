extends Node3D

const DEFAULT_PORT: int = 7777
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/jk_player.tscn")
const MAPS_DIR: String = "res://scenes/maps"

@onready var lobby_ui: Control = $LobbyUI
@onready var map_option: OptionButton = get_node_or_null("LobbyUI/Panel/VBox/MapOption")
@onready var ip_input: LineEdit = $LobbyUI/Panel/VBox/JoinRow/IPInput
@onready var status_label: Label = $LobbyUI/Panel/VBox/StatusLabel
@onready var map_container: Node3D = $MapContainer
@onready var players_container: Node3D = $Players

var _map_paths: Array[String] = []
var _char_ids: Array[String] = ["bear", "carlson"]
var _char_option: OptionButton = null
var _current_map: Node3D = null
var _spawn_index: int = 0


func _ready() -> void:
	_populate_map_list()
	_setup_character_selector()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)


func _setup_character_selector() -> void:
	if map_option == null:
		return
	var vbox := map_option.get_parent()
	if vbox == null:
		return
	_char_option = OptionButton.new()
	_char_option.name = "CharacterOption"
	_char_option.add_item("Character: Bear (bearm000)", 0)
	_char_option.add_item("Character: Carlson", 1)
	_char_option.selected = 0
	vbox.add_child(_char_option)
	vbox.move_child(_char_option, map_option.get_index() + 1)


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

	if map_option != null:
		map_option.clear()
		for i in range(_map_paths.size()):
			var label := _map_paths[i].get_file().get_basename().replace("_", " ").capitalize()
			map_option.add_item("Map: %s" % label, i)
		# Default to any newly imported Oasis map if present, otherwise first map
		var default_idx := 0
		for i in range(_map_paths.size()):
			if _map_paths[i].to_lower().contains("oasis"):
				default_idx = i
				break
		map_option.selected = default_idx


func _on_solo_button_pressed() -> void:
	_start_host(1)


func _on_host_button_pressed() -> void:
	_start_host(16)


func _start_host(max_clients: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(DEFAULT_PORT, max_clients)
	if err != OK:
		status_label.text = "Failed to host on port %d (err %d)" % [DEFAULT_PORT, err]
		return

	multiplayer.multiplayer_peer = peer
	_load_map()
	lobby_ui.visible = false
	_spawn_player(1)


func _on_join_button_pressed() -> void:
	var ip := ip_input.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, DEFAULT_PORT)
	if err != OK:
		status_label.text = "Failed to connect to %s:%d" % [ip, DEFAULT_PORT]
		return

	status_label.text = "Connecting to %s:%d..." % [ip, DEFAULT_PORT]
	multiplayer.multiplayer_peer = peer


func _on_connected_to_server() -> void:
	_load_map()
	lobby_ui.visible = false


func _on_connection_failed() -> void:
	status_label.text = "Connection failed. Check IP / firewall (UDP %d)." % DEFAULT_PORT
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
	if map_option != null and _map_paths.size() > 0:
		idx = clampi(map_option.selected, 0, _map_paths.size() - 1)
	var scene: PackedScene = load(_map_paths[idx])
	if scene == null:
		status_label.text = "Failed to load map: %s" % _map_paths[idx]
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
