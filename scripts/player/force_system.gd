extends Node

const Profiles := preload("res://scripts/player/character_profiles.gd")
const JKAudio := preload("res://scripts/audio/jk_audio.gd")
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
var persuasion_timer: float = 0.0
var absorb_timer: float = 0.0
var protection_timer: float = 0.0
var protection_shields: float = 0.0
var deadly_sight_active: bool = false

# Debuffs received from enemy Jedi
var blinded_timer: float = 0.0
var gripped_timer: float = 0.0
var _grip_dps: float = 0.0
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


func setup(p_player: CharacterBody3D) -> void:
	player = p_player
	_rebuild_equipped_list()
	_build_aura_nodes()


func _rebuild_equipped_list() -> void:
	equipped_list.clear()
	var powers: Dictionary = player.get("force_powers")
	var order: Array[String] = [
		"healing", "persuasion", "blinding", "absorb", "protection",
		"throw", "grip", "lightning", "destruction", "deadly_sight",
		"pull", "seeing", "speed", "jump"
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
	_seeing_light.light_energy = 1.65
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
	if equipped_list.is_empty():
		return
	equipped_index = posmod(equipped_index + step, equipped_list.size())


func reset_on_respawn() -> void:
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


func try_force_jump() -> bool:
	var s := stars("jump")
	if s <= 0 or float(player.get("force_mana")) < 20.0:
		return false
	player.set("force_mana", maxf(0.0, float(player.get("force_mana")) - 20.0))
	player.velocity.y = get_jump_velocity()
	player.call("_play_sfx", "force_jump.wav", -3.0, 0.92 + float(s) * 0.05)
	return true


func is_speed_active() -> bool:
	return speed_timer > 0.0


func is_gripped() -> bool:
	return gripped_timer > 0.0


func deflects_blaster() -> bool:
	return protection_timer > 0.0


func filter_incoming_damage(amount: float, weapon_name: String) -> float:
	var is_force_dmg := weapon_name in ["Force Grip", "Force Lightning", "Force Destruction", "Deadly Sight", "Force Throw"]
	# Force Absorb converts 25% / 50% / 75% / 100% of incoming Force damage into your Force meter!
	if is_force_dmg and absorb_timer > 0.0:
		var ratio := 0.25 * float(maxi(1, stars("absorb")))
		var absorbed := amount * ratio
		player.set("force_mana", minf(float(player.get("max_mana")), float(player.get("force_mana")) + absorbed))
		return maxf(0.0, amount - absorbed)
	# Force Protection absorbs damage into its bonus shield buffer first!
	if protection_timer > 0.0 and protection_shields > 0.0:
		var blocked := minf(protection_shields, amount)
		protection_shields = maxf(0.0, protection_shields - blocked)
		return maxf(0.0, amount - blocked)
	return amount


func handle_input(event: InputEvent) -> bool:
	if player == null or not player.is_multiplayer_authority() or bool(player.get("is_dead")):
		return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	if event.is_action_pressed("force_prev"):
		cycle_power(-1)
		return true
	elif event.is_action_pressed("force_next"):
		cycle_power(1)
		return true
	elif event.is_action_pressed("force_cast"):
		cast_power(current_power_id())
		return true
	elif event.is_action_pressed("force_jump_key"):
		if player.is_on_floor():
			try_force_jump()
		return true
	elif event.is_action_pressed("force_speed_key"):
		cast_power("speed")
		return true
	elif event.is_action_pressed("force_seeing_key"):
		cast_power("seeing")
		return true
	elif event.is_action_pressed("force_pull_key"):
		cast_power("pull")
		return true
	return false


func cast_power(pid: String) -> void:
	if pid.is_empty() or _cast_cooldown > 0.0:
		return
	var s := stars(pid)
	if s <= 0:
		return
	var mana := float(player.get("force_mana"))

	if pid == "jump":
		if player.is_on_floor():
			try_force_jump()
		return
	elif pid == "speed":
		if speed_timer > 0.0 or mana < 20.0:
			return
		player.set("force_mana", mana - 20.0)
		speed_timer = 5.5 + float(s) * 2.5 # 8, 10.5, 13, 15.5s
		player.call("_play_sfx", "force_speed.wav", -4.0, 1.0)
		return
	elif pid == "seeing":
		if seeing_timer > 0.0 or mana < 30.0:
			return
		player.set("force_mana", mana - 30.0)
		seeing_timer = 5.0 + float(s) * 5.0 # 10, 15, 20, 25s
		player.call("_play_sfx", "force_speed.wav", -6.0, 1.35)
		return
	elif pid == "healing":
		if mana < 200.0 or float(player.get("health")) >= 100.0:
			return
		player.set("force_mana", mana - 200.0)
		_heal_flash = 1.0
		_cast_cooldown = 0.45
		player.call("_play_sfx", "force_speed.wav", -3.0, 1.48)
		_rpc_server_heal.rpc_id(1, float(s * 20))
		return
	elif pid == "persuasion":
		if persuasion_timer > 0.0 or mana < 250.0:
			return
		player.set("force_mana", mana - 250.0)
		var dur := float(s) * 10.0 # 10, 20, 30, 40s
		player.call("_play_sfx", "force_speed.wav", -5.0, 1.25)
		_rpc_sync_buff.rpc("persuasion", dur, s)
		return
	elif pid == "absorb":
		if absorb_timer > 0.0 or mana < 200.0:
			return
		player.set("force_mana", mana - 200.0)
		var dur := float(s) * 5.0 # 5, 10, 15, 20s
		player.call("_play_sfx", "force_speed.wav", -4.0, 1.15)
		_rpc_sync_buff.rpc("absorb", dur, s)
		return
	elif pid == "protection":
		# OG DF2: Protection can be cast even under 300 Force, draining pool to 0!
		if protection_timer > 0.0 or mana < 20.0:
			return
		player.set("force_mana", maxf(0.0, mana - 300.0))
		var dur := 50.0 if s >= 4 else 42.0
		player.call("_play_sfx", "saber_on.wav", -3.0, 1.25)
		_rpc_sync_buff.rpc("protection", dur, s)
		return
	elif pid == "deadly_sight":
		if deadly_sight_active or mana < 300.0:
			return
		player.set("force_mana", maxf(0.0, mana - 100.0))
		deadly_sight_active = true
		_ds_tick = 0.0
		player.call("_play_sfx", "saber_on.wav", -2.0, 0.62)
		return
	elif pid == "pull":
		if mana < 20.0:
			return
		player.set("force_mana", mana - 20.0)
		_cast_cooldown = 0.40
		var cam: Camera3D = player.get("camera")
		player.call("_play_sfx", "force_jump.wav", -4.0, 1.28)
		_rpc_server_targeted_power.rpc_id(1, "pull", cam.global_position, -cam.global_transform.basis.z, s)
		return
	elif pid == "blinding":
		if mana < 100.0:
			return
		player.set("force_mana", mana - 100.0)
		_cast_cooldown = 0.50
		var cam: Camera3D = player.get("camera")
		player.call("_play_sfx", "force_speed.wav", -3.0, 1.65)
		_rpc_server_targeted_power.rpc_id(1, "blinding", cam.global_position, -cam.global_transform.basis.z, s)
		return
	elif pid == "throw":
		if mana < 30.0:
			return
		player.set("force_mana", mana - 30.0)
		_cast_cooldown = 0.45
		var cam: Camera3D = player.get("camera")
		player.call("_play_sfx", "td_throw.wav", -3.0, 0.85)
		_rpc_server_targeted_power.rpc_id(1, "throw", cam.global_position, -cam.global_transform.basis.z, s)
		return
	elif pid == "grip":
		if mana < 50.0:
			return
		player.set("force_mana", mana - 50.0)
		_cast_cooldown = 0.55
		var cam: Camera3D = player.get("camera")
		player.call("_play_sfx", "saber_off.wav", -4.0, 0.72)
		_rpc_server_targeted_power.rpc_id(1, "grip", cam.global_position, -cam.global_transform.basis.z, s)
		return
	elif pid == "destruction":
		if mana < 200.0:
			return
		player.set("force_mana", mana - 200.0)
		_cast_cooldown = 0.65
		var cam: Camera3D = player.get("camera")
		player.call("_play_sfx", "explosion.wav", -4.0, 1.35)
		_rpc_server_targeted_power.rpc_id(1, "destruction", cam.global_position, -cam.global_transform.basis.z, s)
		return


func tick(delta: float) -> void:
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

	# Force Grip choke tick (server deals damage, victim is immobilized)
	if gripped_timer > 0.0:
		gripped_timer = maxf(0.0, gripped_timer - delta)
		if multiplayer.is_server():
			_grip_tick -= delta
			if _grip_tick <= 0.0:
				_grip_tick = 0.50
				player.call("take_damage", _grip_dps * 0.50, _grip_attacker, "Force Grip")

	# Local authority continuous powers (Force Lightning hold F, Deadly Sight until Force empty!)
	if player.is_multiplayer_authority() and not bool(player.get("is_dead")):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("force_cast") and current_power_id() == "lightning":
			var ls := stars("lightning")
			var lcost := float(45 - ls * 5) # 40, 35, 30, 25 per tick
			_lightning_tick -= delta
			if ls > 0 and _lightning_tick <= 0.0 and float(player.get("force_mana")) >= lcost:
				_lightning_tick = 0.32
				player.set("force_mana", float(player.get("force_mana")) - lcost)
				var cam: Camera3D = player.get("camera")
				player.call("_play_sfx", "saber_swing.wav", -5.0, randf_range(1.65, 1.95))
				_rpc_server_targeted_power.rpc_id(1, "lightning", cam.global_position, -cam.global_transform.basis.z, ls)
		else:
			_lightning_tick = 0.0

		if deadly_sight_active:
			var ds := stars("deadly_sight")
			var mana := float(player.get("force_mana"))
			if ds <= 0 or mana <= 1.0:
				deadly_sight_active = false
			else:
				player.set("force_mana", maxf(0.0, mana - 46.0 * delta))
				_ds_tick -= delta
				if _ds_tick <= 0.0:
					_ds_tick = 0.40
					var cam: Camera3D = player.get("camera")
					_rpc_server_targeted_power.rpc_id(1, "deadly_sight", cam.global_position, -cam.global_transform.basis.z, ds)

	_update_visual_auras(delta)


func _update_visual_auras(delta: float) -> void:
	if _seeing_light != null:
		_seeing_light.visible = player.is_multiplayer_authority() and seeing_timer > 0.0
	if _protection_bubble != null:
		_protection_bubble.visible = protection_timer > 0.0 and not bool(player.get("is_dead"))
		if _protection_bubble.visible:
			_protection_bubble.rotate_y(delta * 2.2)
	if _absorb_ring != null:
		_absorb_ring.visible = absorb_timer > 0.0 and not bool(player.get("is_dead"))
		if _absorb_ring.visible:
			_absorb_ring.rotate_y(delta * 3.8)
			_absorb_ring.rotate_x(delta * 1.6)
	# Persuasion invisibility: hide character mesh from other players who don't have Seeing active!
	var rig: Node3D = player.get("_char_rig")
	if rig != null and not player.is_multiplayer_authority() and not bool(player.get("is_dead")):
		var local_seeing := false
		for n in get_tree().get_nodes_in_group("players"):
			if n.is_multiplayer_authority():
				var fs: Node = n.get_node_or_null("ForceSystem")
				if fs != null and float(fs.get("seeing_timer")) > 0.0:
					local_seeing = true
				break
		rig.visible = (persuasion_timer <= 0.0) or local_seeing


func get_hud_summary() -> Dictionary:
	var active_tags: Array[String] = []
	if speed_timer > 0.0:
		active_tags.append("SPEED %.0fs" % ceilf(speed_timer))
	if seeing_timer > 0.0:
		active_tags.append("SEEING %.0fs" % ceilf(seeing_timer))
	if persuasion_timer > 0.0:
		active_tags.append("INVIS %.0fs" % ceilf(persuasion_timer))
	if absorb_timer > 0.0:
		active_tags.append("ABSORB %.0fs" % ceilf(absorb_timer))
	if protection_timer > 0.0:
		active_tags.append("PROTECT %.0fs" % ceilf(protection_timer))
	if deadly_sight_active:
		active_tags.append("DEADLY SIGHT")
	var pid := current_power_id()
	var label := ""
	var cost := 0
	var st := 0
	if not pid.is_empty() and Profiles.POWERS.has(pid):
		label = String(Profiles.POWERS[pid]["label"]).to_upper()
		cost = int(Profiles.POWERS[pid]["cost"])
		st = stars(pid)
	return {
		"power_id": pid,
		"power_label": label,
		"power_stars": st,
		"power_cost": cost,
		"active_tags": active_tags,
		"blinded": clampf(blinded_timer * 0.45, 0.0, 1.0),
		"seeing": seeing_timer > 0.0,
		"gripped": gripped_timer > 0.0,
		"heal_flash": _heal_flash,
	}


# =============================================================================
# MULTIPLAYER RPCs (Server-Authoritative Combat & Synced VFX)
# =============================================================================

@rpc("any_peer", "call_local", "reliable")
func _rpc_sync_buff(buff_name: String, dur: float, s: int) -> void:
	if buff_name == "persuasion":
		persuasion_timer = dur
	elif buff_name == "absorb":
		absorb_timer = dur
	elif buff_name == "protection":
		protection_timer = dur
		protection_shields = [0.0, 75.0, 150.0, 200.0, 200.0][clampi(s, 1, 4)]


@rpc("any_peer", "call_local", "reliable")
func _rpc_server_heal(amount: float) -> void:
	if not multiplayer.is_server() or bool(player.get("is_dead")):
		return
	var new_hp := minf(100.0, float(player.get("health")) + clampf(amount, 0.0, 80.0))
	player.set("health", new_hp)
	player.call("_rpc_sync_vitals", new_hp, float(player.get("shields")), false)
	if multiplayer.get_peers().size() > 0:
		player.rpc("_rpc_sync_vitals", new_hp, float(player.get("shields")), false)


@rpc("any_peer", "call_local", "reliable")
func _rpc_apply_debuff(kind: String, dur: float, extra_f: float, attacker_id: int) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	if kind == "blind":
		if seeing_timer <= 0.0:
			blinded_timer = maxf(blinded_timer, dur)
	elif kind == "grip":
		gripped_timer = maxf(gripped_timer, dur)
		_grip_dps = extra_f
		_grip_attacker = attacker_id
		_grip_tick = 0.25
	elif kind == "pull_vel":
		if absorb_timer <= 0.0:
			player.velocity += Vector3(0.0, 3.2, 0.0)


@rpc("any_peer", "call_local", "reliable")
func _rpc_server_targeted_power(kind: String, origin: Vector3, fwd: Vector3, s: int) -> void:
	if not multiplayer.is_server() or bool(player.get("is_dead")):
		return
	var attacker_id := player.get_multiplayer_authority()
	var dir := fwd.normalized()
	var star_clamped := clampi(s, 1, 4)

	if kind == "destruction":
		var end_pos := _raycast_world(origin, dir, 48.0)
		var dmg := 20.0 + float(star_clamped) * 15.0 # 35, 50, 65, 80
		for n in get_tree().get_nodes_in_group("players"):
			if n is Node3D:
				var d := (n as Node3D).global_position.distance_to(end_pos)
				if d < 7.5:
					var f := clampf(1.0 - d / 7.5, 0.2, 1.0)
					if n.has_method("take_damage"):
						n.call("take_damage", dmg * f, attacker_id, "Force Destruction")
					if n is CharacterBody3D:
						var push := ((n as Node3D).global_position + Vector3.UP - end_pos).normalized()
						(n as CharacterBody3D).velocity += push * (15.0 * f)
		_rpc_spawn_vfx.rpc("destruction", origin + dir * 0.8, end_pos)
		return

	if kind == "throw":
		var target := _find_target_player(origin, dir, 40.0, 0.86)
		var end_pos := target.global_position + Vector3.UP if target != null else _raycast_world(origin, dir, 40.0)
		if target != null and target.has_method("take_damage"):
			target.call("take_damage", 16.0 + float(star_clamped) * 8.0, attacker_id, "Force Throw")
			target.velocity += dir * 9.0 + Vector3.UP * 3.0
		_rpc_spawn_vfx.rpc("throw", origin + dir * 0.9, end_pos)
		return

	if kind == "lightning":
		var target := _find_target_player(origin, dir, 10.5, 0.78)
		var end_pos := target.global_position + Vector3.UP * 1.1 if target != null else _raycast_world(origin, dir, 10.5)
		if target != null and target.has_method("take_damage"):
			target.call("take_damage", 13.0, attacker_id, "Force Lightning")
		_rpc_spawn_vfx.rpc("lightning", origin + dir * 0.55 + Vector3(0.0, -0.15, 0.0), end_pos)
		return

	if kind == "deadly_sight":
		var max_r := 30.0 + float(star_clamped) * 10.0 # 40, 50, 60, 70m
		var tick_dmg := float(star_clamped) * 6.5
		for n in get_tree().get_nodes_in_group("players"):
			if n == player or not (n is Node3D) or bool(n.get("is_dead")):
				continue
			var tp := (n as Node3D).global_position + Vector3.UP * 1.1
			var to_t := tp - origin
			var dist := to_t.length()
			if dist <= max_r and to_t.normalized().dot(dir) > 0.55:
				if n.has_method("take_damage"):
					n.call("take_damage", tick_dmg, attacker_id, "Deadly Sight")
				_rpc_spawn_vfx.rpc("deadly_sight", origin + dir * 0.4, tp)
		return

	var range_m := 10.0
	if kind == "pull":
		range_m = 5.0 + float(star_clamped) * 5.0 # 10, 15, 20, 25m
	elif kind == "blinding":
		range_m = 10.0 + float(star_clamped) * 10.0 # 20, 30, 40, 50m
	elif kind == "grip":
		range_m = 10.5

	var target := _find_target_player(origin, dir, range_m, 0.84)
	if target == null:
		return
	var t_fs: Node = target.get_node_or_null("ForceSystem")
	if kind == "pull":
		if t_fs != null and float(t_fs.get("absorb_timer")) > 0.0:
			return
		var pull_dir := (player.global_position - target.global_position).normalized()
		target.velocity += pull_dir * 13.5 + Vector3.UP * 4.0
		if t_fs != null:
			t_fs.rpc("_rpc_apply_debuff", "pull_vel", 0.5, 0.0, attacker_id)
	elif kind == "blinding":
		var b_dur: float = float([0.0, 5.0, 8.0, 12.0, 16.0][star_clamped])
		if t_fs != null:
			t_fs.rpc("_rpc_apply_debuff", "blind", b_dur, 0.0, attacker_id)
	elif kind == "grip":
		var g_dur := float(star_clamped + 1) # 2, 3, 4, 5s
		var g_total: float = float([0.0, 15.0, 50.0, 105.0, 180.0][star_clamped])
		if t_fs != null:
			t_fs.rpc("_rpc_apply_debuff", "grip", g_dur, g_total / g_dur, attacker_id)


func _raycast_world(origin: Vector3, dir: Vector3, max_dist: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	if space == null:
		return origin + dir * max_dist
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else (origin + dir * max_dist)


func _find_target_player(origin: Vector3, dir: Vector3, max_dist: float, min_dot: float) -> CharacterBody3D:
	var best: CharacterBody3D = null
	var best_dot := min_dot
	for n in get_tree().get_nodes_in_group("players"):
		if n == player or not (n is CharacterBody3D) or bool(n.get("is_dead")):
			continue
		var tp := (n as Node3D).global_position + Vector3.UP * 1.1
		var to_t := tp - origin
		var dist := to_t.length()
		if dist > max_dist or dist < 0.2:
			continue
		var d := to_t.normalized().dot(dir)
		if d > best_dot:
			best_dot = d
			best = n as CharacterBody3D
	return best


@rpc("any_peer", "call_local", "reliable")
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
		root.add_child(orb)
		orb.global_position = start_pos
		var travel_t := clampf(start_pos.distance_to(end_pos) / 36.0, 0.12, 0.85)
		var tw := orb.create_tween()
		tw.tween_property(orb, "global_position", end_pos, travel_t)
		tw.tween_callback(func():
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
			orb.queue_free()
		)
	elif kind == "throw":
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = 0.24
		rm.height = 0.44
		rm.radial_segments = 7
		rm.rings = 4
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.54, 0.36, 0.24, 1.0)
		rmat.emission_enabled = true
		rmat.emission = Color(0.85, 0.24, 0.14, 1.0)
		rmat.emission_energy_multiplier = 0.7
		rm.material = rmat
		rock.mesh = rm
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rock)
		rock.global_position = start_pos
		var travel_t := clampf(start_pos.distance_to(end_pos) / 34.0, 0.12, 0.90)
		var tw := rock.create_tween()
		tw.tween_property(rock, "global_position", end_pos, travel_t)
		tw.tween_callback(rock.queue_free)
