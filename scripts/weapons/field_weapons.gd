extends Node

const Bolt := preload("res://scripts/weapons/blaster_bolt.gd")
const Blast := preload("res://scripts/weapons/thermal_detonator.gd")
const Visual := preload("res://scripts/weapons/blaster_visual.gd")
const Audio := preload("res://scripts/audio/arena_audio.gd")
const REACH := 2.6
const ARM_TIME := 1.5
const FUSE := 3.0
const TRIGGER := 1.8
const RADIUS := 6.0
var pawn
var mines := {}
var _scan_elapsed := 0.0
var _serial := 0
var _ready_at := 0
var _repeater_tick := 0
var _notice := ""
var _notice_until := 0
var _placed_at := -1000


func _ready() -> void:
	pawn = get_parent()
	set_multiplayer_authority(1)
	set_physics_process(false)


func _usable(slot: int, alt: bool) -> bool:
	if pawn.is_dead or pawn.current_weapon != slot or not pawn.has_weapon(slot) or pawn._force.blinded_timer > 0:
		return false
	if slot == 9:
		return pawn.sequencers > 0
	return slot == 10 and pawn.power_cells >= (3 if alt else 1)


func _delay(slot: int, alt: bool) -> int:
	return 650 if slot == 9 else (320 if alt else 100)


func fire(alt: bool) -> void:
	var slot: int = pawn.current_weapon
	if slot == 9 and pawn.sequencers <= 0:
		_feedback("NO SEQUENCERS")
		return
	# Six physics steps can leave a tiny positive remainder at 60 Hz.
	if pawn._fire_cooldown > 0.000001 or not _usable(slot, alt):
		return
	var camera: Camera3D = pawn.camera
	var end := camera.global_position - camera.global_basis.z * 180.0
	var hit := _ray(camera.global_position, end)
	var eye: Vector3 = pawn.head.global_position
	var direction := eye.direction_to(hit.get("position", end))
	var origin := eye
	if slot == 10:
		var parts: Dictionary = pawn._tp_blasters if pawn.is_third_person else pawn._fp_blasters
		origin = parts[10].muzzle.global_position
		pawn._fire_cooldown = _delay(slot, alt) * 0.001
	_request.rpc_id(1, slot, alt, origin, direction, pawn._force._life)


func _ray(start: Vector3, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end, 0xffffffff, [pawn.get_rid()])
	return pawn.get_world_3d().direct_space_state.intersect_ray(query)


func _placement(eye: Vector3, direction: Vector3) -> Dictionary:
	# Prefer the aimed surface. On a miss, reach down in front of the
	# player. Cast from the eye so a ledge or wall cannot be bypassed.
	var hit := _ray(eye, eye + direction * REACH)
	if hit.is_empty():
		var forward := Vector3(direction.x, 0, direction.z).normalized()
		var drop := (forward * 1.55 + Vector3.DOWN * 1.65).normalized()
		hit = _ray(eye, eye + drop * REACH)
		if hit.is_empty() or hit.normal.y < 0.4:
			return {}
	if not hit.collider is StaticBody3D or hit.normal.is_zero_approx():
		return {}
	return hit


func placement_dip() -> float:
	var elapsed := Time.get_ticks_msec() - _placed_at
	return 1.0 - smoothstep(100.0, 530.0, float(elapsed))


func notice() -> String:
	return _notice if Time.get_ticks_msec() < _notice_until else ""


@rpc("authority", "call_local", "reliable")
func _feedback(message: String) -> void:
	_notice = message
	_notice_until = Time.get_ticks_msec() + 1400


@rpc("any_peer", "call_local", "reliable")
func _request(slot: int, alt: bool, origin: Vector3, direction: Vector3, life: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != pawn.get_multiplayer_authority():
		return
	var now := Time.get_ticks_msec()
	if life != pawn._force._life or now < _ready_at or not _usable(slot, alt):
		return
	# Match the player's physics cooldown even during catch-up frames.
	# Allow one tick of jitter without accumulating early shots.
	var tick := Engine.get_physics_frames()
	if slot == 10 and tick + 1 < _repeater_tick:
		return
	if not origin.is_finite() or not direction.is_finite() or not direction.is_normalized():
		return
	var eye: Vector3 = pawn.head.global_position
	if slot == 9:
		var owner_id: int = pawn.get_multiplayer_authority()
		if mines.size() >= 12:
			_feedback.rpc_id(owner_id, "12 CHARGES ACTIVE")
			return
		var hit := _placement(eye, direction)
		if hit.is_empty():
			_feedback.rpc_id(owner_id, "NO SURFACE IN REACH")
			return
		for mine in mines.values():
			if mine.point.distance_to(hit.position) < 0.28:
				_feedback.rpc_id(owner_id, "CHARGE ALREADY HERE")
				return
		_serial += 1
		_place.rpc(_serial, hit.position, hit.normal, alt, pawn.sequencers - 1)
	else:
		if origin.distance_to(eye) > 1.6 or not _ray(eye, origin).is_empty():
			origin = eye
		var target := _ray(eye, eye + direction * 180.0)
		var aim: Vector3 = target.get("position", eye + direction * 180.0)
		if (aim - origin).dot(direction) < 0.1:
			origin = eye
		_volley.rpc(origin, origin.direction_to(aim), alt, pawn.power_cells - (3 if alt else 1))
	if slot == 10:
		_repeater_tick = maxi(tick, _repeater_tick) + ceili(_delay(slot, alt) * Engine.physics_ticks_per_second / 1000.0)
	else:
		_ready_at = now + _delay(slot, alt)


@rpc("authority", "call_local", "reliable")
func _volley(origin: Vector3, direction: Vector3, alt: bool, remaining: int) -> void:
	pawn.power_cells = remaining
	var axis := Vector3.UP if absf(direction.y) < 0.98 else Vector3.RIGHT
	var world := get_tree().current_scene
	for i in (3 if alt else 1):
		var bolt := Bolt.new()
		bolt.visible = not pawn._force.concealed_from_viewer()
		(world if world else pawn.get_parent()).add_child(bolt)
		var trajectory := direction
		if alt:
			# Equilateral spread around the crosshair, including vertical aim.
			var up := direction.cross(axis).cross(direction).normalized()
			var offset := up.rotated(direction, TAU * i / 3.0)
			trajectory = (direction + offset * tan(deg_to_rad(3.0))).normalized()
		bolt.setup(origin, trajectory, 85, Color(1, 0.73, 0.12), 15,
			pawn.get_rid(), pawn.get_multiplayer_authority(), "Imperial Repeater")
	pawn._arena_audio.play("weapon", "reptfire.wav", -4.0, "rifle_fire.wav")
	if pawn.current_weapon == 10:
		pawn._flash(10)
		pawn._recoil_kick = 0.85 if alt else 0.42
		pawn._idle_timer = 0.0


func sync_mines(peer: int) -> void:
	for id in mines:
		var mine: Dictionary = mines[id]
		_place.rpc_id(peer, id, mine.point, mine.normal, mine.proximity, -1)


@rpc("authority", "call_local", "reliable")
func _place(id: int, point: Vector3, normal: Vector3, proximity: bool, remaining: int) -> void:
	if mines.has(id):
		return
	var disc := Visual.field_model(Visual.DISC_PATH)
	disc.top_level = true
	add_child(disc)
	# The centered export's flat base is 6 cm below local +Y.
	disc.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), point + normal * 0.061)
	mines[id] = {"model": disc, "point": point, "normal": normal, "proximity": proximity, "age": 0.0}
	if remaining >= 0:
		pawn.sequencers = remaining
		if pawn.is_multiplayer_authority():
			_placed_at = Time.get_ticks_msec()
			pawn._fire_cooldown = _delay(9, proximity) * 0.001
			_feedback("PROXIMITY • ARMING" if proximity else "TIMED • 3 SECONDS")
		Audio.at(pawn, point, "thermclick01.wav", -4)
	set_physics_process(multiplayer.is_server())


func _visible_from(start: Vector3, body: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(start, body.global_position + Vector3.UP * 0.85)
	var hit: Dictionary = pawn.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider == body


func _physics_process(delta: float) -> void:
	_scan_elapsed += delta
	if _scan_elapsed < 0.05:
		return
	var players := get_tree().get_nodes_in_group("players")
	for id in mines.keys():
		var mine: Dictionary = mines[id]
		mine.age += _scan_elapsed
		if mine.age < (ARM_TIME if mine.proximity else FUSE):
			continue
		if mine.proximity and mine.age >= 60.0:
			_finish.rpc(id, false)
			continue
		var point: Vector3 = mine.model.global_position
		var triggered: bool = not mine.proximity and mine.age >= FUSE
		var victims := []
		for body in players:
			if body.multiplayer != multiplayer or body.is_dead:
				continue
			var distance := point.distance_to(body.global_position + Vector3.UP * 0.85)
			if distance >= RADIUS or not _visible_from(point, body):
				continue
			if mine.proximity and distance < TRIGGER:
				triggered = true
			victims.append(body)
		if not triggered:
			continue
		for body in victims:
			var offset: Vector3 = body.global_position + Vector3.UP * 0.85 - point
			var strength := 1.0 - offset.length() / RADIUS
			body.take_damage(125 * strength, pawn.get_multiplayer_authority(), "Sequencer Charge")
			pawn._force._push(body, offset.normalized() * strength * 14)
		_finish.rpc(id, true)
	_scan_elapsed = 0.0


@rpc("authority", "call_local", "reliable")
func _finish(id: int, explode: bool) -> void:
	if not mines.has(id):
		return
	var disc: Node3D = mines[id].model
	mines.erase(id)
	disc.queue_free()
	if mines.is_empty():
		set_physics_process(false)
	if explode and get_tree().current_scene:
		var effect := Blast.new()
		effect.top_level = true
		add_child(effect)
		effect.global_position = disc.global_position
		effect._blast_effects(get_tree().current_scene, disc.global_position, "explosion.wav")
