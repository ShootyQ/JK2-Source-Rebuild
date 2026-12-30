extends RefCounted

# Sample actual map surfaces on the host. The converted OBJ is local to each PC.
const ORIGINAL := "res://assets/models/maps/m10_pickups.json"


static func original_layout() -> Dictionary:
	if not FileAccess.file_exists(ORIGINAL):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL))
	if data is Dictionary and data.has("items") and data.has("racks"):
		return data
	push_warning("Invalid Oasis pickup file. Using generated supplies.")
	return {}


static func _nearest_wall_inward(space: PhysicsDirectSpaceState3D, floor_pos: Vector3, max_dist: float = 4.2) -> Vector3:
	var inward := Vector3.ZERO
	var nearest: float = max_dist
	for h in [0.65, 1.25]:
		var eye: Vector3 = floor_pos + Vector3.UP * float(h)
		for i in 16:
			var end: Vector3 = eye + Vector3.RIGHT.rotated(Vector3.UP, float(i) * PI / 8.0) * nearest
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end))
			if hit.is_empty():
				continue
			var hn: Vector3 = hit["normal"]
			if absf(hn.y) > 0.78 or not (hit["collider"] is StaticBody3D):
				continue
			var hp: Vector3 = hit["position"]
			var d: float = eye.distance_to(hp)
			if d < nearest:
				nearest = d
				inward = Vector3(hn.x, 0.0, hn.z).normalized()
				if inward.dot(eye - hp) < 0.0:
					inward = -inward
	return inward


# Use the wall only to find the cross-ramp direction. Measure both edges
# on walkable ground, so the rock bevel doesn't count toward the width.
static func _ledge_center(space: PhysicsDirectSpaceState3D, floor_pos: Vector3, faces = null) -> Vector3:
	var eye: Vector3 = floor_pos + Vector3.UP * 0.65
	var inward: Vector3 = _nearest_wall_inward(space, floor_pos, 4.2)
	if inward == Vector3.ZERO:
		if faces != null:
			var auto_mid: Vector3 = _checked_narrowest(space, faces, floor_pos, Vector3.ZERO)
			if auto_mid.is_finite():
				return auto_mid
		return floor_pos

	if faces != null:
		var mid_f: Vector3 = _checked_center(space, faces, floor_pos, inward)
		if mid_f.is_finite() and mid_f != floor_pos:
			return mid_f
		var narrow_mid: Vector3 = _checked_narrowest(space, faces, floor_pos, inward)
		if narrow_mid.is_finite():
			return narrow_mid
		if mid_f == floor_pos:
			return mid_f

	var near_edge: float = 0.0
	var far_edge: float = 0.0
	for side in [-1.0, 1.0]:
		var s_val: float = float(side)
		var previous: Vector3 = floor_pos
		for i in range(1, 56):
			var probe: Vector3 = floor_pos + inward * (s_val * float(i) * 0.2)
			probe.y = previous.y
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.45, probe - Vector3.UP * 0.85))
			var distance: float = float(i) * 0.2 - 0.1
			if s_val < 0.0 and (hit.is_empty() or Vector3(hit["normal"]).y < 0.83 or absf(Vector3(hit["position"]).y - previous.y) > 0.16):
				near_edge = distance
				break
			if hit.is_empty() or Vector3(hit["position"]).y < previous.y - 0.45:
				far_edge = distance
				break
			if Vector3(hit["normal"]).y < 0.75 or absf(Vector3(hit["position"]).y - previous.y) > 0.22:
				if s_val > 0.0 and distance >= 1.4:
					far_edge = distance
					break
				return floor_pos
			previous = hit["position"]
	var width: float = near_edge + far_edge
	var shift: float = (far_edge - near_edge) * 0.5
	if width < 1.3 or width > 11.5 or shift < 0.18:
		return floor_pos
	var mid: Vector3 = floor_pos + inward * shift
	var support: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 1.1, mid - Vector3.UP * 1.1))
	if support.is_empty() or Vector3(support["normal"]).y < 0.80:
		return floor_pos
	var sup_pos: Vector3 = support["position"]
	var headroom: Vector3 = sup_pos + Vector3.UP * 0.65
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, headroom)).is_empty():
		return floor_pos
	return sup_pos


static func _validate_mid(space: PhysicsDirectSpaceState3D, foot: Vector3, mid: Vector3) -> Vector3:
	if not mid.is_finite() or mid == foot:
		return mid
	var up: Vector3 = Vector3.UP * 0.75
	var support: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + up, mid - up * 1.4))
	if not support.is_empty() and Vector3(support["normal"]).y > 0.80:
		var sup_pos: Vector3 = support["position"]
		var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + up, sup_pos + up))
		if wall.is_empty():
			return sup_pos
	return Vector3.INF


static func _checked_center(space: PhysicsDirectSpaceState3D, faces, foot: Vector3, across: Vector3) -> Vector3:
	var candidate: Vector3 = faces.ramp_center(foot, across)
	return _validate_mid(space, foot, candidate)


static func _checked_narrowest(space: PhysicsDirectSpaceState3D, faces, foot: Vector3, preferred: Vector3) -> Vector3:
	var candidate: Vector3 = faces.narrowest_center(foot, preferred)
	return _validate_mid(space, foot, candidate)


static func _supply_center(space: PhysicsDirectSpaceState3D, ground: Dictionary) -> Vector3:
	var foot: Vector3 = ground["position"]
	var gn: Vector3 = ground["normal"]
	var col: Object = ground["collider"]
	if not col.has_meta("oasis_faces"):
		return _ledge_center(space, foot)
	var faces = col.get_meta("oasis_faces")
	# 1. Prefer the nearby cliff wall normal + narrowest walkway chord first!
	# Sculpted rock ramps have 3D vertex noise, so a single triangle's `ground.normal.cross(UP)`
	# often points diagonally along the ramp instead of straight across the walkway.
	var inward: Vector3 = _nearest_wall_inward(space, foot, 4.2)
	if inward != Vector3.ZERO:
		var narrow_wall: Vector3 = _checked_narrowest(space, faces, foot, inward)
		if narrow_wall.is_finite() and narrow_wall != foot:
			return narrow_wall
		var wall_mid: Vector3 = _checked_center(space, faces, foot, inward)
		if wall_mid.is_finite() and wall_mid != foot:
			return wall_mid
	# 2. Try automatic narrowest cross-walkway chord (handles open bridges/ramps without an adjacent wall).
	var auto_narrow: Vector3 = _checked_narrowest(space, faces, foot, gn.cross(Vector3.UP))
	if auto_narrow.is_finite() and auto_narrow != foot:
		return auto_narrow
	# 3. Clean planar slope grade fallback (e.g. crisp metal ramps without an outer wall).
	if gn.y >= 0.8:
		var grade_mid: Vector3 = _checked_center(space, faces, foot, gn.cross(Vector3.UP))
		if grade_mid.is_finite():
			return grade_mid
	return _ledge_center(space, foot, faces)


static func generate(map: Node3D, original: Dictionary = {}) -> Array:
	var mesh: ArrayMesh = map.get_node("MapMesh").mesh
	var center: Vector3 = map.get_meta("plunge_center", mesh.get_aabb().get_center())
	var space := map.get_world_3d().direct_space_state
	var seeds: Array[Vector3] = []
	var reserved: Array[Vector3] = []
	var entries := []
	var imported := {}
	if map.has_meta("grid_source"):
		var source: Array = map.get_meta("grid_source")
		map.remove_meta("grid_source")
		var grid := preload("res://scripts/maps/ramp_sites.gd").find(source[0], source[1], space)
		if not grid.is_empty():
			map.set_meta("ramp_grid",grid)
			print("Oasis ramp grid wall and ports: ",grid)
		else:
			push_warning("Oasis ramp grid: could not match the upper wall square and three openings")
	if map.has_meta("ramp_grid"):
		entries.append(map.get_meta("ramp_grid"))
		imported["switch"] = true
	for row in original.get("items", []):
		var pos := Vector3(row[1][0], row[1][1], row[1][2])
		reserved.append(pos)
		if row[0] not in ["power","energy","rail","detonator","thermal","rifle","bryar","crossbow","concussion","sequencer","repeater","health","bacta","shield","fullshield"]:
			continue
		var clearance: float = 0.39 if row[0] == "bacta" else 0.31
		if row[2] != null:
			pos.y = float(row[2]) + clearance
		else:
			var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.65, pos + Vector3.DOWN * 1.6))
			# Allow normal.y > 0.42 because Laplacian rock rounding bevels the wall-to-floor corner (~45 deg)
			# right under wall-hugging JK item coordinates!
			if not ground.is_empty() and Vector3(ground["normal"]).y > 0.42:
				var foot: Vector3 = ground["position"]
				var adjusted: Vector3 = _supply_center(space, ground)
				pos = adjusted + Vector3.UP * maxf(pos.y - foot.y, clearance)
				reserved[-1] = pos
		entries.append([row[0], pos])
		imported[row[0]] = true
	for rack in original.get("racks", []):
		var base: Array = rack[0]
		entries.append(["rack", Vector3(base[0], base[1], base[2]), rack[1], rack[2], rack[3], rack[4]])
	var water := []
	for child in map.get_children():
		if child.has_method("contains_surface"):
			water.append(child)
	if map.has_node("SpawnPoints"):
		for spawn in map.get_node("SpawnPoints").get_children():
			reserved.append(spawn.global_position)
			for i in 8:
				seeds.append(spawn.global_position + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4) * 4)
	for i in 36:
		seeds.append(center + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (3 + i % 9))
	var metal := {}
	var platforms: Array[Vector3] = []
	for surface in mesh.get_surface_count():
		var label := mesh.surface_get_name(surface).to_lower()
		var industrial := false
		for tag in ["met", "deck", "grate", "grt", "rust", "fstud", "bridg", "cat", "mach"]:
			if label.contains(tag):
				industrial = true
		var arrays := mesh.surface_get_arrays(surface)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := v.size() if idx.is_empty() else idx.size()
		var accepted := 0
		for j in range(0, count - 2, 3):
			var a := v[j if idx.is_empty() else idx[j]]
			var b := v[j+1 if idx.is_empty() else idx[j+1]]
			var c := v[j+2 if idx.is_empty() else idx[j+2]]
			var normal := (c-a).cross(b-a)
			if absf(normal.y) < 1 or absf(normal.normalized().y) < 0.93:
				continue
			var point := (a + b + c) / 3
			if industrial:
				metal[point] = true
				platforms.append(point)
			else:
				seeds.append(point)
			accepted += 1
			if accepted >= 64:
				break

	# Preserve room for decks even when a densely tessellated canyon dominates.
	seeds = platforms.slice(0, 48) + seeds
	var clear := PhysicsShapeQueryParameters3D.new()
	var volume := BoxShape3D.new()
	volume.size = Vector3(1.1, 1.8, 1.1)
	clear.shape = volume
	var sites := []
	for seed in seeds:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(seed + Vector3.UP * 1.1, seed + Vector3.DOWN * 2.2))
		if hit.is_empty() or Vector3(hit["normal"]).y < 0.92:
			continue
		var point: Vector3 = hit["position"]
		if reserved.any(func(p: Vector3): return p.distance_squared_to(point) < 6.25):
			continue
		if water.any(func(pool): return pool.get_meta("surface_y") > point.y and pool.contains_surface(Vector2(point.x, point.z))):
			continue
		clear.transform.origin = point + Vector3.UP * 1.05
		if not space.intersect_shape(clear, 1).is_empty():
			continue
		var roof: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.UP * 8))
		sites.append({"ground": hit, "pos": point, "covered": not roof.is_empty(), "metal": metal.has(seed)})
		reserved.append(point)
		if sites.size() >= 160:
			break
	# Alternate supplies and debris so even small layouts get a mix.
	for kind in ["rock","health","cargo","energy","scrap","shield","rock","switch","rifle","cargo","power","crossbow","bacta","scrap","detonator","rail","thermal","sequencer","repeater","rock","concussion","bryar","energy","cargo","shield","rock","health","scrap","energy","rock","power","cargo","energy","rock","scrap","fullshield"]:
		if imported.has(kind):
			continue
		if sites.is_empty():
			break
		var best := 0
		var score := -INF
		for i in sites.size():
			var site: Dictionary = sites[i]
			var site_pos: Vector3 = site["pos"]
			var value := 0.0
			if kind == "rock":
				value = -center.distance_to(site_pos)
			elif kind in ["scrap", "switch"]:
				value = 1000.0 if bool(site["covered"]) else 0.0
			elif kind == "cargo":
				value = 1000.0 if bool(site["metal"]) else 0.0
			var nearest := 15.0
			for entry in entries:
				nearest = minf(nearest, Vector3(entry[1]).distance_to(site_pos))
			value += nearest * (0.2 if kind == "rock" else 1.0)
			if value > score:
				score = value
				best = i
		var chosen: Dictionary = sites.pop_at(best)
		var floor_pos: Vector3 = chosen["pos"]
		if kind not in ["rock","cargo","scrap","switch"]:
			var ch_ground: Dictionary = chosen["ground"]
			var shifted: Vector3 = _supply_center(space, ch_ground)
			if not entries.any(func(entry): return Vector3(entry[1]).distance_squared_to(shifted) < 1.0):
				floor_pos = shifted
		var height: float = 0.32 if kind in ["rock","cargo","scrap"] else (0.72 if kind == "switch" else 0.48)
		entries.append([kind, floor_pos + Vector3.UP * height])
	for i in 6:
		entries.append(["pack", Vector3.ZERO, true])
	return entries
