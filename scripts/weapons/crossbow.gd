extends Node

const Bolt := preload("res://scripts/weapons/blaster_bolt.gd")
const STEP_MS := 350
const COLOR := Color(0.14, 1.0, 0.38)
var pawn
var started := -1
var _host_start := -1
var _ready_at := 0


func _ready() -> void:
	pawn = get_parent()
	set_multiplayer_authority(1)


static func count_for(elapsed_ms: int, cells: int) -> int:
	if cells < 1:
		return 0
	return 1 + 2 * mini(clampi(elapsed_ms / STEP_MS, 0, 2), (cells - 1) / 2)


func count() -> int:
	return count_for(Time.get_ticks_msec() - started, pawn.power_cells) if started >= 0 else 0


func usable() -> bool:
	return pawn.current_weapon == 4 and pawn.has_weapon(4) and not pawn.is_dead and pawn._force.blinded_timer <= 0 and pawn.power_cells > 0


func begin() -> void:
	if started >= 0 or not usable() or pawn._fire_cooldown > 0:
		return
	started = Time.get_ticks_msec()
	_prime.rpc_id(1)
	pawn._arena_audio.play("charge", "bcchargeup.wav", -7.0, "saber_hum.wav", 1.0, true)


func cancel() -> void:
	started = -1
	_host_start = -1
	if pawn._arena_audio.channels.has("charge"):
		pawn._arena_audio.channels.charge.stop()


func reset() -> void:
	cancel()
	_ready_at = 0


func release(secondary: bool) -> void:
	if (secondary and started >= 0) or (not secondary and started < 0):
		return
	if not usable() or pawn._fire_cooldown > 0:
		cancel()
		return
	var camera: Camera3D = pawn.camera
	var aim := camera.global_position - camera.global_basis.z * 180.0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, aim, 0xffffffff, [pawn.get_rid()])
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	aim = hit.get("position", aim)
	var parts: Dictionary = pawn._tp_blasters if pawn.is_third_person else pawn._fp_blasters
	var origin: Vector3 = parts[4].muzzle.global_position
	var direction := (aim - origin).normalized()
	if direction.dot(-camera.global_basis.z) < 0.1:
		origin = pawn.head.global_position
		direction = -camera.global_basis.z
	pawn._fire_cooldown = 0.5 if secondary else 0.42
	_request.rpc_id(1, origin, direction, secondary, 1 if secondary else count())
	cancel()


func _owner_request() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == pawn.get_multiplayer_authority()


@rpc("any_peer", "call_local", "reliable")
func _prime() -> void:
	if _owner_request() and usable():
		_host_start = Time.get_ticks_msec()


@rpc("any_peer", "call_local", "reliable")
func _request(origin: Vector3, direction: Vector3, secondary: bool, requested: int) -> void:
	if not _owner_request() or not usable() or not origin.is_finite() or not direction.is_finite() or not direction.is_normalized():
		return
	var now := Time.get_ticks_msec()
	var held := _host_start
	_host_start = -1
	if now < _ready_at or (not secondary and (held < 0 or requested not in [1,3,5])):
		return
	var eye: Vector3 = pawn.head.global_position
	if eye.distance_to(origin) > 1.6:
		origin = eye
	var ray := PhysicsRayQueryParameters3D.create(eye, origin, 0xffffffff, [pawn.get_rid()])
	if not pawn.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		origin = eye
	# Allow a little network jitter at the two charge thresholds.
	var shots := 1 if secondary else mini(requested, count_for(now - held + 60, pawn.power_cells))
	_ready_at = now + (500 if secondary else 420)
	_volley.rpc(origin, direction, secondary, shots)


@rpc("authority", "call_local", "reliable")
func _volley(origin: Vector3, direction: Vector3, secondary: bool, shots: int) -> void:
	if multiplayer.is_server() or pawn.is_multiplayer_authority():
		pawn.power_cells = maxi(0, pawn.power_cells - shots)
	var scene := get_tree().current_scene
	if scene == null:
		scene = pawn.get_parent()
	var axis := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	for i in shots:
		var bolt := Bolt.new()
		bolt.wall_bounces = 2 if secondary else 0
		bolt.visible = not pawn._force.concealed_from_viewer()
		scene.add_child(bolt)
		var angle := deg_to_rad(4.0 * (i - (shots - 1) * 0.5))
		bolt.setup(origin, direction.rotated(axis, angle), 72.0, COLOR, 40.0, pawn.get_rid(), pawn.get_multiplayer_authority(), "Crossbow")
	pawn._arena_audio.play("weapon", "bcfire02.wav" if secondary else "bcfire01.wav", -3.0, "rifle_fire.wav")
	if pawn.current_weapon == 4:
		pawn._flash(4)
		pawn._recoil_kick = 0.95 + shots * 0.13
		pawn._idle_timer = 0.0
