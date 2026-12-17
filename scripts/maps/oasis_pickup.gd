extends Node3D

const Visual := preload("res://scripts/maps/oasis_props.gd")
var kind: String
var active := true
var dropped := false
var timer := 0.0
var lit := false
var index: int


func _ready() -> void:
	add_to_group("force_pullable")
	Visual.pickup(self, kind)
	set_meta("pull_id", -1 - index)
	set_meta("pull_version", 0)
	apply_state(global_position, active, lit, 0)


func apply_state(point: Vector3, available: bool, powered: bool, version: int) -> void:
	global_position = point
	active = available
	lit = powered
	set_meta("pull_version", version)
	visible = active or kind == "switch"
	if kind == "switch":
		$Beacon.visible = lit


func can_force_pull(pawn: Node) -> bool:
	if not active or pawn.is_dead or pawn.multiplayer != multiplayer:
		return false
	match kind:
		"health": return pawn.health < 100
		"shield": return pawn.shields < 100
		"energy": return pawn.ammo < 300
		"bryar": return not pawn.has_weapon(2) or pawn.ammo < 300
		"rifle": return not pawn.has_weapon(3) or pawn.ammo < 300
		"power": return pawn.power_cells < 300
		"rail": return pawn.rail_charges < 30
		"switch": return true
	return false


func force_pull(pawn: Node) -> void:
	if not multiplayer.is_server() or not can_force_pull(pawn):
		return
	if kind == "switch":
		lit = not lit
		timer = 0.75
	else:
		pawn.collect_supply(kind, get_parent().energy_per_box)
		timer = 0.0 if dropped else get_parent().pickup_respawn
	active = false
	get_parent().publish_item(self)
