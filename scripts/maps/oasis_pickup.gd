extends Node3D

const Visual := preload("res://scripts/maps/oasis_props.gd")
const Profiles := preload("res://scripts/player/character_profiles.gd")
var loot := {}
var _pack: Sprite3D
var kind: String
var active := true
var dropped := false
var timer := 0.0
var lit := false
var index: int
var _display: Node3D
var _phase := 0.0
var _appear := 1.0


func _ready() -> void:
	add_to_group("force_pullable")
	set_process(kind != "switch" and not dropped)
	if is_processing():
		_display = Node3D.new()
		add_child(_display)
		_phase = index * 0.83
	if kind == "pack":
		_pack = Sprite3D.new()
		_pack.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_pack.pixel_size = 0.0016
		_pack.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		add_child(_pack)
	else:
		Visual.pickup(_display if _display else self, kind)
	set_meta("pull_id", -1 - index)
	set_meta("pull_version", 0)
	apply_state(global_position, active, lit, 0)


# Only move the visual. Keep network state and Force Pull anchors stationary.
func _process(delta: float) -> void:
	if not active:
		return
	_phase = fmod(_phase + delta * TAU / 6.0, TAU)
	_display.rotation.y = _phase
	_display.position.y = sin(_phase * 2.0) * 0.02
	if _appear < 1.0:
		_appear = minf(1.0, _appear + delta / 0.2)
		_display.scale = Vector3.ONE * smoothstep(0.0, 1.0, _appear)


func apply_state(point: Vector3, available: bool, powered: bool, version: int, contents: Dictionary = {}) -> void:
	if _pack:
		loot = contents if available else {}
		_pack.texture = Profiles.pack_texture(loot.skin) if available else null
	global_position = point
	active = available
	lit = powered
	set_meta("pull_version", version)
	if _display and available and not visible:
		_appear = 0.0
		_display.scale = Vector3.ONE * 0.001
	visible = active or kind == "switch"
	if kind == "switch":
		$Beacon.visible = lit


func can_force_pull(pawn: Node) -> bool:
	if not active or pawn.is_dead or pawn.multiplayer != multiplayer:
		return false
	match kind:
		"pack": return pawn.needs_pack(loot)
		"health": return pawn.health < 100
		"shield": return pawn.shields < 100
		"energy": return pawn.ammo < 300
		"bryar": return not pawn.has_weapon(2) or pawn.ammo < 300
		"rifle": return not pawn.has_weapon(3) or pawn.ammo < 300
		"crossbow": return not pawn.has_weapon(4) or pawn.power_cells < 300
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
		if kind == "pack":
			active = false
			pawn.collect_pack(loot)
		else:
			pawn.collect_supply(kind, get_parent().energy_per_box)
		if dropped:
			timer = 0.0
		elif kind in ["energy", "rail", "power"]:
			timer = get_parent().ammo_respawn
		elif kind in ["bryar", "rifle", "crossbow"]:
			timer = get_parent().weapon_respawn
		else:
			timer = get_parent().pickup_respawn
	active = false
	get_parent().publish_item(self)
