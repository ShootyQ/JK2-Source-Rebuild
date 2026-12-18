extends RigidBody3D

# Attach to a movable map prop with a stable node path on every peer.
# The host resolves one impact and sends poses for managed map bodies.
@export var respawn_seconds := 20.0
const DarkFX := preload("res://scripts/player/dark_fx.gd")
@export_enum("rock", "cargo", "scrap") var material_kind := "rock"
var managed := false
var _model := Node3D.new()
var _remote_spin := false
var _home: Transform3D
var _goal: Transform3D
var _age := 0.0
var _previous: Vector3
var _pools: Array[Area3D] = []
@export var impact_damage := 32.0
@export var launch_speed := 34.0
var _attacker := 0
var _remaining := 0.0


func _ready() -> void:
	# Spin the visible parts independently of the collision shapes and rest pose.
	for part in get_children():
		if part is MeshInstance3D:
			remove_child(part)
			_model.add_child(part)
	add_child(_model)
	_home = global_transform
	_goal = _home
	_previous = global_position
	add_to_group("force_debris")
	add_to_group("force_object")
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_hit)


func can_launch() -> bool:
	return (not freeze or (managed and not multiplayer.is_server())) and not is_queued_for_deletion() and _remaining <= 0.0


func launch_at(point: Vector3, attacker: int) -> void:
	if not multiplayer.is_server() or not can_launch():
		return
	var offset := point - global_position
	var travel := maxf(0.05, offset.length() / launch_speed)
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var velocity := offset / travel + Vector3.UP * gravity * gravity_scale * travel * 0.5
	if managed:
		_launch(global_position, velocity, attacker)
	else:
		_launch.rpc(global_position, velocity, attacker)


@rpc("authority", "call_local", "reliable")
func _launch(start: Vector3, velocity: Vector3, attacker: int) -> void:
	global_position = start
	sleeping = false
	linear_velocity = velocity
	_effect(false)
	_attacker = attacker
	_remote_spin = not multiplayer.is_server()
	_remaining = 2.0
	_age = 0.0


func _physics_process(delta: float) -> void:
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining > 0.0 and (in_flight() if multiplayer.is_server() else _remote_spin):
		_model.rotation = Vector3(2, 0, -1) * (2.0 - _remaining) * TAU
	elif not _model.rotation.is_zero_approx():
		_model.rotation = Vector3.ZERO
	if not managed:
		return
	if not multiplayer.is_server():
		if not global_transform.is_equal_approx(_goal):
			global_transform = global_transform.interpolate_with(_goal, minf(1, 22 * delta))
		return
	for area in _pools:
		var y: float = area.get_meta("surface_y")
		if _previous.y > y and global_position.y <= y:
			var point := _previous.lerp(global_position, inverse_lerp(_previous.y, global_position.y, y))
			if area.contains_surface(Vector2(point.x, point.z)):
				get_parent().splash(point)
				break
	_previous = global_position
	if _age > 0 or _remaining > 0 or global_position.distance_squared_to(_home.origin) > 1:
		_age += delta
	if _age >= respawn_seconds or global_position.y < _home.origin.y - 80:
		for pawn in get_tree().get_nodes_in_group("players"):
			if pawn.global_position.distance_squared_to(_home.origin) < 2.25:
				return
		_attacker = 0
		_remaining = 0
		_age = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_transform = _home
		_previous = _home.origin
		sleeping = false


func in_flight() -> bool:
	return _attacker != 0 and not sleeping and _remaining > 0.0


func cooldown() -> float:
	return _remaining


func follow(pose: Transform3D, remaining: float, snap: bool, spinning := false) -> void:
	_remote_spin = spinning
	_remaining = remaining
	_goal = pose
	if snap or global_position.distance_squared_to(pose.origin) > 16:
		global_transform = pose


func enter_water(area: Area3D) -> void:
	if area.has_method("contains_surface") and not _pools.has(area):
		_pools.append(area)


func exit_water(area: Area3D) -> void:
	_pools.erase(area)


func _effect(hit: bool) -> void:
	if managed:
		get_parent().prop_effect(global_position, material_kind, hit)
	elif hit:
		_impact.rpc(global_position)
	else:
		DarkFX.debris(get_parent(), global_position, material_kind, false)


@rpc("authority", "call_local", "unreliable")
func _impact(point: Vector3) -> void:
	_remote_spin = false
	DarkFX.debris(get_parent(), point, material_kind, true)


func _hit(body: Node) -> void:
	if not multiplayer.is_server():
		return
	if _remaining <= 0.0 or _attacker == 0:
		if managed and body.is_in_group("players"):
			var away: Vector3 = global_position - body.global_position
			away.y = 0
			apply_central_impulse(away.normalized() * 1.8)
		return
	_effect(true)
	if body.has_method("take_damage"):
		body.take_damage(impact_damage, _attacker, "Force Throw")
	_attacker = 0
