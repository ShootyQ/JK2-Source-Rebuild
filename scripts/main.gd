extends Node3D

const DEFAULT_PORT: int = 7777
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/jk_player.tscn")
const MAPS: Array[PackedScene] = [
	preload("res://scenes/maps/canyon_chasm.tscn"),
	preload("res://scenes/maps/test_cavern.tscn"),
]

@onready var lobby_ui: Control = $LobbyUI
@onready var map_option: OptionButton = get_node_or_null("LobbyUI/Panel/VBox/MapOption")
@onready var ip_input: LineEdit = $LobbyUI/Panel/VBox/JoinRow/IPInput
@onready var status_label: Label = $LobbyUI/Panel/VBox/StatusLabel
@onready var map_container: Node3D = $MapContainer
@onready var players_container: Node3D = $Players

var _current_map: Node3D = null
var _spawn_index: int = 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)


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
	if map_option != null:
		idx = clampi(map_option.selected, 0, MAPS.size() - 1)
	_current_map = MAPS[idx].instantiate()
	map_container.add_child(_current_map)


func _spawn_player(peer_id: int) -> void:
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.name = str(peer_id)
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
