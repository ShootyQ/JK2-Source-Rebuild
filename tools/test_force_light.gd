# godot --headless --script tools/test_force_light.gd
extends SceneTree

const PLAYER := preload("res://scenes/player/jk_player.tscn")
const BOLT := preload("res://scripts/weapons/blaster_bolt.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func run() -> void:
	var pawn = PLAYER.instantiate()
	pawn.name = "1"
	pawn.force_rank = 8
	pawn.force_powers = {"healing": 4, "blinding": 4, "absorb": 4, "persuasion": 4, "seeing": 4}
	root.add_child(pawn)
	pawn.set_physics_process(false)
	var fs = pawn._force
	var fx = fs._light_fx
	var original = pawn._char_meshes[0].material_override
	var enemy = PLAYER.instantiate()
	enemy.name = "2"
	enemy.position.z = -6
	root.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(not fs.cast_power("healing") and pawn.force_mana == 400, "No overhealing")
	for level in range(1, 5):
		# Test the mechanics independently of the rank-8 bonus unlock.
		for power in ["healing", "blinding", "absorb", "persuasion", "protection"]:
			pawn.force_powers[power] = level
		fs.reset_life()
		pawn.force_mana = 400
		pawn.health = 10
		check(fs.cast_power("healing") and pawn.health == 10 + 20 * level and pawn.force_mana == 200, "Heal amount")
		fs.tick(0.1)
		check(fx.motes[fx.Mode.HEAL].visible, "Healing particles")
		fs.reset_life()
		pawn.force_mana = 400
		check(fs.cast_power("persuasion") and fs.persuasion_timer == level * 10 and pawn.force_mana == 150, "Concealment")
		fs.tick(0.0)
		check(pawn._char_meshes[0].material_override == fx.veil, "Owner refraction")
		check(fs._range_for("blinding") == 10 + level * 10, "Blind reach")
		check(fs.cast_power("blinding", 2, 0) and pawn.force_mana == 50, "Blind cost")
		check(enemy._force.blinded_timer == [0, 5, 8, 12, 16][level], "Blind duration")
		fs.reset_life()
		pawn.force_mana = 400
		check(fs.cast_power("absorb") and fs.absorb_timer == level * 5 and pawn.force_mana == 200, "Absorb")
		check(pawn._char_meshes[0].material_override == original, "Restore character material")
		for source in ["Force Grip", "Force Lightning", "Force Destruction", "Deadly Sight"]:
			check(fs.filter_incoming_damage(40, source) == 40 - 10 * level, source)
		check(fs.filter_incoming_damage(40, "Force Throw") == 40 and pawn.force_mana == 200 + level * 40, "Physical debris")
		fs.reset_life()
		pawn.force_mana = 0
		check(not fs.cast_power("protection"), "Empty pool")
		pawn.force_mana = 1
		check(fs.cast_power("protection") and pawn.force_mana == 0, "Low pool")
		check(fs.protection_shields == [0, 75, 150, 200, 200][level], "Bonus shield")
		check(fs.protection_timer == (50 if level == 4 else 42), "Protection duration")
		check(fs.filter_incoming_damage(220, "Lightsaber") == 220 - [0, 75, 150, 200, 200][level], "Overflow")
	fs.reset_life()
	pawn.force_mana = 400
	check(fs.cast_power("protection") and pawn.force_mana == 100, "Full Protection cost")
	fs.absorb_timer = 1
	pawn.force_powers.absorb = 2
	check(fs.filter_incoming_damage(80, "Force Grip") == 0 and pawn.force_mana == 140 and fs.protection_shields == 160, "Absorb before Protection")
	fs.filter_incoming_damage(160, "Lightsaber")
	var bolt := BOLT.new()
	root.add_child(bolt)
	bolt.set_physics_process(false)
	bolt.setup(Vector3(0, 1, -2), Vector3.BACK, 72, Color.RED, 18, enemy.get_rid(), 2)
	bolt._physics_process(0.04)
	check(bolt.velocity.z < 0 and not bolt.is_queued_for_deletion(), "Bolt should bounce off depleted Protection")
	fs.tick(0.1)
	check(fx.hits[0].w < 1 and fx.hits[0].z < 0 and fx.ward.visible, "Localized shield hit")
	check(fx.intake_left > 0, "Absorption energy")
	fs.tick(0.5)
	check(fx.hits[0].w == 1 and fx.intake_left == 0, "Transient effects expire")
	fs.reset_life()
	fs._apply_debuff("blind", 16, 0, 2)
	pawn._sync_weapon(2)
	pawn._try_fire_blaster()
	pawn._start_grenade_charge()
	check(pawn.ammo == 150 and not pawn._grenade_charging, "Blind ranged attacks")
	pawn._sync_weapon(1)
	pawn._sync_saber_swing(0)
	check(pawn._attack_timer > 0, "Blind saber swing")
	fs.tick(0.2)
	check(fs.get_hud_summary().blinded == 1, "Blind ramp")
	fs.blinded_timer = 1.2
	check(is_equal_approx(fs.get_hud_summary().blinded, 0.5), "Blind recovery")
	const Settings = preload("res://scripts/settings/user_settings.gd")
	const FILE = "user://test_light_settings.json"
	Settings.reduced_flashes = true
	Settings.save_to_disk(FILE)
	Settings.reset_defaults(false)
	check(not Settings.reduced_flashes, "Flash default")
	Settings.load_from_disk(FILE)
	check(Settings.reduced_flashes and is_equal_approx(fs.get_hud_summary().blinded, 0.5), "Reduced flashes preserve opacity")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	if failures == 0:
		print("PASS: Light star scaling, costs, absorption, blind attacks and projectile reflection")
	quit(1 if failures else 0)
