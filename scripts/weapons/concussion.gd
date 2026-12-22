extends Node

const FX := preload("res://scripts/weapons/concussion_fx.gd")
const COST := 4
const RADIUS := 4.5
const COOLDOWN_MS := 800
var pawn
var _ready_at := 0


func _ready() -> void:
	pawn = get_parent()
	set_multiplayer_authority(1)


func _equipped() -> bool:
	return pawn.current_weapon == 8 and pawn.has_weapon(8) and not pawn.is_dead and pawn._force.blinded_timer <= 0


func fire(focused: bool) -> void:
	if not _equipped() or pawn._fire_cooldown > 0:
		return
	if pawn.power_cells < COST:
		pawn._arena_audio.play("weapon", "td_beep.wav", -6.0)
		return
	var camera: Camera3D = pawn.camera
	var aim := camera.global_position - camera.global_basis.z * 240.0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, aim, 0xffffffff, [pawn.get_rid()])
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	aim = hit.get("position", aim)
	var parts: Dictionary = pawn._tp_blasters if pawn.is_third_person else pawn._fp_blasters
	var origin: Vector3 = parts[8].muzzle.global_position
	if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
		origin = pawn.head.global_position
		if (aim - origin).dot(-camera.global_basis.z) <= 0.0:
			aim = origin - camera.global_basis.z
	pawn._fire_cooldown = COOLDOWN_MS * 0.001
	_request.rpc_id(1, origin, aim, focused, pawn._force._life)


@rpc("any_peer", "call_local", "reliable")
func _request(origin: Vector3, aim: Vector3, focused: bool, life: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != pawn.get_multiplayer_authority():
		return
	var now := Time.get_ticks_msec()
	if now < _ready_at or not _equipped() or pawn.power_cells < COST or life != pawn._force._life:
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
	var end := origin + direction * 240.0
	var space: PhysicsDirectSpaceState3D = pawn.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, 0xffffffff, [pawn.get_rid()]))
	if not hit.is_empty():
		end = hit.position
	# Safety fire ends at cover without producing a surface hit.
	var normal: Vector3 = Vector3.ZERO if focused else hit.get("normal", Vector3.ZERO)
	_show.rpc(origin, end, focused, normal, pawn.power_cells - COST)
	if not hit.is_empty() and (not focused or hit.collider.is_in_group("players")):
		_impact(end + hit.normal * 0.04, direction, hit.collider, focused)


func _impact(point: Vector3, direction: Vector3, direct: Object, focused: bool) -> void:
	for body in get_tree().get_nodes_in_group("players"):
		if body.multiplayer != multiplayer or body.is_dead:
			continue
		var strength := 1.0
		var push := direction
		if body != direct:
			if focused:
				continue
			var center: Vector3 = body.global_position + Vector3.UP * 0.85
			strength -= point.distance_to(center) / RADIUS
			if strength <= 0:
				continue
			var ray := PhysicsRayQueryParameters3D.create(point, center)
			var blocker: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(ray)
			if not blocker.is_empty() and blocker.collider != body:
				continue
			push = point.direction_to(center)
		body.take_damage((100.0 if focused else 80.0) * strength, pawn.get_multiplayer_authority(), "Concussion Rifle")
		push.y = maxf(push.y, 0.25)
		pawn._force._push(body, push.normalized() * strength * 14.0)


@rpc("authority", "call_local", "reliable")
func _show(origin: Vector3, end: Vector3, focused: bool, normal: Vector3, remaining: int) -> void:
	pawn.power_cells = remaining
	pawn._arena_audio.concussion(focused, not normal.is_zero_approx(), end)
	if pawn.current_weapon == 8:
		pawn._flash(8)
		pawn._recoil_kick = 0.85 if focused else 2.1
		pawn._idle_timer = 0.0
	FX.fire(self, origin, end, focused, normal, RADIUS)
