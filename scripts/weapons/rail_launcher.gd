extends Node

const Charge := preload("res://scripts/weapons/rail_charge.gd")
const COOLDOWN_MS := 800
var pawn
var shots := {}
var _serial := 0
var _ready_at := 0


func _ready() -> void:
	pawn = get_parent()
	set_multiplayer_authority(1)


func _equipped() -> bool:
	return pawn.current_weapon == 5 and pawn.has_weapon(5) and not pawn.is_dead and pawn._force.blinded_timer <= 0


func fire(sticky: bool) -> void:
	if not _equipped() or pawn._fire_cooldown > 0:
		return
	if pawn.rail_charges <= 0:
		pawn._arena_audio.play("weapon", "railchargeempty01.wav", -6.0, "td_beep.wav")
		return
	var camera: Camera3D = pawn.camera
	var aim := camera.global_position - camera.global_basis.z * 240.0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, aim, 0xffffffff, [pawn.get_rid()])
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	aim = hit.get("position", aim)
	var parts: Dictionary = pawn._tp_blasters if pawn.is_third_person else pawn._fp_blasters
	var origin: Vector3 = parts[5].muzzle.global_position
	if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
		origin = pawn.head.global_position
		if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
			aim = origin - camera.global_basis.z
	pawn._fire_cooldown = COOLDOWN_MS * 0.001
	_request.rpc_id(1, origin, aim, sticky, pawn._force._life)


@rpc("any_peer", "call_local", "reliable")
func _request(origin: Vector3, aim: Vector3, sticky: bool, life: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != pawn.get_multiplayer_authority():
		return
	var now := Time.get_ticks_msec()
	if now < _ready_at or not _equipped() or pawn.rail_charges < 1 or life != pawn._force._life:
		return
	var eye: Vector3 = pawn.head.global_position
	if not origin.is_finite() or not aim.is_finite() or eye.distance_to(aim) > 260:
		return
	var ray := PhysicsRayQueryParameters3D.create(eye, origin, 0xffffffff, [pawn.get_rid()])
	if eye.distance_to(origin) > 1.6 or not pawn.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		origin = eye
	var direction := origin.direction_to(aim)
	if not direction.is_normalized():
		return
	_ready_at = now + COOLDOWN_MS
	_serial += 1
	_launch.rpc(_serial, origin, direction, sticky, pawn.rail_charges - 1)


@rpc("authority", "call_local", "reliable")
func _launch(id: int, origin: Vector3, direction: Vector3, sticky: bool, remaining: int) -> void:
	pawn.rail_charges = remaining
	var shot := Charge.new()
	shots[id] = shot
	add_child(shot)
	shot.launch(id, origin, direction, sticky, pawn)
	pawn._arena_audio.play("weapon", "railchargefire01.wav", -3.0, "rifle_fire.wav")
	if pawn.current_weapon == 5:
		pawn._flash(5)
		pawn._recoil_kick = 1.8
		pawn._idle_timer = 0.0


@rpc("authority", "call_local", "reliable")
func attach(id: int, point: Vector3, normal: Vector3, target_id: int, anchor: Vector3) -> void:
	if shots.has(id):
		shots[id].attach(point, normal, target_id, anchor)


@rpc("authority", "call_local", "reliable")
func finish(id: int, point: Vector3, explode: bool) -> void:
	var shot: Node = shots.get(id)
	shots.erase(id)
	if shot:
		shot.stop_trail()
	if not explode:
		if shot:
			shot.queue_free()
		return
	# A late joiner can receive an explosion without having seen the launch.
	if not shot:
		shot = Charge.new()
		add_child(shot)
	shot.burst(point)
