extends Node

const NeutralFX := preload("res://scripts/player/neutral_fx.gd")
const Settings := preload("res://scripts/settings/user_settings.gd")
const Profiles := preload("res://scripts/player/character_profiles.gd")
const ArenaAudio := preload("res://scripts/audio/arena_audio.gd")
const BURST_SHADER := preload("res://shaders/plasma_impact_burst.gdshader")

# Full 1997 JK: Dark Forces II Force Power runtime for a jk_player:
# Handles all 14 Neutral / Light / Dark powers, star-level scaling, ongoing buffs/debuffs,
# Force Absorb & Protection interactions, 3D VFX, and server-authoritative MP combat!
var player: CharacterBody3D

# Equipped power inventory (cycled with Z / X, cast with F)
var equipped_list: Array[String] = []
var equipped_index: int = 0

# Ongoing self-buff timers
var speed_timer: float = 0.0
var seeing_timer: float = 0.0
var _scan_delay := 0.0
var _markers: Array[Node3D] = []
var _launch_flash := 0.0
const FLASH_TIME := 0.34
var persuasion_timer: float = 0.0
var absorb_timer: float = 0.0
var protection_timer: float = 0.0
var protection_shields: float = 0.0
var deadly_sight_active: bool = false

# Debuffs received from enemy Jedi
var blinded_timer: float = 0.0
var gripped_timer: float = 0.0
var _grip_damage := 0.0
var _grip_hits := 0
var _grip_source: Node
var _grip_victim: Node
var _sight_hits := 0
# DF2 damage totals are documented. Pulse timing is a tuning assumption.
const SIGHT_INTERVAL := 0.5
var _grip_attacker: int = 0
var _grip_tick: float = 0.0

# Continuous channel timers
var _lightning_tick: float = 0.0
var _ds_tick: float = 0.0
var _heal_flash: float = 0.0
var _cast_cooldown: float = 0.0

# Visual aura nodes attached to player
var _seeing_light: OmniLight3D
var _protection_bubble: MeshInstance3D
var _absorb_ring: MeshInstance3D


# Reliable ordered requests carry intent only. Resolve remote casts in physics,
# after the movement synchronizer has applied the latest body and head transforms.
const COOLDOWNS := {"healing": 0.45, "pull": 0.4, "blinding": 0.5, "throw": 0.45,
	"grip": 0.55, "destruction": 0.65}
const TARGETED := ["pull", "grip", "blinding", "throw"]
var _aim_power := ""
var _aim_action := ""
var _released := false
var _lock: Node3D
var _lock_life := -1
var _aim_hint := ""
var _pending: Dictionary = {}
var _serial := 0
var _processed := 0
var _last_request := 0
var _life := 0
var _predict_jump := 0
var _predict_speed := 0
var _jump_delay := 0.0
var _jump_action := ""
var _jump_elapsed := 0.0
var _jump_release := false
var _impact_delay := 0.0
const TAP_WINDOW := 0.18
const CHARGE_TIME := 2.0
var _ground_grace := 0.0
var _local_lightning := 0.0
var _refresh := 0.0


func setup(p_player: CharacterBody3D) -> void:
	player = p_player
	# Movement belongs to the player's peer, but only peer 1 publishes combat results.
	set_multiplayer_authority(1)
	if not multiplayer.is_server():
		_request_state.rpc_id(1)
	_rebuild_equipped_list()
	_build_aura_nodes()


func _rebuild_equipped_list() -> void:
	equipped_list.clear()
	var powers: Dictionary = player.get("force_powers")
	var order: Array[String] = [
		"jump", "speed", "seeing", "pull",
		"healing", "persuasion", "blinding", "absorb", "protection",
		"throw", "grip", "lightning", "destruction", "deadly_sight",
	]
	for pid in order:
		if int(powers.get(pid, 0)) > 0:
			equipped_list.append(pid)
	equipped_index = clampi(equipped_index, 0, maxi(0, equipped_list.size() - 1))


func _build_aura_nodes() -> void:
	if player == null:
		return
	_seeing_light = OmniLight3D.new()
	_seeing_light.light_color = Color(0.55, 0.85, 1.0, 1.0)
	_seeing_light.light_energy = 2.0
	_seeing_light.omni_attenuation = 0.65
	_seeing_light.omni_range = 28.0
	_seeing_light.shadow_enabled = false
	_seeing_light.visible = false
	_seeing_light.position = Vector3(0.0, 1.6, 0.0)
	player.add_child(_seeing_light)

	_protection_bubble = MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 1.05
	pm.height = 2.1
	pm.radial_segments = 20
	pm.rings = 12
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.22, 1.0, 0.56, 0.24)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.material = pmat
	_protection_bubble.mesh = pm
	_protection_bubble.position = Vector3(0.0, 1.05, 0.0)
	_protection_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_protection_bubble.visible = false
	player.add_child(_protection_bubble)

	_absorb_ring = MeshInstance3D.new()
	var am := TorusMesh.new()
	am.inner_radius = 0.65
	am.outer_radius = 0.82
	am.rings = 24
	am.ring_segments = 8
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(0.24, 0.86, 1.0, 0.55)
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.material = amat
	_absorb_ring.mesh = am
	_absorb_ring.position = Vector3(0.0, 1.0, 0.0)
	_absorb_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_absorb_ring.visible = false
	player.add_child(_absorb_ring)


func stars(pid: String) -> int:
	if player == null:
		return 0
	var powers: Dictionary = player.get("force_powers")
	return clampi(int(powers.get(pid, 0)), 0, 4)


func current_power_id() -> String:
	if equipped_list.is_empty():
		return ""
	return equipped_list[clampi(equipped_index, 0, equipped_list.size() - 1)]


func cycle_power(step: int) -> void:
	cancel_aim()
	if equipped_list.is_empty():
		return
	equipped_index = posmod(equipped_index + step, equipped_list.size())
	_denied = false
	_notice = current_power_id()
	_notice_left = 1.4


func reset_life() -> void:
	_launch_flash = 0.0
	_scan_delay = 0.0
	_markers.clear()
	_notice_left = 0.0
	_remote_grip = 0.0
	_remote_sight = 0.0
	_remote_cooldown = 0.0
	interrupt_grip()
	_clear_grip()
	_sight_hits = 0
	cancel_aim()
	_life += 1
	_impact_delay = 0.0
	_pending.clear()
	_predict_jump = 0
	_predict_speed = 0
	_cast_cooldown = 0.0
	_jump_delay = 0.0
	_ground_grace = 0.0
	_lightning_tick = 0.0
	_local_lightning = 0.0
	_ds_tick = 0.0
	speed_timer = 0.0
	seeing_timer = 0.0
	persuasion_timer = 0.0
	absorb_timer = 0.0
	protection_timer = 0.0
	protection_shields = 0.0
	deadly_sight_active = false
	blinded_timer = 0.0
	gripped_timer = 0.0
	_heal_flash = 0.0
	_update_visual_auras(0.0)


func get_speed_multiplier() -> float:
	if speed_timer <= 0.0:
		return 1.0
	var s := maxi(1, stars("speed"))
	return 1.18 + float(s) * 0.14 # 1.32, 1.46, 1.60, 1.74


func get_jump_velocity() -> float:
	var s := stars("jump")
	if s <= 0:
		return float(player.get("jump_velocity"))
	return [11.8, 17.2, 21.0, 24.4, 27.6][s]


func begin_jump(action: String) -> bool:
	if not _jump_action.is_empty() or not _can_cast("jump") or not _can_launch():
		return false
	cancel_aim()
	_jump_action = action
	return true


func jump_speed(held: float) -> float:
	# A short tap gives full lift. Longer holds sweep from ordinary to full lift.
	if held <= TAP_WINDOW:
		return get_jump_velocity()
	var fraction := clampf((held - TAP_WINDOW) / (CHARGE_TIME - TAP_WINDOW), 0.0, 1.0)
	return lerpf(float(player.get("jump_velocity")), get_jump_velocity(), fraction)


# Run after swim drag and gravity so neither consumes the launch impulse.
func advance_jump(delta: float) -> void:
	if _jump_action.is_empty():
		return
	if not _can_launch() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		cancel_aim()
		return
	_jump_elapsed += delta
	if _jump_release or _jump_elapsed >= CHARGE_TIME:
		var lift := jump_speed(_jump_elapsed)
		cancel_aim()
		if cast_power("jump"):
			player.velocity.y = lift
			if is_gripped():
				player.velocity.x = 0.0
				player.velocity.z = 0.0


func charging_jump() -> bool:
	return not _jump_action.is_empty()


# Only the movement owner has slide collisions. Reports can damage only that
# owner's current life. The server determines thresholds, amount and cooldown.
func check_impact(before: Vector3) -> void:
	if _impact_delay > 0.0 or bool(player.get("is_in_water")):
		return
	var strongest := 0.0
	var normal_y := 0.0
	for i in player.get_slide_collision_count():
		var normal := player.get_slide_collision(i).get_normal()
		var speed := -before.dot(normal)
		if speed > strongest:
			strongest = speed
			normal_y = normal.y
	if strongest <= 15.0:
		return
	if multiplayer.is_server():
		_apply_impact(strongest, normal_y)
	else:
		_report_impact.rpc_id(1, strongest, normal_y, _life)
		_impact_delay = 0.3


@rpc("any_peer", "call_remote", "reliable")
func _report_impact(speed: float, normal_y: float, life: int) -> void:
	if multiplayer.is_server() and life == _life and multiplayer.get_remote_sender_id() == player.get_multiplayer_authority():
		_apply_impact(speed, normal_y)


func _apply_impact(speed: float, normal_y: float) -> void:
	if _impact_delay > 0.0 or bool(player.get("is_dead")) or not is_finite(speed) or not is_finite(normal_y):
		return
	var threshold := 22.0
	if absf(normal_y) < 0.65:
		if not is_speed_active() or stars("speed") < 3:
			return
		threshold = 17.0
	elif normal_y < 0:
		threshold = 15.0
	if speed <= threshold:
		return
	_impact_delay = 0.3
	var damage := clampf((speed - threshold) * 3.0, 1.0, 100.0)
	player.call("take_damage", damage, player.get_multiplayer_authority(), "Impact")


# Query on demand when the automap opens. Keep discovery local to the viewer.
func seeing_contacts() -> Dictionary:
	var contacts := {"characters": [], "objects": [], "projectiles": []}
	if seeing_timer <= 0.0 or not player.is_multiplayer_authority():
		return contacts
	for pawn in get_tree().get_nodes_in_group("players"):
		if pawn != player and not pawn.get("is_dead"):
			contacts.characters.append(pawn)
	for group in ["force_pullable", "force_object", "force_projectile"]:
		var bucket: Array = contacts.projectiles if group == "force_projectile" else contacts.objects
		for item in get_tree().get_nodes_in_group(group):
			if item is Node3D and not item.is_queued_for_deletion() and not bucket.has(item):
				bucket.append(item)
	return contacts


func is_speed_active() -> bool:
	return speed_timer > 0.0


func is_gripped() -> bool:
	return gripped_timer > 0.0


func deflects_blaster() -> bool:
	return protection_timer > 0.0


func filter_incoming_damage(amount: float, weapon_name: String) -> float:
	var incoming := amount
	var is_force_dmg := weapon_name in ["Force Grip", "Force Lightning", "Force Destruction", "Deadly Sight"]
	# Force Absorb converts 25% / 50% / 75% / 100% of incoming Force damage into your Force meter!
	if is_force_dmg and absorb_timer > 0.0:
		var ratio := 0.25 * float(maxi(1, stars("absorb")))
		var absorbed := amount * ratio
		player.set("force_mana", minf(float(player.get("max_mana")), float(player.get("force_mana")) + absorbed))
		amount -= absorbed
	# Only the remainder reaches Protection, then ordinary shields and health.
	if protection_timer > 0.0 and protection_shields > 0.0:
		var blocked := minf(protection_shields, amount)
		protection_shields -= blocked
		amount -= blocked
	if amount != incoming:
		_publish()
	return amount


var _channel_action := ""
var _denied := false
var _notice := ""
var _notice_left := 0.0


func _pressed(event: InputEvent, action: String) -> bool:
	if not event.is_action_pressed(action):
		return false
	if event is InputEventKey:
		# Allow sprinting while casting, but distinguish Alt chords from plain keys.
		return event.alt_pressed == ((int(Settings.bindings[action].code) & KEY_MASK_ALT) != 0)
	return true


func _released_key(event: InputEvent, action: String) -> bool:
	# The player can lift Alt before lifting the number.
	if event is InputEventKey and not event.pressed and Settings.bindings[action].type == "key":
		return event.keycode == (int(Settings.bindings[action].code) & KEY_CODE_MASK)
	return event.is_action_released(action)


func handle_input(event: InputEvent) -> bool:
	if player == null or not player.is_multiplayer_authority() or bool(player.get("is_dead")):
		return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		cancel_aim()
		return false
	if not _channel_action.is_empty() and _released_key(event, _channel_action):
		_channel_action = ""
		return true
	if charging_jump() and _released_key(event, _jump_action):
		_jump_release = true
		return true
	if is_aiming() and _released_key(event, _aim_action):
		_released = true
		return true
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventAction) or not event.is_pressed():
		return false
	if _pressed(event, "force_prev"):
		cycle_power(-1)
		return true
	if _pressed(event, "force_next"):
		cycle_power(1)
		return true
	if _pressed(event, "force_cast"):
		_activate(current_power_id(), "force_cast")
		return true
	for pid in equipped_list:
		var action := "force_%s_key" % pid
		if _pressed(event, action):
			_activate(pid, action)
			return true
	return false


func _activate(pid: String, action: String) -> void:
	if pid.is_empty():
		return
	_denied = _low_energy(pid)
	_notice = pid
	_notice_left = 1.4
	if pid == "jump":
		begin_jump(action)
	elif pid in TARGETED:
		_begin_aim(pid, action)
	elif pid == "lightning":
		_channel_action = action
		_channel_lightning()
	else:
		cast_power(pid)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_aim()


func is_aiming() -> bool:
	return not _aim_power.is_empty()


func cancel_aim() -> void:
	_channel_action = ""
	_jump_action = ""
	_jump_elapsed = 0.0
	_jump_release = false
	_aim_power = ""
	_aim_action = ""
	_lock = null
	_lock_life = -1
	_released = false
	_aim_hint = ""


func _begin_aim(pid: String, action: String) -> void:
	cancel_aim()
	if pid in TARGETED and stars(pid) > 0:
		_aim_power = pid
		_aim_action = action


func _range_for(pid: String) -> float:
	match pid:
		"pull": return 5.0 + stars(pid) * 5.0
		"blinding": return 10.0 + stars(pid) * 10.0
		"throw": return 40.0
		"grip": return 10.0
	return 0.0


# Keep range independent of camera offsets and landing head bob.
func _aim_point(body: Node3D) -> Vector3:
	return body.global_position if body.is_in_group("force_pullable") else body.global_position + Vector3.UP * 1.1


# Players have positive peer IDs. Map nodes opt in with stable names and
# server callbacks. Never accept a client-provided path or method name.
func _target_id(body: Node3D) -> int:
	if body.is_in_group("force_pullable"):
		return int(body.get_meta("pull_id", -1 - String(body.get_path()).hash()))
	return body.get_multiplayer_authority()


func _candidates(pid: String) -> Array[Node]:
	var result := get_tree().get_nodes_in_group("players")
	if pid == "pull":
		result.append_array(get_tree().get_nodes_in_group("force_pullable"))
	return result


func _target_life(body: Node3D) -> int:
	if body.is_in_group("force_pullable"):
		return int(body.get_meta("pull_version", 0))
	var victim := body.get_node_or_null("ForceSystem")
	return int(victim.get("_life")) if victim != null else -1


func _available(pid: String, body: Node3D) -> bool:
	if body == player or body.multiplayer != multiplayer or body.is_queued_for_deletion():
		return false
	if body.is_in_group("force_pullable"):
		return pid == "pull" and body.has_method("force_pull") and body.has_method("can_force_pull") and bool(body.call("can_force_pull", player))
	var victim := body.get_node_or_null("ForceSystem")
	if victim == null or bool(body.get("is_dead")):
		return false
	if float(victim.get("persuasion_timer")) > 0.0 and seeing_timer <= 0.0:
		return false
	if pid == "pull":
		return body.get("current_weapon") in [2, 3, 4, 5] and float(victim.get("absorb_timer")) <= 0.0
	return true


# The shoulder camera ranks candidates. The host verifies head visibility.
func _eligible(pid: String, target: Node3D, life: int) -> bool:
	if not _available(pid, target) or _target_life(target) != life:
		return false
	var head := player.get_node("Head") as Node3D
	var point := _aim_point(target)
	var offset := point - head.global_position
	var reach := _range_for(pid)
	if not offset.is_finite() or player.global_position.distance_squared_to(target.global_position) > reach * reach:
		return false
	var threshold := 0.86 if pid == "throw" else 0.84
	if offset.normalized().dot(-head.global_basis.z) < threshold:
		return false
	return _visible_target(head.global_position, point, target)


func _confirmed_target(pid: String, id: int, life: int) -> Node3D:
	for candidate in _candidates(pid):
		if candidate is Node3D and _target_id(candidate) == id:
			if _eligible(pid, candidate, life):
				return candidate
			break
	return null


func _camera_score(camera: Camera3D, candidate: Node3D) -> float:
	var point := _aim_point(candidate)
	if not camera.is_position_in_frustum(point):
		return -1.0
	var direction := camera.global_position.direction_to(point)
	return direction.dot(-camera.global_basis.z)


func _update_aim() -> void:
	var camera: Camera3D = player.get("camera")
	# On release never substitute a new opponent for the last displayed lock.
	if _released:
		if is_instance_valid(_lock) and _camera_score(camera, _lock) >= 0.94 \
				and _eligible(_aim_power, _lock, _lock_life) \
				and _visible_target(camera.global_position, _aim_point(_lock), _lock):
			cast_power(_aim_power, _target_id(_lock), _lock_life)
		cancel_aim()
		return
	var previous := _lock
	_lock = null
	_aim_hint = "AIM AT TARGET"
	if blinded_timer > 0.0:
		_aim_hint = "BLINDED"
		return
	if _aim_power == "pull" and absorb_timer > 0.0:
		_aim_hint = "ABSORB ACTIVE"
		return
	if not _can_cast(_aim_power):
		_aim_hint = "LOW FORCE" if float(player.get("force_mana")) < _cost(_aim_power) else "RECOVERING"
		return
	var best := 0.94
	for candidate in _candidates(_aim_power):
		if not candidate is Node3D or not _available(_aim_power, candidate):
			continue
		var score := _camera_score(camera, candidate)
		if score < 0.94:
			continue
		# A small preference keeps adjacent moving targets from flickering.
		if candidate == previous:
			score += 0.003
		if score <= best:
			continue
		var life := _target_life(candidate)
		var point: Vector3 = _aim_point(candidate)
		if not _visible_target(camera.global_position, point, candidate):
			continue
		if not _eligible(_aim_power, candidate, life):
			if _lock == null and player.global_position.distance_to(candidate.global_position) > _range_for(_aim_power):
				_aim_hint = "OUT OF RANGE"
			continue
		best = score
		_lock = candidate
		_lock_life = life
		_aim_hint = "RELEASE"
	if _aim_power == "throw" and _lock != null and _debris_for(_lock).is_empty():
		_aim_hint = "NO DEBRIS"


func _aim_hud() -> Dictionary:
	if not is_aiming():
		return {}
	var camera: Camera3D = player.get("camera")
	var info: Dictionary = Profiles.POWERS[_aim_power]
	var result := {"label": String(info.label).to_upper(), "side": info.side, "hint": _aim_hint}
	if is_instance_valid(_lock):
		result.point = camera.unproject_position(_aim_point(_lock))
	return result


func _cost(pid: String) -> float:
	if pid == "lightning":
		return 45.0 - stars(pid) * 5.0
	return float(Profiles.POWERS[pid].cost)


func _low_energy(pid: String) -> bool:
	var energy := float(player.get("force_mana"))
	return energy <= 0.0 or (pid != "protection" and energy < _cost(pid))


func _can_cast(pid: String) -> bool:
	if bool(player.get("is_dead")) or not equipped_list.has(pid) or stars(pid) <= 0:
		return false
	if blinded_timer > 0.0 and pid in ["grip", "throw", "lightning", "destruction", "deadly_sight", "blinding", "pull"]:
		return false
	if _low_energy(pid):
		return false
	if _cast_cooldown > 0.0 and pid != "lightning" and pid != "jump":
		return false
	match pid:
		"grip": return not is_instance_valid(_grip_victim)
		"jump": return _jump_delay <= 0.0
		"speed": return speed_timer <= 0.0
		"seeing": return seeing_timer <= 0.0
		"healing": return float(player.get("health")) < 100.0
		"persuasion": return persuasion_timer <= 0.0
		"absorb": return absorb_timer <= 0.0
		"protection": return protection_timer <= 0.0
		"deadly_sight": return not deadly_sight_active
		"lightning": return _lightning_tick <= 0.0
	return true


func cast_power(pid: String, target_id := 0, target_life := -1) -> bool:
	if not player.is_multiplayer_authority() or not _can_cast(pid):
		return false
	if multiplayer.is_server():
		return _resolve(pid, target_id, target_life)
	_serial += 1
	if pid == "jump":
		_predict_jump = _serial
		_jump_delay = 0.25
		player.velocity.y = get_jump_velocity()
	elif pid == "speed":
		_predict_speed = _serial
		speed_timer = 5.5 + stars(pid) * 2.5
	_request_cast.rpc_id(1, pid, _serial, _life, target_id, target_life)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _request_cast(pid: String, serial: int, life: int, target_id := 0, target_life := -1) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != player.get_multiplayer_authority():
		return
	if life != _life or bool(player.get("is_dead")) or serial <= _last_request or not equipped_list.has(pid):
		return
	# Bound work per physics frame, including repeated button presses.
	_last_request = serial
	if not _pending.has(pid):
		_pending[pid] = {"serial": serial, "target": target_id, "life": target_life}


func _can_launch() -> bool:
	if bool(player.get("is_in_water")):
		return player.global_position.y + 1.7 >= float(player.get("_water_surface_y"))
	if player.is_multiplayer_authority():
		return player.is_on_floor()
	# Remote bodies never run move_and_slide on the server. Allow a short
	# window for predicted movement to arrive before the jump request.
	return _ground_grace > 0.0


func _resolve(pid: String, target_id: int, target_life: int) -> bool:
	if not multiplayer.is_server() or not _can_cast(pid):
		return false
	if pid == "pull" and absorb_timer > 0.0:
		return false
	if pid == "jump" and not _can_launch():
		return false
	var locked: Node3D
	if pid in TARGETED:
		locked = _confirmed_target(pid, target_id, target_life)
		if locked == null:
			return false
	var s := stars(pid)
	var debris: Array[RigidBody3D] = []
	if pid == "throw":
		debris = _debris_for(locked)
		if debris.is_empty():
			return false
	if pid == "grip" and locked._force.is_gripped():
		return false
	if pid == "lightning":
		var head: Node3D = player.get_node("Head")
		locked = _find_target_player(head.global_position, -head.global_basis.z, 10.0, 0.78)
		if locked == null:
			return false
	var cost := _cost(pid)
	player.set("force_mana", maxf(0.0, float(player.get("force_mana")) - cost))
	if COOLDOWNS.has(pid):
		_cast_cooldown = COOLDOWNS[pid]
	match pid:
		"jump":
			var area: Area3D = player._surface_area
			var wet := is_instance_valid(area) or bool(player.is_in_water)
			var point := player.global_position
			if is_instance_valid(area):
				point.y = area.get_meta("surface_y")
			elif wet:
				point.y = player._water_surface_y
			else:
				point = _raycast_world(point + Vector3.UP * 0.12, Vector3.DOWN, 0.7)
			_launch_visual.rpc(point, wet)
			_jump_delay = 0.25
			_ground_grace = 0.0
			if player.is_multiplayer_authority():
				player.velocity.y = get_jump_velocity()
		"speed": speed_timer = 5.5 + s * 2.5
		"seeing": seeing_timer = 5.0 + s * 5.0
		"healing":
			_heal_flash = 1.0
			player.rpc("_rpc_sync_vitals", minf(100.0, float(player.get("health")) + s * 20.0), float(player.get("shields")), false)
		"persuasion": persuasion_timer = s * 10.0
		"absorb": absorb_timer = s * 5.0
		"protection":
			protection_timer = 50.0 if s == 4 else 42.0
			protection_shields = [0.0, 75.0, 150.0, 200.0, 200.0][s]
		"deadly_sight":
			deadly_sight_active = true
			_sight_hits = 3 * s
			_ds_tick = SIGHT_INTERVAL
		"throw":
			for body in debris:
				body.launch_at(_aim_point(locked), player.get_multiplayer_authority())
		"grip":
			_grip_victim = locked._force
			_grip_victim._start_grip(self, s)
		_:
			if pid == "lightning":
				_lightning_tick = 0.32
			_target(pid, locked)
	_publish()
	_feedback.rpc(pid)
	return true


@rpc("authority", "call_local", "reliable")
func _feedback(pid: String) -> void:
	player._arena_audio.cast(pid)


@rpc("authority", "call_local", "reliable")
func _launch_visual(point: Vector3, wet: bool) -> void:
	if concealed_from_viewer():
		return
	if player.is_multiplayer_authority():
		_launch_flash = FLASH_TIME
	NeutralFX.launch(player, point, wet)


@rpc("authority", "call_local", "reliable")
func _pull_visual(path: NodePath, start: Vector3, slot: int) -> void:
	if concealed_from_viewer():
		return
	var source := get_node_or_null(path)
	var model: Node3D
	if slot > 0 and player._tp_blasters.has(slot):
		model = player._tp_blasters[slot].root
	elif source != null and source.has_method("pull_display"):
		model = source.pull_display()
	NeutralFX.pull(player, start, model)


# Only markers use line of sight. Keep automap discovery independent of camera direction.
func _scan_seeing(delta: float) -> void:
	if seeing_timer <= 0 or blinded_timer > 0 or player.is_dead:
		_markers.clear()
		_scan_delay = 0.0
		return
	_scan_delay -= delta
	if _scan_delay > 0:
		return
	_scan_delay = 0.1
	_markers.clear()
	var camera: Camera3D = player.camera
	if not is_instance_valid(camera):
		return
	for group in ["players", "force_destructible", "force_secret"]:
		for target in get_tree().get_nodes_in_group(group):
			if not target is Node3D or target == player or target.multiplayer != multiplayer or target.is_queued_for_deletion():
				continue
			var character: bool = group == "players"
			if (character and target.is_dead) or (not character and not target.is_visible_in_tree()):
				continue
			var point: Vector3 = target.global_position + Vector3.UP * (1.1 if character else 0.0)
			if camera.is_position_in_frustum(point) and _visible_target(camera.global_position, point, target):
				_markers.append(target)


func tick(delta: float) -> void:
	_launch_flash = maxf(0.0, _launch_flash - delta)
	_notice_left = maxf(_notice_left - delta, 0.0)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_channel_action = ""
	if not multiplayer.is_server():
		_remote_grip = maxf(0, _remote_grip - delta)
		_remote_sight = maxf(0, _remote_sight - delta)
		_remote_cooldown = maxf(0, _remote_cooldown - delta)
	if player == null:
		return

	if _cast_cooldown > 0.0:
		_cast_cooldown = maxf(0.0, _cast_cooldown - delta)
	if speed_timer > 0.0:
		speed_timer = maxf(0.0, speed_timer - delta)
	if seeing_timer > 0.0:
		seeing_timer = maxf(0.0, seeing_timer - delta)
	if persuasion_timer > 0.0:
		persuasion_timer = maxf(0.0, persuasion_timer - delta)
	if absorb_timer > 0.0:
		absorb_timer = maxf(0.0, absorb_timer - delta)
	if protection_timer > 0.0:
		protection_timer = maxf(0.0, protection_timer - delta)
		if protection_timer <= 0.0:
			protection_shields = 0.0
	if blinded_timer > 0.0:
		blinded_timer = maxf(0.0, blinded_timer - delta)
	if _heal_flash > 0.0:
		_heal_flash = maxf(0.0, _heal_flash - delta * 2.0)

	if gripped_timer > 0.0:
		_tick_grip(delta)
	if multiplayer.is_server() and deadly_sight_active:
		_ds_tick -= delta
		while _ds_tick <= 0.00001 and deadly_sight_active:
			_ds_tick += SIGHT_INTERVAL
			_target("deadly_sight")
			_sight_hits -= 1
			if _sight_hits <= 0:
				deadly_sight_active = false
				_publish()

	if not bool(player.get("is_dead")):
		_tick_casts(delta)
	if player.is_multiplayer_authority():
		_scan_seeing(delta)
	_update_visual_auras(delta)


func _channel_lightning() -> void:
	if _local_lightning <= 0.0:
		# Bound client requests even on a miss or when the host denies a cast.
		_local_lightning = 0.32
		cast_power("lightning")


func _tick_casts(delta: float) -> void:
	if is_aiming():
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			cancel_aim()
		else:
			_update_aim()
	_impact_delay = maxf(0.0, _impact_delay - delta)
	_jump_delay = maxf(0.0, _jump_delay - delta)
	_lightning_tick = maxf(0.0, _lightning_tick - delta)
	_local_lightning = maxf(0.0, _local_lightning - delta)
	if player.is_multiplayer_authority() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and not _channel_action.is_empty() and _local_lightning <= 0.0:
		_channel_lightning()

	if multiplayer.is_server():
		if not player.is_multiplayer_authority() and stars("jump") > 0 and _jump_delay <= 0.0:
			var feet := player.global_position + Vector3.UP * 0.15
			var floor_hit := _raycast_world(feet, Vector3.DOWN, 0.55)
			var supported := feet.y - floor_hit.y < 0.54
			if player.is_in_water:
				supported = player.global_position.y + 1.7 >= player._water_surface_y
			_ground_grace = 0.18 if supported else maxf(0.0, _ground_grace - delta)
		var batch := _pending
		_pending = {}
		for pid in batch:
			_processed = batch[pid].serial
			if not _resolve(pid, batch[pid].target, batch[pid].life):
				if pid == "jump":
					_reject_jump.rpc_id(player.get_multiplayer_authority(), _processed)
				_publish()
			if bool(player.get("is_dead")):
				return

	var mana := float(player.get("force_mana"))
	# All peers interpolate between authoritative updates, including observers.
	var cap := float(player.get("max_mana"))
	player.set("force_mana", minf(cap, mana + float(player.get("mana_regen_rate")) * delta))
	if multiplayer.is_server():
		_refresh -= delta
		if _refresh <= 0.0 and (mana < cap or deadly_sight_active or speed_timer > 0.0 or seeing_timer > 0.0
				or persuasion_timer > 0.0 or absorb_timer > 0.0 or protection_timer > 0.0
				or blinded_timer > 0.0 or gripped_timer > 0.0):
			_publish()


func _update_visual_auras(delta: float) -> void:
	if _seeing_light != null:
		_seeing_light.visible = player.is_multiplayer_authority() and seeing_timer > 0.0 and not player.is_dead
	if _protection_bubble != null:
		_protection_bubble.visible = protection_timer > 0.0 and not bool(player.get("is_dead"))
		if _protection_bubble.visible:
			_protection_bubble.rotate_y(delta * 2.2)
	if _absorb_ring != null:
		_absorb_ring.visible = absorb_timer > 0.0 and not bool(player.get("is_dead"))
		if _absorb_ring.visible:
			_absorb_ring.rotate_y(delta * 3.8)
			_absorb_ring.rotate_x(delta * 1.6)
	# Hide the whole remote hierarchy, including weapon mounts, lights and
	# shadow casters. Camera and weapon changes still update child visibility.
	if not player.is_multiplayer_authority():
		player.visible = not concealed_from_viewer()


func concealed_from_viewer() -> bool:
	if persuasion_timer <= 0.0 or player.is_multiplayer_authority():
		return false
	for viewer in get_tree().get_nodes_in_group("players"):
		if viewer.multiplayer == multiplayer and viewer.is_multiplayer_authority():
			var system := viewer.get_node_or_null("ForceSystem")
			return system == null or system.seeing_timer <= 0.0
	return true


func _start_grip(source: Node, level: int) -> void:
	_grip_source = source
	_grip_attacker = source.player.get_multiplayer_authority()
	_grip_damage = 5.0 * level
	_grip_hits = 2 * level + 1
	gripped_timer = level + 1.0
	_grip_tick = 0.5
	_publish()


func _clear_grip() -> void:
	if is_instance_valid(_grip_source) and _grip_source._grip_victim == self:
		_grip_source._grip_victim = null
		_grip_source._publish()
	_grip_source = null
	gripped_timer = 0.0
	_grip_attacker = 0
	_grip_tick = 0.0
	_grip_hits = 0
	_grip_damage = 0.0


func interrupt_grip() -> void:
	if is_instance_valid(_grip_victim):
		var victim := _grip_victim
		victim._clear_grip()
		victim._publish()
	_grip_victim = null


func _tick_grip(delta: float) -> void:
	gripped_timer = maxf(0.0, gripped_timer - delta)
	if not multiplayer.is_server():
		return
	if not is_instance_valid(_grip_source) or not _grip_source.is_inside_tree() \
			or not _grip_source._eligible("grip", player, _life):
		_clear_grip()
		_publish()
		return
	_grip_tick -= delta
	while _grip_hits > 0 and _grip_tick <= 0.00001:
		_grip_hits -= 1
		_grip_tick += 0.5
		player.take_damage(_grip_damage, _grip_attacker, "Force Grip")
	if gripped_timer <= 0.0:
		_clear_grip()
		_publish()


func _debris_for(target: Node3D) -> Array[RigidBody3D]:
	var found: Array[RigidBody3D] = []
	var origin: Vector3 = player.get_node("Head").global_position
	var forward := origin.direction_to(_aim_point(target))
	var threshold := cos(deg_to_rad(15.0 + 15.0 * stars("throw")))
	for body in get_tree().get_nodes_in_group("force_debris"):
		if not body is RigidBody3D or body.multiplayer != multiplayer or not body.has_method("can_launch") or not body.can_launch():
			continue
		if origin.distance_squared_to(body.global_position) > 144.0:
			continue
		if forward.dot(origin.direction_to(body.global_position)) < threshold:
			continue
		if _visible_target(origin, body.global_position, body):
			found.append(body)
			if found.size() == 4:
				break
	return found


# Display-only replicas. Cast eligibility always uses the existing simulation.
var _remote_grip := 0.0
var _remote_sight := 0.0
var _remote_cooldown := 0.0


func _grip_left() -> float:
	return _grip_victim.gripped_timer if is_instance_valid(_grip_victim) else 0.0


func _sight_left() -> float:
	return (_sight_hits - 1) * SIGHT_INTERVAL + _ds_tick if deadly_sight_active else 0.0


func get_hud_summary() -> Dictionary:
	var active_tags: Array[String] = []
	var host := multiplayer.is_server()
	var times := {"speed": speed_timer, "seeing": seeing_timer, "absorb": absorb_timer,
		"persuasion": persuasion_timer, "protection": protection_timer,
		"deadly_sight": _sight_left() if host else _remote_sight,
		"grip": _grip_left() if host else _remote_grip}
	var slots := []
	for power in equipped_list:
		var cd := _cast_cooldown if host else _remote_cooldown
		if power == "jump":
			cd = _jump_delay
		elif power == "lightning":
			cd = maxf(_lightning_tick, _local_lightning)
		var price := ceili(_cost(power))
		if power == "protection":
			price = mini(price, ceili(player.force_mana))
		slots.append({"id": power, "stars": stars(power), "cost": price,
			"low": _low_energy(power),
			"left": times.get(power, 0.0), "cd": cd})
	var pid := current_power_id()
	var label := ""
	var cost := 0
	var st := 0
	if not pid.is_empty() and Profiles.POWERS.has(pid):
		label = String(Profiles.POWERS[pid]["label"]).to_upper()
		cost = int(_cost(pid))
		if pid == "protection":
			cost = mini(cost, ceili(player.force_mana))
		st = stars(pid)
	return {
		"power_id": pid,
		"slots": slots, "denied": _denied, "notice": _notice, "notice_left": _notice_left,
		"aim": _aim_hud(),
		"jump_charge": _jump_elapsed / CHARGE_TIME if charging_jump() else -1.0,
		"power_label": label,
		"power_stars": st,
		"power_cost": cost,
		"active_tags": active_tags,
		"blinded": clampf(blinded_timer * 0.45, 0.0, 1.0),
		"seeing": seeing_timer > 0.0,
		"markers": _markers,
		"launch": _launch_flash / FLASH_TIME,
		"gripped": gripped_timer > 0.0,
		"heal_flash": _heal_flash,
	}


# =============================================================================
# MULTIPLAYER RPCs (Server-Authoritative Combat & Synced VFX)
# =============================================================================

# One reliable stream keeps snapshots ordered with deaths, respawns and impulses.
# A newly spawned replica asks for the current state even if the caster is idle.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		var peer := multiplayer.get_remote_sender_id()
		if bool(player.get("is_dead")):
			player.rpc_id(peer, "_rpc_on_killed", "", "")
		else:
			player.rpc_id(peer, "_rpc_sync_vitals", player.get("health"), player.get("shields"), false)
		player.rpc_id(peer, "_sync_inventory", player.get("missing_weapons"), player.get("current_weapon"))
		_receive.rpc_id(peer, _snapshot(), _life, _processed)
		for id in _orbs:
			var shot: Dictionary = _orbs[id]
			_spawn_orb.rpc_id(peer, id, shot.mesh.global_position, shot.dir, shot.level, shot.remaining)


func _snapshot() -> PackedFloat32Array:
	return PackedFloat32Array([player.get("force_mana"), speed_timer, seeing_timer,
		persuasion_timer, absorb_timer, protection_timer, protection_shields,
		blinded_timer, gripped_timer, float(deadly_sight_active), _heal_flash,
		_cast_cooldown, _grip_left(), _sight_left()])


func _publish() -> void:
	if multiplayer.is_server():
		_refresh = 1.0
		if not multiplayer.get_peers().is_empty():
			_receive.rpc(_snapshot(), _life, _processed)


@rpc("authority", "call_remote", "reliable")
func _receive(state: PackedFloat32Array, life: int, ack: int) -> void:
	_life = life
	player.set("force_mana", state[0])
	if ack >= _predict_speed:
		speed_timer = state[1]
		_predict_speed = 0
	seeing_timer = state[2]
	persuasion_timer = state[3]
	absorb_timer = state[4]
	protection_timer = state[5]
	protection_shields = state[6]
	blinded_timer = state[7]
	gripped_timer = state[8]
	deadly_sight_active = state[9] > 0.0
	_heal_flash = state[10]
	if state.size() >= 14:
		_remote_cooldown = state[11]
		_remote_grip = state[12]
		_remote_sight = state[13]


@rpc("authority", "call_remote", "reliable")
func _reject_jump(serial: int) -> void:
	if _predict_jump == serial:
		player.velocity.y = minf(player.velocity.y, float(player.get("jump_velocity")))


func _push(target: CharacterBody3D, impulse: Vector3) -> void:
	var system := target.get_node_or_null("ForceSystem")
	if system == null or bool(target.get("is_dead")):
		return
	if target.is_multiplayer_authority():
		target.velocity += impulse
	else:
		system.rpc_id(target.get_multiplayer_authority(), "_impulse", impulse)


@rpc("authority", "call_remote", "reliable")
func _impulse(impulse: Vector3) -> void:
	if player.is_multiplayer_authority() and not bool(player.get("is_dead")):
		player.velocity += impulse


func _apply_debuff(kind: String, dur: float, dps: float, attacker_id: int) -> void:
	if kind == "blind" and seeing_timer <= 0.0:
		blinded_timer = maxf(blinded_timer, dur)
		deadly_sight_active = false
		interrupt_grip()
	_publish()


func _target(kind: String, locked: Node3D = null) -> void:
	var head := player.get_node("Head") as Node3D
	var origin := head.global_position
	var dir := -head.global_basis.z.normalized()
	if not origin.is_finite() or not dir.is_finite() or dir.is_zero_approx():
		return
	var attacker_id := player.get_multiplayer_authority()
	var star_clamped := stars(kind)

	if kind == "pull":
		# Send the visual before the disarm or pickup update hides the source.
		var slot := 0 if locked.is_in_group("force_pullable") else int(locked.current_weapon)
		_pull_visual.rpc(get_path_to(locked), _aim_point(locked), slot)
		if locked.is_in_group("force_pullable"):
			locked.call("force_pull", player)
		else:
			locked.call("disarm_to", player)
		return

	if kind == "destruction":
		_orb_serial += 1
		_spawn_orb.rpc(_orb_serial, origin, dir, star_clamped)
		return

	if kind == "lightning":
		var end_pos := _aim_point(locked)
		locked.take_damage(13.0, attacker_id, "Force Lightning")
		_rpc_spawn_vfx.rpc("lightning", origin + dir * 0.55 + Vector3(0.0, -0.15, 0.0), end_pos)
		return

	if kind == "deadly_sight":
		var max_r := 30.0 + float(star_clamped) * 10.0 # 40, 50, 60, 70m
		var tick_dmg := float(star_clamped) * 2.5
		for n in get_tree().get_nodes_in_group("players"):
			if not (n is Node3D) or not _available("deadly_sight", n):
				continue
			var tp := (n as Node3D).global_position + Vector3.UP * 1.1
			var to_t := tp - origin
			var dist := player.global_position.distance_to(n.global_position)
			if dist <= max_r and to_t.normalized().dot(dir) > 0.55 and _visible_target(origin, tp, n):
				if n.has_method("take_damage"):
					n.call("take_damage", tick_dmg, attacker_id, "Deadly Sight")
				_rpc_spawn_vfx.rpc("deadly_sight", origin + dir * 0.4, tp)
		return

	var t_fs: Node = locked.get_node_or_null("ForceSystem")
	if kind == "blinding":
		var b_dur: float = float([0.0, 5.0, 8.0, 12.0, 16.0][star_clamped])
		if t_fs != null:
			t_fs.call("_apply_debuff", "blind", b_dur, 0.0, attacker_id)


func _raycast_world(origin: Vector3, dir: Vector3, max_dist: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return origin + dir * max_dist
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else (origin + dir * max_dist)


func _visible_target(origin: Vector3, point: Vector3, target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, point)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == target


func _find_target_player(origin: Vector3, dir: Vector3, max_dist: float, min_dot: float) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_dot := min_dot
	for n in get_tree().get_nodes_in_group("players"):
		if not (n is CharacterBody3D) or not _available("lightning", n):
			continue
		var tp := (n as Node3D).global_position + Vector3.UP * 1.1
		var to_t := tp - origin
		var dist := player.global_position.distance_to(n.global_position)
		if dist > max_dist or dist < 0.2:
			continue
		var d := to_t.normalized().dot(dir)
		if d > best_dot and _visible_target(origin, tp, n):
			best_dot = d
			best = n as CharacterBody3D
	return best


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_vfx(kind: String, start_pos: Vector3, end_pos: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null:
		return

	if kind == "lightning" or kind == "deadly_sight":
		var col := Color(0.42, 0.68, 1.0, 0.95) if kind == "lightning" else Color(1.0, 0.16, 0.08, 0.95)
		var segs := 7 if kind == "lightning" else 4
		var holder := Node3D.new()
		root.add_child(holder)
		var prev := start_pos
		for i in range(1, segs + 1):
			var u := float(i) / float(segs)
			var pt := start_pos.lerp(end_pos, u)
			if i < segs:
				var j := 0.28 if kind == "lightning" else 0.08
				pt += Vector3(randf_range(-j, j), randf_range(-j, j), randf_range(-j, j))
			var beam := MeshInstance3D.new()
			var dist := maxf(0.05, prev.distance_to(pt))
			var bm := CylinderMesh.new()
			bm.top_radius = 0.028 if kind == "lightning" else 0.036
			bm.bottom_radius = bm.top_radius
			bm.height = dist
			bm.radial_segments = 6
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			bm.material = mat
			beam.mesh = bm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(beam)
			var mid := (prev + pt) * 0.5
			beam.global_position = mid
			var seg_dir := (pt - prev).normalized()
			var up_ref := Vector3.UP if absf(seg_dir.y) < 0.96 else Vector3.RIGHT
			beam.look_at(pt, up_ref)
			beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			prev = pt
		get_tree().create_timer(0.16).timeout.connect(holder.queue_free)
	elif kind == "destruction":
		ArenaAudio.at(root, start_pos, "forcedestruct02.wav", -2.0)
		var burst := MeshInstance3D.new()
		var bq := QuadMesh.new()
		bq.size = Vector2(5.2, 5.2)
		burst.mesh = bq
		var bmat := ShaderMaterial.new()
		bmat.shader = BURST_SHADER
		bmat.set_shader_parameter("progress", 0.0)
		bmat.set_shader_parameter("seed", randf_range(0.0, 40.0))
		bmat.set_shader_parameter("burst_color", Vector3(0.92, 0.18, 0.88))
		burst.material_override = bmat
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(burst)
		burst.global_position = end_pos + Vector3.UP * 0.3
		var btw := burst.create_tween()
		btw.tween_method(func(v: float): bmat.set_shader_parameter("progress", v), 0.0, 1.0, 0.40)
		btw.tween_callback(burst.queue_free)


const ORB_SPEED := 36.0
const ORB_RANGE := 48.0
const BLAST_RADIUS := 7.5
var _orb_serial := 0
var _orbs := {}


@rpc("authority", "call_local", "reliable")
func _spawn_orb(id: int, start_pos: Vector3, direction: Vector3, level: int, remaining := ORB_RANGE) -> void:
	if not _orbs.has(id):
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.90
		var omat := StandardMaterial3D.new()
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		omat.albedo_color = Color(0.95, 0.20, 0.92, 0.95)
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.material = omat
		orb.mesh = sm
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(orb)
		orb.top_level = true
		orb.add_to_group("force_projectile")
		orb.global_position = start_pos
		_orbs[id] = {"mesh": orb, "dir": direction, "level": level, "remaining": remaining}


@rpc("authority", "call_local", "reliable")
func _remove_orb(id: int) -> void:
	if _orbs.has(id):
		_orbs[id].mesh.queue_free()
		_orbs.erase(id)


# Replicas extrapolate travel. Only the host sweeps the segment and resolves hits.
func _physics_process(delta: float) -> void:
	if _orbs.is_empty():
		return
	for id in _orbs.keys():
		var shot: Dictionary = _orbs[id]
		var orb: MeshInstance3D = shot.mesh
		var step := minf(shot.remaining, ORB_SPEED * delta)
		var destination: Vector3 = orb.global_position + shot.dir * step
		if multiplayer.is_server():
			var query := PhysicsRayQueryParameters3D.create(orb.global_position, destination)
			query.exclude = [player.get_rid()]
			var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				_remove_orb.rpc(id)
				_blast(hit.position + hit.normal * 0.03, hit.collider, shot.level)
				continue
			if step >= shot.remaining:
				_remove_orb.rpc(id)
				continue
		shot.remaining -= step
		orb.global_position = destination


func _blast(center: Vector3, direct: Node, level: int) -> void:
	_rpc_spawn_vfx.rpc("destruction", center, center)
	for body in get_tree().get_nodes_in_group("players"):
		if body.multiplayer != multiplayer or body.is_dead:
			continue
		var point := _aim_point(body)
		var distance := center.distance_to(point)
		if distance > BLAST_RADIUS:
			continue
		if body != direct:
			var query := PhysicsRayQueryParameters3D.create(center, point)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.collider != body:
				continue
		var scale := 1.0 if body == direct else 1.0 - distance / BLAST_RADIUS
		body.take_damage((20.0 + 15.0 * level) * scale, player.get_multiplayer_authority(), "Force Destruction")
		var outward := center.direction_to(point)
		outward.y = maxf(outward.y, 0.35)
		_push(body, outward.normalized() * 15.0 * scale)
