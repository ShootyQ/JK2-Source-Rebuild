extends RefCounted

const PALM := preload("res://datepalm.glb")
const FERN := preload("res://Meshy_AI_Azure_Fernblossom_20261222_texture.glb")


# Run once per peer after the supply layout arrives. Only decorate the dry side
# of real water edges, including concave banks inside the pool's bounding box.
static func dress(map: Node3D, entries: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22042
	var planted: Array[Vector3] = []
	var palms := 0
	var space := map.get_world_3d().direct_space_state
	for pool in map.get_children():
		if not pool.has_meta("lower_bank"):
			continue
		var bounds: Rect2 = pool.get_meta("lower_bank")
		var level: float = pool.get_meta("surface_y")
		var samples := clampi(ceili(bounds.get_area() * 0.8), 60, 600)
		for i in samples:
			if planted.size() >= 32:
				return
			var edge := bounds.position + bounds.size * Vector2(rng.randf(), rng.randf())
			if not pool.contains_surface(edge):
				continue
			var outward := Vector2.RIGHT.rotated(rng.randf() * TAU)
			var dry := edge + outward * 2.6
			if pool.contains_surface(dry):
				continue
			for step in 5:
				var mid := (edge + dry) * 0.5
				if pool.contains_surface(mid):
					edge = mid
				else:
					dry = mid
			var tree := palms < 6 and planted.size() >= 5 * palms and i % 3 != 2
			var site := dry + outward * (1.25 if tree else 0.52)
			if pool.contains_surface(site):
				continue
			var base := Vector3(site.x, level, site.y)
			var ray := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 1.6, base - Vector3.UP * 0.16)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.87 or not hit.collider is StaticBody3D:
				continue
			var point: Vector3 = hit.position
			if planted.any(func(p): return p.distance_squared_to(point) < (20.0 if tree else 1.3)):
				continue
			if entries.any(func(e): return e[0] != "pack" and point.distance_squared_to(e[1]) < 4.0):
				continue
			var height := rng.randf_range(3.3, 4.8) if tree else rng.randf_range(0.46, 0.88)
			var overhead := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.08, point + Vector3.UP * height)
			if not space.intersect_ray(overhead).is_empty():
				continue
			var plant := (PALM if tree else FERN).instantiate() as Node3D
			plant.name = ("DatePalm" if tree else "AzureFern") + str(planted.size())
			# Palm export is centered, fern export is grounded.
			plant.scale = Vector3.ONE * height / (0.20 if tree else 0.12)
			plant.rotation.y = rng.randf_range(0, TAU)
			map.add_child(plant)
			# Both trunks sit off-center in their GLBs. Anchor the base after rotation.
			var root_offset := Vector3(-0.026, -0.1, 0.028) if tree else Vector3(-0.004, 0, 0.038)
			plant.global_position = point - plant.global_basis * root_offset - Vector3.UP * (0.12 if tree else 0.035)
			planted.append(point)
			if tree:
				palms += 1
