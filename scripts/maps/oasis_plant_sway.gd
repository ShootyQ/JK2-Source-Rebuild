extends Node

# Subtle, root-pinned desert breeze sway for solid Meshy GLB trees, ferns, and cacti.
# Keeps original PBR materials untouched and avoids rubbery vertex-shader mesh distortion.
var _items: Array[Dictionary] = []
var _time: float = 0.0


func register(node: Node3D, root_pos: Vector3, root_offset: Vector3, amp: float, speed: float) -> void:
	var phase: float = root_pos.x * 0.34 + root_pos.z * 0.19
	_items.append({
		"node": node,
		"root_pos": root_pos,
		"root_offset": root_offset,
		"base_basis": node.global_basis,
		"amp": amp,
		"speed": speed,
		"phase": phase,
	})


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	_time += delta
	for entry in _items:
		var node: Node3D = entry["node"]
		if not is_instance_valid(node):
			continue
		var phase: float = float(entry["phase"])
		var speed: float = float(entry["speed"])
		var amp: float = float(entry["amp"])
		var gust: float = sin(phase - _time * speed) * 0.65 + sin(phase * 0.47 - _time * speed * 0.53 + 1.4) * 0.35
		var cross: float = sin(phase * 1.25 - _time * speed * 1.31 + 2.3) * 0.35
		# Shared oasis wind direction (0.90, 0, 0.43): tilt around cross axis + gentle perpendicular sway
		var tilt_x: float = (0.43 * gust - 0.90 * cross) * amp
		var tilt_z: float = (-0.90 * gust - 0.43 * cross) * amp
		var wind_rot := Basis.from_euler(Vector3(tilt_x, 0.0, tilt_z))
		var base_basis: Basis = entry["base_basis"]
		var tilted: Basis = wind_rot * base_basis
		var root_pos: Vector3 = entry["root_pos"]
		var root_offset: Vector3 = entry["root_offset"]
		node.global_basis = tilted
		node.global_position = root_pos - tilted * root_offset
