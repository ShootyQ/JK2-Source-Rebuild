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


# Only move wall-side supplies on a narrow ledge with a real drop opposite.
# The nearest wall normal follows bends without assuming a fixed canyon center.
static func _ledge_center(space: PhysicsDirectSpaceState3D, floor_pos: Vector3) -> Vector3:
	var eye := floor_pos + Vector3.UP * 0.48
	var wall := {}
	var nearest := 1.45
	for i in 8:
		var end := eye + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4) * nearest
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end))
		if hit.is_empty() or absf(hit.normal.y) > 0.35 or not hit.collider is StaticBody3D:
			continue
		wall = hit
		nearest = eye.distance_to(hit.position)
	if wall.is_empty():
		return floor_pos
	var inward: Vector3 = wall.normal
	inward.y = 0
	inward = inward.normalized()
	var gap: float = (eye - wall.position).dot(inward)
	if gap < 0:
		return floor_pos
	# Walk across the shelf. A second wall or a step up is not a drop.
	var limit := eye + inward * 6.5
	var obstruction := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, limit))
	if not obstruction.is_empty():
		# Ignore distant walls across the void, but never cross one on the shelf.
		limit = obstruction.position
	for i in range(1, 27):
		var distance := i * 0.25
		if distance >= eye.distance_to(limit):
			break
		var probe := floor_pos + inward * distance
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.4, probe - Vector3.UP * 0.9))
		if not floor_hit.is_empty():
			if floor_hit.normal.y < 0.7 or absf(floor_hit.position.y - floor_pos.y) > 0.36:
				break
			continue
		var width := gap + distance - 0.125
		var shift := width * 0.5 - gap
		if width < 1.4 or width > 6.5 or shift < 0.24:
			break
		var mid := floor_pos + inward * shift
		var support := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 0.4, mid - Vector3.UP * 0.4))
		if not support.is_empty() and support.normal.y > 0.7:
			return support.position
		break
	return floor_pos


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
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.18, pos + Vector3.DOWN * 0.85))
			if not ground.is_empty() and ground.normal.y > 0.7:
				var foot: Vector3 = ground.position
				var adjusted := _ledge_center(space, foot)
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
		sites.append({"pos": point, "covered": not roof.is_empty(), "metal": metal.has(seed)})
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
		var floor_pos: Vector3 = sites.pop_at(best).pos
		if kind not in ["rock","cargo","scrap","switch"]:
			var shifted := _ledge_center(space, floor_pos)
			if not entries.any(func(entry): return entry[1].distance_squared_to(shifted) < 1.0):
				floor_pos = shifted
		var height := 0.32 if kind in ["rock","cargo","scrap"] else (0.72 if kind == "switch" else 0.48)
		entries.append([kind, floor_pos + Vector3.UP * height])
	for i in 6:
		entries.append(["pack", Vector3.ZERO, true])
	return entries
