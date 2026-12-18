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


# Use the wall only to find the cross-ramp direction. Measure both edges
# on walkable ground, so the rock bevel doesn't count toward the width.
static func _ledge_center(space: PhysicsDirectSpaceState3D, floor_pos: Vector3, faces = null) -> Vector3:
	var eye := floor_pos + Vector3.UP * 0.65
	var inward := Vector3.ZERO
	var nearest := 2.6
	for i in 12:
		var end := eye + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 6) * nearest
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end))
		if hit.is_empty() or absf(hit.normal.y) > 0.78 or not hit.collider is StaticBody3D:
			continue
		nearest = eye.distance_to(hit.position)
		inward = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		if inward.dot(eye - hit.position) < 0:
			inward = -inward
	if inward == Vector3.ZERO:
		return floor_pos

	if faces != null:
		var mid: Vector3 = _checked_center(space, faces, floor_pos, inward)
		if mid.is_finite():
			return mid

	var near_edge := 0.0
	var far_edge := 0.0
	for side in [-1.0, 1.0]:
		var previous := floor_pos
		for i in range(1, 50):
			var probe: Vector3 = floor_pos + inward * (side * i * 0.2)
			probe.y = previous.y
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.25, probe - Vector3.UP * 0.65))
			var distance := i * 0.2 - 0.1
			if side < 0 and (distance >= nearest or hit.is_empty() or hit.normal.y < 0.83 or absf(hit.position.y - previous.y) > 0.12):
				near_edge = distance
				break
			if hit.is_empty() or hit.position.y < previous.y - 0.5:
				far_edge = distance
				break
			if hit.normal.y < 0.75 or absf(hit.position.y - previous.y) > 0.15:
				return floor_pos
			previous = hit.position
	var width := near_edge + far_edge
	var shift := (far_edge - near_edge) * 0.5
	if width < 1.4 or width > 10 or shift < 0.2:
		return floor_pos
	var mid := floor_pos + inward * shift
	var support := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP, mid - Vector3.UP))
	if support.is_empty() or support.normal.y < 0.83:
		return floor_pos
	var headroom: Vector3 = support.position + Vector3.UP * 0.65
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, headroom)).is_empty():
		return floor_pos
	return support.position


static func _checked_center(space: PhysicsDirectSpaceState3D, faces, foot: Vector3, across: Vector3) -> Vector3:
	var mid: Vector3 = faces.ramp_center(foot, across)
	if not mid.is_finite() or mid == foot:
		return mid
	var up := Vector3.UP * 0.55
	var support := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + up, mid - up))
	if not support.is_empty() and support.normal.y > 0.8:
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + up, support.position + up))
		if wall.is_empty():
			return support.position
	return Vector3.INF


static func _supply_center(space: PhysicsDirectSpaceState3D, ground: Dictionary) -> Vector3:
	var foot: Vector3 = ground.position
	if not ground.collider.has_meta("oasis_faces"):
		return _ledge_center(space, foot)
	var faces = ground.collider.get_meta("oasis_faces")
	if ground.normal.y >= 0.8:
		var mid := _checked_center(space, faces, foot, ground.normal.cross(Vector3.UP))
		if mid.is_finite():
			return mid
	# Level landings have no grade. Use the nearby wall as the cross direction.
	return _ledge_center(space, foot, faces)


static func generate(map: Node3D, original: Dictionary = {}) -> Array:
	var mesh: ArrayMesh = map.get_node("MapMesh").mesh
	var center: Vector3 = map.get_meta("plunge_center", mesh.get_aabb().get_center())
	var space := map.get_world_3d().direct_space_state
	var seeds: Array[Vector3] = []
	var reserved: Array[Vector3] = []
	var entries := []
	var imported := {}
	for row in original.get("items", []):
		var pos := Vector3(row[1][0], row[1][1], row[1][2])
		reserved.append(pos)
		if row[0] not in ["power","energy","rail","detonator","thermal","rifle","bryar","crossbow","health","bacta","shield","fullshield"]:
			continue # Keep original repeater positions clear.
		var clearance := 0.39 if row[0] == "bacta" else 0.31
		if row[2] != null:
			pos.y = row[2] + clearance
		else:
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.18, pos + Vector3.DOWN * 1.5))
			if not ground.is_empty() and ground.normal.y > 0.7:
				var foot: Vector3 = ground.position
				var adjusted := _supply_center(space, ground)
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
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(seed + Vector3.UP * 1.1, seed + Vector3.DOWN * 2.2))
		if hit.is_empty() or hit.normal.y < 0.92:
			continue
		var point: Vector3 = hit.position
		if reserved.any(func(p: Vector3): return p.distance_squared_to(point) < 6.25):
			continue
		if water.any(func(pool): return pool.get_meta("surface_y") > point.y and pool.contains_surface(Vector2(point.x, point.z))):
			continue
		clear.transform.origin = point + Vector3.UP * 1.05
		if not space.intersect_shape(clear, 1).is_empty():
			continue
		var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.UP * 8))
		sites.append({"ground": hit, "pos": point, "covered": not roof.is_empty(), "metal": metal.has(seed)})
		reserved.append(point)
		if sites.size() >= 160:
			break
	# Alternate supplies and debris so even small layouts get a mix.
	for kind in ["rock","health","cargo","energy","scrap","shield","rock","switch","rifle","cargo","power","crossbow","bacta","scrap","detonator","rail","thermal","rock","bryar","energy","cargo","shield","rock","health","scrap","energy","rock","power","cargo","energy","rock","scrap"]:
		if imported.has(kind):
			continue
		if sites.is_empty():
			break
		var best := 0
		var score := -INF
		for i in sites.size():
			var site: Dictionary = sites[i]
			var value := 0.0
			if kind == "rock":
				value = -center.distance_to(site.pos)
			elif kind in ["scrap", "switch"]:
				value = 1000 if site.covered else 0
			elif kind == "cargo":
				value = 1000 if site.metal else 0
			var nearest := 15.0
			for entry in entries:
				nearest = minf(nearest, entry[1].distance_to(site.pos))
			value += nearest * (0.2 if kind == "rock" else 1.0)
			if value > score:
				score = value
				best = i
		var chosen: Dictionary = sites.pop_at(best)
		var floor_pos: Vector3 = chosen.pos
		if kind not in ["rock","cargo","scrap","switch"]:
			var shifted := _supply_center(space, chosen.ground)
			if not entries.any(func(entry): return entry[1].distance_squared_to(shifted) < 1.0):
				floor_pos = shifted
		var height := 0.32 if kind in ["rock","cargo","scrap"] else (0.72 if kind == "switch" else 0.48)
		entries.append([kind, floor_pos + Vector3.UP * height])
	for i in 6:
		entries.append(["pack", Vector3.ZERO, true])
	return entries
