extends RigidBody3D

# Attach to a movable map prop with a stable node path on every peer.
# The host resolves one impact. Phase 7 owns placement and respawning.
@export var impact_damage := 32.0
@export var launch_speed := 34.0
var _attacker := 0
var _remaining := 0.0


func _ready() -> void:
	add_to_group("force_debris")
	add_to_group("force_object")
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_hit)


func can_launch() -> bool:
	return not freeze and not is_queued_for_deletion() and _remaining <= 0.0


func launch_at(point: Vector3, attacker: int) -> void:
	if not multiplayer.is_server() or not can_launch():
		return
	var offset := point - global_position
	var travel := maxf(0.05, offset.length() / launch_speed)
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var velocity := offset / travel + Vector3.UP * gravity * gravity_scale * travel * 0.5
	_launch.rpc(global_position, velocity, attacker)


@rpc("authority", "call_local", "reliable")
func _launch(start: Vector3, velocity: Vector3, attacker: int) -> void:
	global_position = start
	sleeping = false
	linear_velocity = velocity
	_attacker = attacker
	_remaining = 2.0


func _physics_process(delta: float) -> void:
	_remaining = maxf(0.0, _remaining - delta)


func _hit(body: Node) -> void:
	if _remaining <= 0.0 or not multiplayer.is_server() or _attacker == 0:
		return
	if body.has_method("take_damage"):
		body.take_damage(impact_damage, _attacker, "Force Throw")
	_attacker = 0
