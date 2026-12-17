extends SceneTree

class Pullable extends Node3D:
	var recipient: Node

	func can_force_pull(_caster: Node) -> bool:
		return recipient == null

	func force_pull(caster: Node) -> void:
		recipient = caster


var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func run() -> void:
	var pawn = preload("res://scenes/player/jk_player.tscn").instantiate()
	pawn.name = "1"
	pawn.force_rank = 8
	pawn.force_powers = {"jump": 4, "speed": 4, "pull": 4, "seeing": 4}
	root.add_child(pawn)
	pawn.set_physics_process(false)
	var fs = pawn._force
	var item := Pullable.new()
	item.position = Vector3(0, 1, -6)
	item.add_to_group("force_pullable")
	item.set_meta("pull_version", 1)
	root.add_child(item)
	await physics_frame
	var id: int = fs._target_id(item)
	check(not fs.cast_power("pull", id, 0) and pawn.force_mana == 400, "Stale pickup")
	check(fs.cast_power("pull", id, 1) and item.recipient == pawn and pawn.force_mana == 380, "Map Pull")
	fs.tick(0.5)
	check(not fs.cast_power("pull", id, 1), "Repeated pickup")
	check(fs.jump_speed(0.1) == fs.jump_speed(2.0) and fs.jump_speed(1.0) < fs.jump_speed(2.0), "Jump curve")
	for level in range(1, 5):
		pawn.force_powers.speed = level
		pawn.force_powers.seeing = level
		pawn.force_powers.pull = level
		fs.reset_life()
		pawn.force_mana = 400
		check(fs._range_for("pull") == 5 + level * 5, "Pull reach")
		check(fs.cast_power("speed") and fs.speed_timer == 5.5 + level * 2.5, "Speed duration")
		check(not fs.cast_power("speed") and pawn.force_mana == 380, "Speed stacking")
		fs._apply_debuff("blind", 5, 0, 2)
		check(fs.cast_power("seeing") and fs.seeing_timer == 5 + level * 5, "Seeing duration")
		fs._apply_debuff("blind", 10, 0, 2)
		check(fs.blinded_timer == 5 and pawn.force_mana == 350, "Blind prevention and Seeing cost")
		check(fs.seeing_contacts().objects.has(item), "Seeing discovery")
	fs._apply_impact(12, 1)
	fs._apply_impact(12, -1)
	check(pawn.health == 100, "Ordinary jump damage")
	for normal in [0, -1, 1]:
		var hp: float = pawn.health
		fs._apply_impact(26, normal)
		check(pawn.health < hp, "Impact normal %s" % normal)
		fs.tick(0.4)
	fs.reset_life()
	check(fs.seeing_contacts().objects.is_empty(), "Contacts after Seeing")
	if failures == 0:
		print("PASS: Neutral costs, durations, object Pull, blindness, jump curve and impacts")
	quit(1 if failures else 0)
