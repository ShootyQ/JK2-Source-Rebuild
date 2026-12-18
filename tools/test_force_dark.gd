# godot --headless --script tools/test_force_dark.gd
extends SceneTree

const PLAYER := preload("res://scenes/player/jk_player.tscn")
const DEBRIS := preload("res://scripts/player/force_debris.gd")
var failures := 0


class TestPool extends Area3D:
	func contains_surface(point: Vector2) -> bool:
		return point.length() < 2.0


class TestMap extends Node3D:
	var splashes := 0
	func add_water_wave(_p: Vector3, _d: Vector2, _s: float) -> void:
		splashes += 1


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func spawn(id: int, pos: Vector3) -> Node:
	var pawn = PLAYER.instantiate()
	pawn.name = str(id)
	pawn.force_rank = 8
	pawn.force_powers = {"throw": 4, "grip": 4, "lightning": 4, "destruction": 4}
	pawn.position = pos
	root.add_child(pawn)
	pawn.set_physics_process(false)
	return pawn


func box(body: PhysicsBody3D, pos: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = pos
	root.add_child(body)


func run() -> void:
	var map := TestMap.new()
	root.add_child(map)
	var pool := TestPool.new()
	map.add_child(pool)
	pool.set_meta("surface_y", 0.0)
	pool.add_to_group("force_pool")
	DEBRIS.DarkFX.impact(map, Vector3(0, 0.5, 0))
	DEBRIS.DarkFX.impact(map, Vector3(3, 0.5, 0))
	check(map.splashes == 1 and map.has_node("ForceBreach"), "Splash respects pool boundary")
	map.free()
	var host = spawn(1, Vector3.ZERO)
	var enemy = spawn(2, Vector3(0, 0, -6))
	var fs = host._force
	var victim = enemy._force
	var other = spawn(3, Vector3(3,0,-5))
	await physics_frame
	await physics_frame
	fs._target("deadly_sight")
	check(enemy.shields < 100 and other.shields < 100 and fs._dark_fx.get_child_count() == 4, "Simultaneous Sight impacts")
	other.free()
	await physics_frame
	for level in range(1, 5):
		for power in ["grip", "lightning", "deadly_sight"]:
			host.force_powers[power] = level
		fs.reset_life()
		host.force_mana = 400
		enemy.health = 100
		enemy.shields = 100
		check(fs.cast_power("grip", 2, 0) and host.force_mana == 350, "Grip cost")
		victim.tick(0.49)
		check(enemy.shields == 100, "Early Grip damage")
		check(victim._dark_fx.struggling and enemy._char_rig.position.y > 0 and enemy.position.y == 0, "Visual struggle only")
		fs.tick(0.6)
		check(not fs.cast_power("grip", 2, 0), "No stacked Grip")
		victim.tick(level + 0.51)
		check(not victim.is_gripped() and 200 - enemy.health - enemy.shields == (2 * level + 1) * 5 * level, "Grip total %d" % level)
		enemy.health = 100
		enemy.shields = 100
		host.force_mana = 400
		check(fs.cast_power("lightning") and host.force_mana == 355 + 5 * level, "Lightning cost")
		fs.tick(0.319)
		check(not fs.cast_power("lightning"), "Rapid taps")
		fs.tick(0.002)
		check(fs.cast_power("lightning") and enemy.health + enemy.shields == 174, "Lightning cadence")
		fs.tick(0.32)
		host.force_mana = 1
		check(not fs.cast_power("lightning"), "Insufficient energy")
		host.force_mana = 300
		enemy.health = 100
		enemy.shields = 100
		check(fs.cast_power("deadly_sight") and host.force_mana == 0, "Sight cost")
		fs.tick(0.51)
		check(fs._dark_fx.eyes.visible and fs._dark_fx.has_node("SightHit"), "Eyes and target effect")
		check(get_node_count_in_group("dark_lamp") <= 4, "Dynamic light cap")
		fs.tick(7.49)
		check(not fs._dark_fx.eyes.visible, "Eyes clear")
		check(not fs.deadly_sight_active and 200 - enemy.health - enemy.shields == 7.5 * level * level, "Sight total %d" % level)

	host.force_mana = 400
	enemy.health = 100
	enemy.shields = 100
	fs.cast_power("grip", 2, 0)
	host.take_damage(1)
	check(not victim.is_gripped(), "Damage releases Grip")
	check(not victim._dark_fx.struggling and enemy._char_rig.position == Vector3.ZERO, "Immediate visual release")
	fs.tick(1)
	fs.cast_power("grip", 2, 0)
	var wall := StaticBody3D.new()
	box(wall, Vector3(0, 1, -3), Vector3(5, 5, 0.2))
	await physics_frame
	victim.tick(0.5)
	check(not victim.is_gripped() and enemy.shields == 100, "Cover releases Grip")
	fs.tick(1)
	host.force_mana = 400
	fs.cast_power("destruction")
	for i in 18:
		await physics_frame
	check(host.shields < 99 and host.velocity.z > 0 and enemy.shields == 100, "Blast self damage and cover")
	wall.free()
	await physics_frame
	fs.tick(1)
	host.force_mana = 400
	check(not fs.cast_power("throw", 2, 0) and host.force_mana == 400, "No debris, no cost")
	var prop := DEBRIS.new()
	prop.gravity_scale = 0
	box(prop, Vector3(2, 1, -2), Vector3.ONE * 0.4)
	await physics_frame
	host.force_powers.throw = 1
	check(not fs.cast_power("throw", 2, 0), "Narrow cone")
	host.force_powers.throw = 4
	check(fs.cast_power("throw", 2, 0) and host.force_mana == 370 and enemy.shields == 100, "Launch existing prop")
	await physics_frame
	await physics_frame
	check(not prop._model.rotation.is_zero_approx(), "Tumble during flight")
	for i in 16:
		await physics_frame
	check(enemy.health + enemy.shields == 168, "One physical impact")
	check(root.has_node("PropImpact") and prop._model.rotation.is_zero_approx(), "Debris tumble and hit")
	prop.free()
	fs.tick(1)
	fs.cast_power("destruction")
	enemy.position.x = 4
	for i in 20:
		await physics_frame
	check(enemy.health + enemy.shields == 168, "Dodge orb")
	# Push a player off a short platform and let real movement handle the fall.
	var ledge := StaticBody3D.new()
	enemy.position.x = 15
	box(ledge, Vector3(0, -0.5, 0), Vector3(2, 1, 2))
	host.velocity = Vector3.ZERO
	host.health = 100
	host.shields = 100
	await physics_frame
	fs._blast(Vector3(0, 1, -2), ledge, 4)
	for frame in 40:
		await physics_frame
		host.velocity.y -= host.gravity / 60.0
		host.move_and_slide()
	check(host.position.z > 1 and host.position.y < 0, "Knockback over a ledge")
	host.position = Vector3.ZERO
	enemy.position = Vector3(0, 0, -6)
	await physics_frame
	fs.tick(2)
	host.force_mana = 400
	check(fs.cast_power("grip", 2, 0), "Grip before death")
	host.take_damage(1000)
	check(not victim.is_gripped(), "Dead caster")
	host._rpc_respawn(Vector3.ZERO, Vector3.ZERO)
	check(fs.cast_power("grip", 2, 0), "Grip before disconnect")
	host.free()
	victim.tick(0.1)
	check(not victim.is_gripped(), "Missing caster")
	if failures == 0:
		print("PASS: Dark scaling, interruptions, costs, cadence, cover, debris and dodge")
	quit(1 if failures else 0)
