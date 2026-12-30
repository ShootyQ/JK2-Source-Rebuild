extends Node3D

const Grid := preload("res://scripts/maps/ramp_grid.gd")
var grid: Grid
const ArenaAudio := preload("res://scripts/audio/arena_audio.gd")
const Prop := preload("res://scripts/player/force_debris.gd")
const Item := preload("res://scripts/maps/oasis_pickup.gd")
const Visual := preload("res://scripts/maps/oasis_props.gd")
const FX := preload("res://scripts/water_fx.gd")
const Layout := preload("res://scripts/maps/oasis_layout.gd")
@export var pickup_respawn := 25.0
@export var ammo_respawn := 10.0
@export var weapon_respawn := 20.0
@export var debris_respawn := 20.0
@export var energy_per_box := 20
var items: Array[Item] = []
var bodies: Array[Prop] = []
var layout: Array = []
var _peers := {}
var _built := false
var _interval := 0.0
var _sequence := 0
var _previous := {}
var _moving := {}
var _last_received := {}


func _ready() -> void:
	add_to_group("oasis_interactions")
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_remove_peer)
	else:
		_subscribe.rpc_id(1)


func _remove_peer(id: int) -> void:
	_peers.erase(id)


func populate(map: Node3D) -> void:
	if not multiplayer.is_server():
		return
	# The waterfall is anchored after two physics frames.
	for i in 3:
		await get_tree().physics_frame
	build(Layout.generate(map, Layout.original_layout()))


func build(entries: Array) -> void:
	if _built:
		return
	layout = entries
	for entry in layout:
		var kind: String = entry[0]
		if kind == "ramp_grid":
			grid = Grid.new()
			grid.name = "RampGrid"
			add_child(grid)
			grid.setup(entry)
		elif kind == "rack":
			Visual.rack(self, entry)
		elif kind in ["rock", "cargo", "scrap"]:
			var body := Prop.new()
			body.name = "Debris%d" % bodies.size()
			body.position = entry[1]
			body.respawn_seconds = debris_respawn
			body.managed = true
			body.material_kind = kind
			body.freeze = not multiplayer.is_server()
			Visual.debris(body, kind, bodies.size())
			bodies.append(body)
			add_child(body)
		else:
			var item := Item.new()
			item.kind = kind
			item.index = items.size()
			item.name = "Supply%d" % item.index
			item.position = entry[1]
			item.dropped = entry.size() > 2
			item.active = not item.dropped
			items.append(item)
			add_child(item)
	_built = true
	preload("res://scripts/maps/oasis_plants.gd").dress(get_parent(), entries)
	if multiplayer.is_server():
		for peer in _peers:
			_send_layout(peer)


@rpc("any_peer", "call_remote", "reliable")
func _subscribe() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or peer <= 1 or _peers.has(peer):
		return
	_peers[peer] = true
	if _built:
		_send_layout(peer)


func _send_layout(peer: int) -> void:
	var states := []
	for item in items:
		states.append([item.global_position, item.active, item.lit, item.get_meta("pull_version"), item.loot])
	var poses := {}
	for i in bodies.size():
		poses[i] = [bodies[i].global_transform, bodies[i].cooldown(), bodies[i].in_flight()]
	_initialize_peer.rpc_id(peer, layout, states, poses, _sequence, grid != null and grid.powered, grid.remaining if grid else 0.0)


@rpc("authority", "call_remote", "reliable")
func _initialize_peer(entries: Array, states: Array, poses: Dictionary, seq: int, live: bool, remaining: float) -> void:
	build(entries)
	if grid:
		grid.apply(live,remaining,false)
	for i in states.size():
		items[i].apply_state.callv(states[i])
	_settle(poses, seq)


# Only play transitions, never the initial late-join snapshot.
func _item_sound(item: Item) -> void:
	if item.kind == "switch":
		if not item.active:
			ArenaAudio.at(self, item.global_position, "lvrclik1.wav" if item.lit else "lvrclik2.wav", -4.0)
	elif item.active and not item.dropped:
		ArenaAudio.at(self, item.global_position, "activate02.wav", -11.0)


func publish_item(item: Item) -> void:
	_item_sound(item)
	var version := int(item.get_meta("pull_version")) + 1
	item.apply_state(item.global_position, item.active, item.lit, version, item.loot)
	for peer in _peers:
		_update_item.rpc_id(peer, item.index, item.global_position, item.active, item.lit, version, item.loot)


@rpc("authority", "call_remote", "reliable")
func _update_item(index: int, point: Vector3, active: bool, lit: bool, version: int, loot: Dictionary) -> void:
	items[index].apply_state(point, active, lit, version, loot)
	_item_sound(items[index])


func drop_pack(pawn: Node3D) -> void:
	if not multiplayer.is_server() or not _built:
		return
	var chosen: Item
	for item in items:
		if item.dropped and item.kind == "pack" and (chosen == null or item.timer < chosen.timer):
			chosen = item
	if chosen == null:
		return
	var start := pawn.global_position + Vector3.UP
	var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 100)
	var excluded: Array[RID] = []
	for player in get_tree().get_nodes_in_group("players"):
		excluded.append(player.get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	chosen.global_position = hit.position + Vector3.UP * 0.45
	chosen.loot = pawn.pack_contents()
	chosen.active = true
	chosen.timer = pickup_respawn
	publish_item(chosen)


func _physics_process(delta: float) -> void:
	if not _built or not multiplayer.is_server():
		return
	_interval += delta
	if _interval < 1.0 / 15.0:
		return
	var elapsed := _interval
	_interval = 0.0
	var players := get_tree().get_nodes_in_group("players")
	for item in items:
		if item.timer > 0:
			item.timer = maxf(0, item.timer - elapsed)
			if item.timer <= 0:
				item.active = not item.dropped
				publish_item(item)
		if not item.active or item.kind == "switch":
			continue
		for pawn in players:
			var origin: Vector3 = pawn.global_position + Vector3.UP * 0.8
			if origin.distance_squared_to(item.global_position) > 1.4 or not item.can_force_pull(pawn):
				continue
			if pawn._force._visible_target(origin, item.global_position, item):
				item.force_pull(pawn)
				break
	if not _peers.is_empty():
		_send_motion()


func _send_motion() -> void:
	_sequence += 1
	var motion := {}
	var settled := {}
	for i in bodies.size():
		var body := bodies[i]
		var pose := body.global_transform
		if not body.sleeping and not pose.is_equal_approx(_previous.get(i, Transform3D.IDENTITY)):
			motion[i] = [pose, body.cooldown(), body.in_flight()]
			_moving[i] = true
		elif _moving.has(i) or not pose.is_equal_approx(_previous.get(i, Transform3D.IDENTITY)):
			settled[i] = [pose, body.cooldown(), body.in_flight()]
			_moving.erase(i)
		_previous[i] = pose
	for peer in _peers:
		if not motion.is_empty():
			_track.rpc_id(peer, motion, _sequence)
		if not settled.is_empty():
			_settle.rpc_id(peer, settled, _sequence)


@rpc("authority", "call_remote", "unreliable_ordered")
func _track(poses: Dictionary, seq: int) -> void:
	if not _built:
		return
	for i in poses:
		if seq > _last_received.get(i, -1):
			_last_received[i] = seq
			bodies[i].follow(poses[i][0], poses[i][1], false, poses[i][2])


@rpc("authority", "call_remote", "reliable")
func _settle(poses: Dictionary, seq: int) -> void:
	for i in poses:
		if seq > _last_received.get(i, -1):
			_last_received[i] = seq
			bodies[i].follow(poses[i][0], poses[i][1], true, poses[i][2])


func prop_effect(point: Vector3, kind: String, hit: bool) -> void:
	_prop_effect(point, kind, hit)
	for peer in _peers:
		_prop_effect.rpc_id(peer, point, kind, hit)


@rpc("authority", "call_remote", "unreliable")
func _prop_effect(point: Vector3, kind: String, hit: bool) -> void:
	Prop.DarkFX.debris(self, point, kind, hit)


func splash(point: Vector3) -> void:
	_splash(point)
	for peer in _peers:
		_splash.rpc_id(peer, point)


@rpc("authority", "call_remote", "reliable")
func _splash(point: Vector3) -> void:
	ArenaAudio.at(self, point, "water_splash.wav", -7.0)
	if get_parent().has_method("add_water_wave"):
		get_parent().add_water_wave(point, Vector2.ZERO, 0.9)
	var spray := CPUParticles3D.new()
	spray.mesh = FX.spray()
	spray.amount = 20
	spray.one_shot = true
	spray.explosiveness = 0.96
	spray.lifetime = 0.55
	spray.direction = Vector3.UP
	spray.spread = 52
	spray.initial_velocity_min = 1.6
	spray.initial_velocity_max = 4.2
	spray.scale_amount_min = 0.025
	spray.scale_amount_max = 0.08
	spray.finished.connect(spray.queue_free)
	add_child(spray)
	spray.global_position = point
	spray.emitting = true
