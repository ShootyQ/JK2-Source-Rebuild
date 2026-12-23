extends Node3D

const Visual := preload("res://scripts/maps/oasis_props.gd")
const Models := preload("res://scripts/maps/pickup_models.gd")
var loot := {}
var _pack: Node3D
var _skin := ""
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
	if kind == "switch":
		add_to_group("force_secret")
	else:
		_display = Node3D.new()
		add_child(_display)
		_phase = index * 0.83
	if kind != "pack":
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
	if kind == "pack":
		loot = contents if available else {}
		if available and _skin != loot.skin:
			if _pack:
				_pack.free()
			_display.scale = Vector3.ONE
			_appear = 1.0
			_skin = loot.skin
			_pack = Models.build(_skin)
			_display.add_child(_pack)
	set_process(available and _display != null)
	global_position = point
	active = available
	lit = powered
	set_meta("pull_version", version)
	if is_processing() and available and not visible:
		_appear = 0.0
		_display.scale = Vector3.ONE * 0.001
	visible = active or kind == "switch"
	if kind == "switch":
		$Beacon.visible = lit


func pull_display() -> Node3D:
	return _display


func can_force_pull(pawn: Node) -> bool:
	if not active or pawn.is_dead or pawn.multiplayer != multiplayer:
		return false
	match kind:
		"pack": return pawn.needs_pack(loot)
		"bacta": return pawn.bacta < pawn.MAX_BACTA
		"health": return pawn.health < 100
		"shield", "fullshield": return pawn.shields < 100
		"energy": return pawn.ammo < 300
		"bryar": return not pawn.has_weapon(2) or pawn.ammo < 300
		"rifle": return not pawn.has_weapon(3) or pawn.ammo < 300
		"concussion": return not pawn.has_weapon(8) or pawn.power_cells < 300
		"crossbow": return not pawn.has_weapon(4) or pawn.power_cells < 300
		"power": return pawn.power_cells < 300
		"detonator": return not pawn.has_weapon(5) or pawn.rail_charges < 30
		"sequencer": return pawn.sequencers < pawn.MAX_SEQUENCERS
		"repeater": return not pawn.has_weapon(10) or pawn.power_cells < 300
		"thermal": return pawn.grenades < pawn.MAX_GRENADES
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
		elif kind in ["energy", "rail", "power", "thermal", "sequencer"]:
			timer = get_parent().ammo_respawn
		elif kind in ["bryar", "rifle", "crossbow", "detonator", "concussion", "repeater"]:
			timer = get_parent().weapon_respawn
		else:
			timer = get_parent().pickup_respawn
	active = false
	get_parent().publish_item(self)
