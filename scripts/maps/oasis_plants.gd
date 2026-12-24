extends RefCounted

const PALM := preload("res://datepalm.glb")
const FERN := preload("res://Meshy_AI_Azure_Fernblossom_20261222_texture.glb")
const LANTERN := preload("res://lanternfruittree.glb")
const CACTUS := preload("res://cactusplant.glb")
const PlantSway := preload("res://scripts/maps/oasis_plant_sway.gd")


# Run once per peer after the supply layout arrives. Only decorate the dry side
# of real water edges, including concave banks inside the pool's bounding box.
static func dress(map: Node3D, entries: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22042
	var planted: Array[Vector3] = []
	var palms: int = 0
	var lanterns: int = 0
	var cacti: int = 0
	var sway := PlantSway.new()
	sway.name = "OasisPlantSway"
	map.add_child(sway)

	var space := map.get_world_3d().direct_space_state
	for pool in map.get_children():
		if not pool.has_meta("lower_bank"):
			continue
		var bounds: Rect2 = pool.get_meta("lower_bank")
		var level: float = pool.get_meta("surface_y")
		var samples := clampi(ceili(bounds.get_area() * 0.9), 80, 720)
		for i in samples:
			if planted.size() >= 48:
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

			var kind: String = "fern"
			if palms < 6 and planted.size() >= 5 * palms and i % 3 != 2:
				kind = "palm"
			elif lanterns < 5 and planted.size() >= 4 * lanterns + 2 and i % 3 == 2:
				kind = "lantern"
			elif cacti < 10 and i % 4 == 1:
				kind = "cactus"

			var is_tree: bool = (kind == "palm" or kind == "lantern")
			var bank_push: float = 1.45 if is_tree else (0.95 if kind == "cactus" else 0.52)
			var site := dry + outward * bank_push
			if pool.contains_surface(site):
				continue
			var base := Vector3(site.x, level, site.y)
			var ray := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 1.6, base - Vector3.UP * 0.16)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty() or Vector3(hit["normal"]).y < 0.87 or not (hit["collider"] is StaticBody3D):
				continue
			var point: Vector3 = hit["position"]
			var min_dist_sq: float = 20.0 if is_tree else (2.8 if kind == "cactus" else 1.3)
			if planted.any(func(p: Vector3): return p.distance_squared_to(point) < min_dist_sq):
				continue
			if entries.any(func(e): return e[0] != "pack" and point.distance_squared_to(Vector3(e[1])) < 4.0):
				continue

			var height: float = 0.7
			var scene: PackedScene = FERN
			var prefix: String = "AzureFern"
			var model_h: float = 0.12
			var root_offset := Vector3(-0.004, 0.0, 0.038)
			var sink: float = 0.035
			var sway_amp: float = 0.032
			var sway_speed: float = 1.65

			match kind:
				"palm":
					height = rng.randf_range(6.6, 9.4)
					scene = PALM
					prefix = "DatePalm"
					model_h = 0.20
					root_offset = Vector3(-0.026, -0.1, 0.028)
					sink = 0.12
					sway_amp = 0.022
					sway_speed = 1.05
				"lantern":
					height = rng.randf_range(5.4, 7.6)
					scene = LANTERN
					prefix = "LanternFruitTree"
					model_h = 0.20
					root_offset = Vector3(0.0, -0.1, 0.0)
					sink = 0.12
					sway_amp = 0.020
					sway_speed = 1.15
				"cactus":
					height = rng.randf_range(1.15, 1.85)
					scene = CACTUS
					prefix = "OasisCactus"
					model_h = 0.12
					root_offset = Vector3(0.0, -0.06, 0.0)
					sink = 0.05
					sway_amp = 0.008
					sway_speed = 0.95
				_:
					height = rng.randf_range(0.46, 0.88)

			var overhead := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.08, point + Vector3.UP * height)
			if not space.intersect_ray(overhead).is_empty():
				if is_tree:
					# Under a medium overhang, allow a slightly shorter tree if it still fits cleanly.
					var alt_h: float = height * 0.65
					if not space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.08, point + Vector3.UP * alt_h)).is_empty():
						continue
					height = alt_h
				else:
					continue

			var plant := scene.instantiate() as Node3D
			plant.name = prefix + str(planted.size())
			plant.scale = Vector3.ONE * (height / model_h)
			plant.rotation.y = rng.randf_range(0.0, TAU)
			map.add_child(plant)
			var root_pos: Vector3 = point - Vector3.UP * sink
			plant.global_position = root_pos - plant.global_basis * root_offset
			sway.register(plant, root_pos, root_offset, sway_amp, sway_speed)
			planted.append(point)
			if kind == "palm":
				palms += 1
			elif kind == "lantern":
				lanterns += 1
			elif kind == "cactus":
				cacti += 1
