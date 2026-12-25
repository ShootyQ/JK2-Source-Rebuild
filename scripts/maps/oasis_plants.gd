extends RefCounted

const PALM := preload("res://datepalm.glb")
const FERN := preload("res://Meshy_AI_Azure_Fernblossom_20261222_texture.glb")
const LANTERN := preload("res://lanternfruittree.glb")
const CACTUS := preload("res://cactusplant.glb")
const PlantSway := preload("res://scripts/maps/oasis_plant_sway.gd")
const OasisEnv := preload("res://scripts/maps/oasis_environment.gd")


# Run once per peer after the supply layout arrives. Only decorate the dry side
# of real water edges, including concave banks inside the pool's bounding box.
static func dress(map: Node3D, entries: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22042
	var planted: Array[Vector3] = []
	var tree_spots: Array[Vector3] = []
	var lower_pools: Array = []
	var lower_level: float = 1e9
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
		lower_pools.append(pool)
		var level: float = float(pool.get_meta("surface_y"))
		lower_level = minf(lower_level, level)
		var bounds: Rect2 = pool.get_meta("lower_bank")
		var samples := clampi(ceili(bounds.get_area() * 0.9), 80, 720)
		for i in samples:
			if planted.size() >= 48:
				break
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
			var ray := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 2.4, base - Vector3.UP * 0.16)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty() or Vector3(hit["normal"]).y < 0.78 or not (hit["collider"] is StaticBody3D):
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
			if is_tree:
				tree_spots.append(point)
			if kind == "palm":
				palms += 1
			elif kind == "lantern":
				lanterns += 1
			elif kind == "cactus":
				cacti += 1

	if not lower_pools.is_empty() and lower_level < 1e8:
		_scatter_low_grass(map, space, lower_pools, lower_level, tree_spots)


# Scatter low green meadow grass across the rolling bottom oasis basin (away from the water edge).
static func _scatter_low_grass(
	map: Node3D,
	space: PhysicsDirectSpaceState3D,
	lower_pools: Array,
	lower_level: float,
	tree_spots: Array[Vector3]
) -> void:
	var area: Rect2 = lower_pools[0].get_meta("lower_bank")
	for k in range(1, lower_pools.size()):
		var b: Rect2 = lower_pools[k].get_meta("lower_bank")
		area = area.merge(b)
	area = area.grow(13.5)

	var rng := RandomNumberGenerator.new()
	rng.seed = 90731
	var transforms: Array[Transform3D] = []
	var max_tufts: int = 440
	var attempts: int = 1600

	for _i in range(attempts):
		if transforms.size() >= max_tufts:
			break
		var sx: float = rng.randf_range(area.position.x, area.end.x)
		var sz: float = rng.randf_range(area.position.y, area.end.y)
		var xz := Vector2(sx, sz)

		# Keep water & the immediate 0.9m sandy beach strip clear of meadow grass
		var too_wet: bool = false
		for pool in lower_pools:
			if pool.contains_surface(xz):
				too_wet = true
				break
			for probe_off in [Vector2(0.85, 0.0), Vector2(-0.85, 0.0), Vector2(0.0, 0.85), Vector2(0.0, -0.85)]:
				if pool.contains_surface(xz + probe_off):
					too_wet = true
					break
			if too_wet:
				break
		if too_wet:
			continue

		# Organic clumping: denser lush green meadows & around trees, natural sandy clearings between patches
		var patch: float = sin(sx * 0.29 + cos(sz * 0.23) * 1.2) * 0.5 + 0.5
		var near_tree: bool = false
		for tp in tree_spots:
			if (tp.x - sx) * (tp.x - sx) + (tp.z - sz) * (tp.z - sz) < 11.0:
				near_tree = true
				break
		if not near_tree and patch < 0.30 and rng.randf() < 0.78:
			continue

		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(sx, lower_level + 2.8, sz),
			Vector3(sx, lower_level - 0.15, sz)
		)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var hn: Vector3 = hit["normal"]
		if hn.y < 0.72 or not (hit["collider"] is StaticBody3D):
			continue
		var hp: Vector3 = hit["position"]
		# Stay strictly on the bottom oasis basin & its rolling 0.9m hills (never climb canyon ledges!)
		if hp.y < lower_level + 0.08 or hp.y > lower_level + 2.15:
			continue

		# Gentle slope-aligned basis so tufts sit flush on the rolling hills
		var up_dir: Vector3 = Vector3.UP.lerp(hn, 0.55).normalized()
		var fwd: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		var right: Vector3 = up_dir.cross(fwd).normalized()
		if right.length_squared() < 0.001:
			right = Vector3.RIGHT
		fwd = right.cross(up_dir).normalized()
		var basis := Basis(right, up_dir, fwd)
		var sc_xz: float = rng.randf_range(0.75, 1.35)
		var sc_y: float = rng.randf_range(0.70, 1.18)
		transforms.append(Transform3D(basis.scaled_local(Vector3(sc_xz, sc_y, sc_xz)), hp - up_dir * 0.018))

	if transforms.is_empty():
		return

	var grass_mesh := OasisEnv._make_low_grass_mesh()
	var grass_mat: Material
	var foliage_shader: Shader = load("res://shaders/oasis_foliage.gdshader")
	if foliage_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = foliage_shader
		sm.set_shader_parameter("root_color", Color(0.11, 0.25, 0.09))
		sm.set_shader_parameter("tip_color", Color(0.32, 0.56, 0.19))
		sm.set_shader_parameter("sway_speed", 1.45)
		sm.set_shader_parameter("sway_amount", 0.055)
		grass_mat = sm
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.22, 0.42, 0.14)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		grass_mat = m

	var grass_root := Node3D.new()
	grass_root.name = "OasisLowGrass"
	map.add_child(grass_root)
	OasisEnv._scatter(grass_root, "LowGrass", grass_mesh, grass_mat, transforms)
	for child in grass_root.get_children():
		if child is MultiMeshInstance3D:
			var mmi := child as MultiMeshInstance3D
			mmi.visibility_range_end = 36.0
			mmi.visibility_range_end_margin = 4.0
