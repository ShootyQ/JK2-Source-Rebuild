extends Node3D

const OasisEnv := preload("res://scripts/maps/oasis_environment.gd")
const StarWarsLights := preload("res://scripts/maps/star_wars_lights.gd")
const OasisVistaFeatures := preload("res://scripts/maps/oasis_vista_features.gd")

# Loads any converted JK: DF2 .OBJ directly via FileAccess -> ArrayMesh (zero Godot .import issues!),
# splits solid geometry from water geometry, generates 1:1 Trimesh collision for solids,
# spawns swimmable Area3D water volumes, applies crisp PBR materials & Star Wars wall sconces.

# Fixed-size shader inputs shared by swimmers on this map, newest first.
const MAX_WAVES := 24
var _water_material: ShaderMaterial
var _wave_points := PackedVector4Array()
var _wave_motion := PackedVector4Array()
var _wave_count := 0
var _waves_changed := false

const DAY_EXPOSURE := 0.88
const DAY_EXPOSURE_ACES := 0.94
const DAY_HAZE := 0.0008
var _atmosphere: Environment
var _sun_light: DirectionalLight3D
var _bounce_light: DirectionalLight3D
var _cover_timer := 0.0
var _cover_target := 0.0
var _cover := 0.0

@onready var map_mesh: MeshInstance3D = $MapMesh


func _ready() -> void:
	if map_mesh == null:
		return

	var obj_path := "res://assets/models/maps/%s.obj" % name
	var parsed: Dictionary = _load_obj_split(obj_path)
	var solid_mesh: ArrayMesh = parsed.get("solid_mesh", null)
	var water_mesh: ArrayMesh = parsed.get("water_mesh", null)
	var water_tris: Array = parsed.get("water_tris", [])
	var light_pts: Array = parsed.get("light_pts", [])
	var wall_spots: Array = parsed.get("wall_spots", [])

	if solid_mesh == null or solid_mesh.get_surface_count() == 0:
		push_warning("Could not load JK map mesh from %s" % obj_path)
		return

	map_mesh.mesh = solid_mesh
	map_mesh.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	var map_aabb: AABB = solid_mesh.get_aabb()
	print("Loaded JK map '%s': %d solid surfaces, AABB=%s" % [name, solid_mesh.get_surface_count(), str(map_aabb)])

	# 1. Exact 1:1 Trimesh collision on SOLID geometry only (water is pass-through & swimmable!)
	var faces := preload("res://scripts/maps/oasis_faces.gd").new(solid_mesh, map_mesh.global_transform)
	map_mesh.create_trimesh_collision()
	for child in map_mesh.get_children():
		if child is StaticBody3D:
			child.set_meta("oasis_faces", faces)
			child.add_to_group("oasis_terrain")
			for sub in child.get_children():
				if sub is CollisionShape3D and sub.shape is ConcavePolygonShape3D:
					sub.shape.backface_collision = true

	# Find main oasis pool surface Y so wet rock & moss hug the exact waterline!
	var main_water_y: float = -999.0
	for wt in water_tris:
		var wy: float = wt["y"]
		if main_water_y < -900.0 or wy < main_water_y:
			main_water_y = wy

	# 2. Apply curated Classic Desert Oasis multi-texture PBR & Stratified Mountain Rock materials
	var rock_shader: Shader = load("res://shaders/canyon_rock.gdshader")
	var mat_cliff_a := _make_canyon_rock(
		rock_shader,
		"res://assets/materials/oasis/canyon_cliff_albedo.jpg",
		"res://assets/materials/oasis/canyon_cliff_normal.png",
		"res://assets/materials/oasis/ochre_sandstone_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		Color(0.86, 0.62, 0.42), Color(0.42, 0.24, 0.16), Color(0.90, 0.74, 0.54),
		0.12, 0.26, 0.50, 0.68, 0.68, main_water_y
	)
	var mat_cliff_b := _make_canyon_rock(
		rock_shader,
		"res://assets/materials/oasis/ochre_sandstone_albedo.jpg",
		"res://assets/materials/oasis/ochre_sandstone_normal.png",
		"res://assets/materials/oasis/canyon_cliff_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		Color(0.82, 0.52, 0.34), Color(0.38, 0.18, 0.12), Color(0.88, 0.68, 0.48),
		0.11, 0.22, 0.56, 0.58, 0.70, main_water_y
	)
	var mat_cliff_c := _make_canyon_rock(
		rock_shader,
		"res://assets/materials/oasis/ochre_sandstone_albedo.jpg",
		"res://assets/materials/oasis/ochre_sandstone_normal.png",
		"res://assets/materials/oasis/canyon_cliff_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		Color(0.72, 0.48, 0.32), Color(0.30, 0.17, 0.12), Color(0.84, 0.64, 0.44),
		0.11, 0.34, 0.62, 0.52, 0.68, main_water_y
	)
	var mat_floor_rock := _make_canyon_rock(
		rock_shader,
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_normal.png",
		"res://assets/materials/oasis/ochre_sandstone_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		Color(0.88, 0.76, 0.58), Color(0.56, 0.44, 0.30), Color(0.92, 0.82, 0.64),
		0.15, 0.16, 0.24, 0.88, 0.45, main_water_y
	)
	var grain := _stone_variant("sandstone", load("res://assets/materials/oasis/canyon_sand_albedo.jpg"))
	# Imported ledge tops can share a material with their vertical cliff faces.
	for stone in [mat_floor_rock, mat_cliff_a, mat_cliff_b, mat_cliff_c]:
		if stone is ShaderMaterial:
			var family := "sand" if stone == mat_floor_rock else "cliff"
			var alternate := _stone_variant(family, stone.get_shader_parameter("alt_albedo"))
			stone.set_shader_parameter("alt_albedo", alternate)
			stone.set_shader_parameter("slab_grain", grain)
			stone.set_shader_parameter("paved_ledges", true)
			stone.set_shader_parameter("eroded_cliff", stone != mat_floor_rock)

	var mat_temple := _make_canyon_rock(
		rock_shader,
		"res://assets/materials/oasis/temple_stone_albedo.jpg",
		"res://assets/materials/oasis/temple_stone_normal.png",
		"res://assets/materials/oasis/ochre_sandstone_albedo.jpg",
		"res://assets/materials/oasis/canyon_sand_albedo.jpg",
		Color(0.74, 0.64, 0.50), Color(0.36, 0.28, 0.20), Color(0.84, 0.74, 0.58),
		0.19, 0.40, 0.26, 0.28, 0.62, main_water_y
	)
	var mat_metal := _industrial("ind_metal", Color(0.82, 0.85, 0.90), 0.46, 0.28, 0.58, 0.32)
	var mat_rust := _industrial("ind_metal", Color(0.81, 0.64, 0.52), 0.38, 0.26, 0.72, 0.88)
	var mat_trim := _industrial("ind_ceiling", Color(0.76, 0.74, 0.71), 0.44, 0.28, 0.58, 0.26)
	var mat_grate := _industrial("catwalk_grate", Color(0.82, 0.85, 0.91), 0.58, 0.36, 0.80, 0.43)
	var mat_door := _industrial("blast_door", Color(0.84, 0.86, 0.90), 0.72, 0.32, 0.75, 0.18)
	var mat_light_cyan := _make_emissive(Color(0.32, 0.44, 0.52), Color(0.16, 0.46, 0.60), 0.42)
	var mat_light_amber := _make_emissive(Color(0.68, 0.52, 0.34), Color(0.95, 0.62, 0.24), 0.85)
	var mat_light_white := _make_emissive(Color(0.62, 0.68, 0.74), Color(0.68, 0.80, 0.90), 0.70)

	var surf_count: int = solid_mesh.get_surface_count()
	for i in range(surf_count):
		var mname: String = solid_mesh.surface_get_name(i).to_lower()
		if mname.contains("light1"):
			map_mesh.set_surface_override_material(i, mat_light_cyan)
		elif mname.contains("light2"):
			map_mesh.set_surface_override_material(i, mat_light_amber)
		elif _has_any(mname, ["light", "lght", "lamp", "glow"]):
			map_mesh.set_surface_override_material(i, mat_light_white)
		elif _has_any(mname, ["fgril", "grt", "cat", "bridg", "grate"]):
			map_mesh.set_surface_override_material(i, mat_grate)
		elif _has_any(mname, ["dor", "door", "btn", "sw_"]):
			map_mesh.set_surface_override_material(i, mat_door)
		elif _has_any(mname, ["rust", "wrust"]):
			map_mesh.set_surface_override_material(i, mat_rust)
		elif _has_any(mname, ["fdeck", "fstud", "met", "mach", "haz", "pipe"]):
			map_mesh.set_surface_override_material(i, mat_metal)
		elif _has_any(mname, ["base4", "t_8", "tclin", "trim", "ceil", "cyl"]):
			map_mesh.set_surface_override_material(i, mat_trim)
		elif _has_any(mname, ["glyf", "templ", "rune"]):
			map_mesh.set_surface_override_material(i, mat_temple)
		elif _has_any(mname, ["frock", "sand", "flr", "floor", "gnd"]):
			map_mesh.set_surface_override_material(i, mat_floor_rock)
		elif mname.contains("clif2b"):
			map_mesh.set_surface_override_material(i, mat_cliff_b)
		elif mname.contains("clif2c"):
			map_mesh.set_surface_override_material(i, mat_cliff_c)
		else:
			map_mesh.set_surface_override_material(i, mat_cliff_a)

	# 3. Create animated transparent WaterMesh + exact per-island swimmable Area3D WaterVolumes!
	if water_mesh != null and water_mesh.get_surface_count() > 0:
		var water_inst := MeshInstance3D.new()
		water_inst.name = "WaterMesh"
		water_inst.mesh = water_mesh
		water_inst.layers = 2
		water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		add_to_group("force_water")
		_water_material = ShaderMaterial.new()
		_water_material.shader = load("res://shaders/flowing_water.gdshader")
		for wi in range(water_mesh.get_surface_count()):
			water_inst.set_surface_override_material(wi, _water_material)
		add_child(water_inst)

	# 4. Build 360-degree Classic Desert Oasis mountain vista, palms, cliff outcroppings,
	#    ridge comms tower & cruising Star Wars ships!
	var vista_feat: Node3D = null
	if rock_shader != null:
		OasisEnv.build(self, map_aabb, main_water_y, rock_shader)
		OasisEnv.dress_cliff_walls(self, wall_spots, main_water_y, rock_shader)
		vista_feat = OasisVistaFeatures.new()
		add_child(vista_feat)
		vista_feat.setup(map_aabb, wall_spots, main_water_y, rock_shader)

	# 3b. Spawn water volumes + shoreline + natural cliffside waterfall behind the lower oasis pool!
	if water_mesh != null and water_mesh.get_surface_count() > 0 and not water_tris.is_empty():
		var rim_y: float = map_aabb.position.y + map_aabb.size.y
		_spawn_water_volumes(water_tris, map_aabb, rock_shader, main_water_y, vista_feat, rim_y, faces)

	# Visual detail stays separate from collision and the gameplay face index.
	preload("res://scripts/maps/oasis_debris.gd").new().build(map_mesh, main_water_y)

	# Visual detail stays separate from collision and the gameplay face index.
	preload("res://scripts/maps/oasis_debris.gd").new().build(map_mesh, main_water_y)

	# 5. Mount Star Wars outpost wall sconces along shaded canyon/corridor walls!
	_spawn_mood_lights(light_pts, wall_spots)

	# 6. Polish sky & fog for Classic Desert Oasis (deep cobalt zenith + warm golden horizon)
	_polish_atmosphere()
	if name.to_lower().contains("oasis") or name.to_lower() == "m10":
		var interactions := preload("res://scripts/maps/oasis_interactions.gd").new()
		interactions.name = "OasisInteractions"
		add_child(interactions)
		interactions.populate(self)


# A padded physics box can cover hundreds of triangles and dry gaps. Index
# footprints once, keeping the exact polygon test for shoreline and seam points.
class PoolArea extends Area3D:
	var _cells := {}
	var _origin: Vector2
	var _cell_size: Vector2

	func index_surface(tris: Array, minimum: Vector2, maximum: Vector2) -> void:
		_origin = minimum
		# Limit the grid even when a few triangles span a whole room.
		var divisions := clampi(ceili(sqrt(tris.size() / 6.0)), 1, 16)
		_cell_size = ((maximum - minimum) / divisions).max(Vector2.ONE)
		for tri in tris:
			var first := _cell(tri["min_xz"])
			var last := _cell(tri["max_xz"])
			for x in range(first.x, last.x + 1):
				for z in range(first.y, last.y + 1):
					var key := Vector2i(x, z)
					if not _cells.has(key):
						_cells[key] = []
					_cells[key].append(tri["footprint"])

	func _cell(point: Vector2) -> Vector2i:
		return Vector2i(((point - _origin) / _cell_size).floor())

	func contains_surface(point: Vector2) -> bool:
		var candidates: Array = _cells.get(_cell(point), [])
		for footprint in candidates:
			if Geometry2D.is_point_in_polygon(point, footprint):
				return true
		return false


func _spawn_water_volumes(
	water_tris: Array,
	map_aabb: AABB,
	rock_shader: Shader,
	main_water_y: float,
	vista_feat: Node3D,
	rim_y: float,
	faces = null
) -> void:
	var map_bottom_y: float = map_aabb.position.y
	# Cluster horizontal water triangles into separate pools by matching Y level & touching XZ bounds
	var clusters: Array = []
	for wt in water_tris:
		var wy: float = wt["y"]
		var wmin: Vector2 = wt["min_xz"]
		var wmax: Vector2 = wt["max_xz"]
		var merged := false
		for c in clusters:
			if absf(c["y"] - wy) <= 0.45:
				var pad := 1.5
				var overlaps_x: bool = (wmin.x <= c["max_xz"].x + pad) and (wmax.x >= c["min_xz"].x - pad)
				var overlaps_z: bool = (wmin.y <= c["max_xz"].y + pad) and (wmax.y >= c["min_xz"].y - pad)
				if overlaps_x and overlaps_z:
					c["min_xz"] = Vector2(minf(c["min_xz"].x, wmin.x), minf(c["min_xz"].y, wmin.y))
					c["max_xz"] = Vector2(maxf(c["max_xz"].x, wmax.x), maxf(c["max_xz"].y, wmax.y))
					c["y"] = (c["y"] * c["count"] + wy) / float(c["count"] + 1)
					c["count"] += 1
					(c["tris"] as Array).append(wt)
					merged = true
					break
		if not merged:
			clusters.append({
				"y": wy,
				"min_xz": wmin,
				"max_xz": wmax,
				"count": 1,
				"tris": [wt],
			})

	# Second pass: merge any clusters at the same Y whose expanded bounds now touch
	var changed := true
	while changed:
		changed = false
		var i := 0
		while i < clusters.size():
			var j := i + 1
			while j < clusters.size():
				var a: Dictionary = clusters[i]
				var b: Dictionary = clusters[j]
				if absf(a["y"] - b["y"]) <= 0.45:
					var pad := 1.5
					var ox: bool = (b["min_xz"].x <= a["max_xz"].x + pad) and (b["max_xz"].x >= a["min_xz"].x - pad)
					var oz: bool = (b["min_xz"].y <= a["max_xz"].y + pad) and (b["max_xz"].y >= a["min_xz"].y - pad)
					if ox and oz:
						a["min_xz"] = Vector2(minf(a["min_xz"].x, b["min_xz"].x), minf(a["min_xz"].y, b["min_xz"].y))
						a["max_xz"] = Vector2(maxf(a["max_xz"].x, b["max_xz"].x), maxf(a["max_xz"].y, b["max_xz"].y))
						a["count"] += b["count"]
						(a["tris"] as Array).append_array(b["tris"] as Array)
						clusters.remove_at(j)
						changed = true
						continue
				j += 1
			i += 1

	for idx in range(clusters.size()):
		var c: Dictionary = clusters[idx]
		var surface_y: float = c["y"]
		var min_xz: Vector2 = c["min_xz"]
		var max_xz: Vector2 = c["max_xz"]
		var size_x: float = maxf(1.0, max_xz.x - min_xz.x)
		var size_z: float = maxf(1.0, max_xz.y - min_xz.y)
		var cx: float = (min_xz.x + max_xz.x) * 0.5
		var cz: float = (min_xz.y + max_xz.y) * 0.5

		# A shelf under a triangle centroid says nothing about the deep end.
		# Keep the full column and use the same lower bound as flooded tunnels.
		var cluster_tris: Array = c["tris"]
		var bottom_y := map_bottom_y - 4.0
		var height: float = maxf(2.0, surface_y - bottom_y)

		var area := PoolArea.new()
		area.name = "WaterVolume_%d" % idx
		area.monitoring = true
		area.monitorable = true
		area.set_meta("is_water", true)
		area.set_meta("surface_y", surface_y)

		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size_x + 1.0, height, size_z + 1.0)
		shape_node.shape = box
		area.add_child(shape_node)
		area.position = Vector3(cx, bottom_y + height * 0.5, cz)

		area.add_to_group("force_pool")
		area.index_surface(cluster_tris, min_xz, max_xz)
		if surface_y <= main_water_y + 0.45:
			area.set_meta("lower_bank", Rect2(min_xz, max_xz - min_xz))
		if surface_y > main_water_y + 0.45:
			area.set_meta("raised_pool", true)
		_register_water_area(area)
		if rock_shader != null and size_x >= 1.2 and size_z >= 1.2 and surface_y <= main_water_y + 1.5:
			OasisEnv.dress_shoreline(self, min_xz, max_xz, surface_y, rock_shader, faces, cluster_tris, _water_material)
			if vista_feat != null and not has_meta("waterfall_spawned"):
				set_meta("waterfall_spawned", true)
				# A concave pool's bounding-box center can be on dry land.
				var center := Vector3(cx, surface_y, cz)
				var outlet := center
				var best_distance := INF
				for water in water_tris:
					if absf(water["y"] - surface_y) > 0.45:
						continue
					var point: Vector3 = water["centroid"]
					if not Rect2(min_xz, max_xz - min_xz).has_point(Vector2(point.x, point.z)):
						continue
					var distance := point.distance_squared_to(center)
					if distance < best_distance:
						best_distance = distance
						outlet = point
				_spawn_waterfall_after_physics(vista_feat, min_xz, max_xz, surface_y, rim_y, rock_shader, outlet)
		print("Spawned WaterVolume_%d at surface Y=%.2f, floor Y=%.2f (size=%.1fx%.1fx%.1f)" % [idx, surface_y, bottom_y, size_x, height, size_z])

	# Roofed passages can have no visible water polygon above the swimmer.
	if main_water_y > -900.0:
		var basin_bottom: float = map_bottom_y - 4.0
		var basin_h: float = maxf(2.0, main_water_y - basin_bottom)
		var basin := Area3D.new()
		basin.name = "WaterVolume_Basin"
		basin.monitoring = true
		basin.monitorable = true
		basin.set_meta("is_water", true)
		basin.set_meta("surface_y", main_water_y)

		var bshape := CollisionShape3D.new()
		var bbox := BoxShape3D.new()
		bbox.size = Vector3(map_aabb.size.x + 8.0, basin_h, map_aabb.size.z + 8.0)
		bshape.shape = bbox
		basin.add_child(bshape)
		var bcenter := map_aabb.get_center()
		basin.position = Vector3(bcenter.x, basin_bottom + basin_h * 0.5, bcenter.z)

		basin.set_meta("tunnel_fallback", true)
		_register_water_area(basin)
		print("Spawned WaterVolume_Basin (underwater tunnels & floor) Y=%.2f..%.2f" % [basin_bottom, main_water_y])


func _register_water_area(area: Area3D) -> void:
	area.body_entered.connect(func(body: Node3D) -> void:
		if body.has_method("enter_water"):
			body.enter_water(area)
	)
	area.body_exited.connect(func(body: Node3D) -> void:
		if body.has_method("exit_water"):
			body.exit_water(area)
	)
	add_child(area)


func _spawn_waterfall_after_physics(
	vista_feat: Node3D,
	min_xz: Vector2,
	max_xz: Vector2,
	water_y: float,
	rim_y: float,
	rock_shader: Shader,
	outlet: Vector3
) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if vista_feat != null and vista_feat.has_method("spawn_natural_waterfall_for_pool"):
		vista_feat.spawn_natural_waterfall_for_pool(min_xz, max_xz, water_y, rim_y, rock_shader, outlet)


func _spawn_mood_lights(light_pts: Array, wall_spots: Array) -> void:
	var placed: Array[Vector3] = []

	# 1. Existing map emissive light panels (soft warm/cool fill)
	for item in light_pts:
		if placed.size() >= 4:
			break
		var pt: Vector3 = item["pos"]
		var is_amber: bool = item["amber"]
		if _is_near_any(pt, placed, 13.0):
			continue
		placed.append(pt)
		var omni := OmniLight3D.new()
		omni.position = pt
		omni.light_color = Color(1.0, 0.74, 0.44) if is_amber else Color(0.58, 0.82, 0.94)
		omni.light_energy = 1.1
		omni.omni_range = 14.0
		omni.shadow_enabled = false
		add_child(omni)

	# 2. Iconic Star Wars louvered wall sconce fixtures mounted flush along canyon & corridor walls!
	var sw_res := StarWarsLights.create_shared_resources()
	var sconce_count := 0
	for ws in wall_spots:
		if sconce_count >= 24 or placed.size() >= 28:
			break
		var wpos: Vector3 = ws["pos"]
		var wnorm: Vector3 = ws["normal"]
		if _is_near_any(wpos, placed, 8.5):
			continue
		placed.append(wpos)
		sconce_count += 1
		var sconce := StarWarsLights.build_wall_sconce(wpos, wnorm, sw_res)
		add_child(sconce)

	# 3. Ensure any remaining dark spawn alcoves get soft warm fill
	var spawns_node := get_node_or_null("SpawnPoints")
	if spawns_node != null:
		for sp in spawns_node.get_children():
			if placed.size() >= 24:
				break
			if sp is Node3D:
				var sp_pos: Vector3 = sp.position + Vector3(0.0, 2.2, 0.0)
				if _is_near_any(sp_pos, placed, 11.5):
					continue
				placed.append(sp_pos)
				var fill := OmniLight3D.new()
				fill.position = sp_pos
				fill.light_color = Color(1.0, 0.76, 0.48)
				fill.light_energy = 1.15
				fill.omni_range = 13.5
				fill.omni_attenuation = 1.3
				fill.shadow_enabled = false
				add_child(fill)

	print("Mounted %d Star Wars wall sconces + %d total canyon lights" % [sconce_count, placed.size()])


func _is_near_any(pt: Vector3, pts: Array[Vector3], min_dist: float) -> bool:
	for prev in pts:
		if prev.distance_to(pt) < min_dist:
			return true
	return false


func _polish_atmosphere() -> void:
	# A lower key light grazes the slabs. Only the primary sun casts shadows.
	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	_sun_light = sun
	if sun != null:
		sun.rotation_degrees = Vector3(-34.0, 30.0, 0.0)
		sun.light_energy = 0.94
		sun.light_color = Color(1.0, 0.83, 0.63)
		sun.directional_shadow_blend_splits = true

	var bounce := get_node_or_null("CanyonBounceLight") as DirectionalLight3D
	if bounce == null:
		bounce = DirectionalLight3D.new()
		bounce.name = "CanyonBounceLight"
		bounce.light_color = Color(0.48, 0.68, 1.0)
		bounce.light_energy = 0.24
		bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		bounce.shadow_enabled = false
		bounce.rotation_degrees = Vector3(-40.0, 205.0, 0.0)
		add_child(bounce)
	_bounce_light = bounce

	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	# Keep camera adaptation local to this map instance.
	var env := we.environment.duplicate() as Environment
	we.environment = env
	_atmosphere = env
	env.fog_enabled = true
	env.fog_density = DAY_HAZE
	env.fog_light_color = Color(0.55, 0.68, 0.83)
	env.fog_sky_affect = 0.12
	env.fog_sun_scatter = 0.05
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.69, 0.92)
	env.ambient_light_energy = 0.42
	env.tonemap_exposure = DAY_EXPOSURE
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.45
	env.glow_intensity = 0.25
	env.glow_bloom = 0.02
	var sky_shader: Shader = load("res://shaders/desert_sky.gdshader")
	if sky_shader != null:
		var sky_res := Sky.new()
		var sky_mat := ShaderMaterial.new()
		sky_mat.shader = sky_shader
		var cloud_fnl := FastNoiseLite.new()
		cloud_fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		cloud_fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
		cloud_fnl.fractal_octaves = 5
		cloud_fnl.fractal_lacunarity = 2.05
		cloud_fnl.fractal_gain = 0.52
		cloud_fnl.frequency = 0.011
		cloud_fnl.seed = 42
		var cloud_img: Image = cloud_fnl.get_seamless_image(512, 512)
		sky_mat.set_shader_parameter("cloud_tex", ImageTexture.create_from_image(cloud_img))

		var detail_fnl := FastNoiseLite.new()
		detail_fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		detail_fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
		detail_fnl.fractal_octaves = 4
		detail_fnl.frequency = 0.024
		detail_fnl.seed = 137
		var detail_img: Image = detail_fnl.get_seamless_image(256, 256)
		sky_mat.set_shader_parameter("detail_tex", ImageTexture.create_from_image(detail_img))

		sky_res.sky_material = sky_mat
		env.sky = sky_res
		env.background_mode = Environment.BG_SKY
	elif env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = Color(0.08, 0.34, 0.74, 1.0)
		sm.sky_horizon_color = Color(0.84, 0.66, 0.48, 1.0)
		sm.sky_curve = 0.09
		sm.sun_angle_max = 4.0
		sm.sun_curve = 0.10

	if not is_in_group("graphics_listeners"):
		add_to_group("graphics_listeners")
	JKUserSettings.ensure_loaded()
	apply_graphics_quality()
	_clear_sky_ship_fog.call_deferred()


func _base_exposure() -> float:
	if JKUserSettings.is_forward_plus() and JKUserSettings.effective_quality() != "laptop":
		return DAY_EXPOSURE_ACES
	return DAY_EXPOSURE


func apply_graphics_quality() -> void:
	if _atmosphere == null:
		return
	JKUserSettings.apply_environment(_atmosphere, _sun_light, _bounce_light)
	var sheltered: float = smoothstep(0.0, 1.0, _cover)
	_atmosphere.tonemap_exposure = lerpf(_base_exposure(), 1.08, sheltered)
	if _water_material != null and _sun_light != null:
		var sun_dir: Vector3 = (_sun_light.global_transform.basis.z).normalized()
		_water_material.set_shader_parameter("sun_direction", sun_dir)


func _clear_sky_ship_fog() -> void:
	var search_root: Node = get_parent() if get_parent() != null else self
	var stack: Array[Node] = [search_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi == map_mesh or mi.mesh == null:
			continue
		var lname: String = mi.name.to_lower()
		var pname: String = mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
		var is_ship: bool = (
			lname.contains("warship") or lname.contains("cruiser") or lname.contains("freighter")
			or lname.contains("shuttle") or lname.contains("ship")
			or pname.contains("warship") or pname.contains("cruiser") or pname.contains("freighter")
			or pname.contains("shuttle") or pname.contains("ship")
			or mi.global_position.y > 26.0
		)
		if not is_ship:
			continue
		if mi.material_override is BaseMaterial3D:
			var dup := mi.material_override.duplicate() as BaseMaterial3D
			dup.disable_fog = true
			mi.material_override = dup
		var sc: int = mi.mesh.get_surface_count()
		for si in range(sc):
			var mat: Material = mi.get_active_material(si)
			if mat is BaseMaterial3D:
				var dup := mat.duplicate() as BaseMaterial3D
				dup.disable_fog = true
				mi.set_surface_override_material(si, dup)


# Sample a narrow fan overhead so a single beam doesn't trigger a full change.
# Water areas and moving characters are not ceilings.
func _sample_cover(origin: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var covered := 0.0
	for offset in [Vector3.ZERO, Vector3(2, 0, 1), Vector3(-2, 0, -1)]:
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.UP * 9.0 + offset)
		var hit := space.intersect_ray(ray)
		if hit.get("collider") is StaticBody3D and hit.normal.y < -0.45:
			covered += 1.0 / 3.0
	return covered


var _reflection: Tween


func reflect_lightning(start: Vector3, end: Vector3, energy: float) -> void:
	if _reflection:
		_reflection.kill()
	_water_material.set_shader_parameter("arc_start", start)
	_water_material.set_shader_parameter("arc_end", end)
	_reflection = create_tween()
	_reflection.tween_method(func(v: float): _water_material.set_shader_parameter("arc_energy", v), energy, 0.0, 0.22)


func add_water_wave(pos: Vector3, direction: Vector2, strength: float, radius_m: float = 0.0) -> void:
	if _water_material == null:
		return
	if _wave_points.is_empty():
		_wave_points.resize(MAX_WAVES)
		_wave_motion.resize(MAX_WAVES)
	_wave_count = mini(_wave_count + 1, MAX_WAVES)
	for i in range(_wave_count - 1, 0, -1):
		_wave_points[i] = _wave_points[i - 1]
		_wave_motion[i] = _wave_motion[i - 1]
	var scale_w: float = radius_m if radius_m > 0.0 else clampf(0.75 + strength * 0.45, 0.55, 2.3)
	_wave_points[0] = Vector4(pos.x, pos.y, pos.z, 0.0)
	_waves_changed = true
	_wave_motion[0] = Vector4(direction.x, direction.y, strength, scale_w)


func _physics_process(delta: float) -> void:
	if _wave_count > 0:
		for i in _wave_count:
			var point := _wave_points[i]
			point.w += delta
			if point.w >= 4.2:
				_wave_count = i
				_waves_changed = true
				break
			_wave_points[i] = point
		if _waves_changed:
			_water_material.set_shader_parameter("wave_motion", _wave_motion)
			_water_material.set_shader_parameter("wave_count", _wave_count)
			_waves_changed = false
		if _wave_count > 0:
			_water_material.set_shader_parameter("wave_points", _wave_points)

	if _atmosphere == null:
		return
	_cover_timer -= delta
	if _cover_timer <= 0.0:
		_cover_timer = 0.15
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			_cover_target = _sample_cover(camera.global_position)
			camera.set_meta("audio_cover", _cover)
	if is_equal_approx(_cover, _cover_target):
		return
	_cover = move_toward(_cover, _cover_target, delta * 1.25)
	var sheltered := smoothstep(0.0, 1.0, _cover)
	_atmosphere.tonemap_exposure = lerpf(_base_exposure(), 1.08, sheltered)
	_atmosphere.fog_density = lerpf(DAY_HAZE, 0.0003, sheltered)


func _is_water_mat(mname: String) -> bool:
	var low := mname.to_lower()
	return _has_any(low, ["wat", "wtr", "riv", "pool", "liq", "fall"])


func _is_organic_rock_mat(mname: String) -> bool:
	var low := mname.to_lower()
	return _has_any(low, ["clif", "frock", "rock", "sand"])


func _is_blend_stone(material: String) -> bool:
	return _is_organic_rock_mat(material) or _has_any(material.to_lower(), ["flr", "floor", "gnd", "templ"])


func _vkey(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 40.0), roundi(p.y * 40.0), roundi(p.z * 40.0))


func _edge_key(a: Vector3i, b: Vector3i) -> String:
	if a.x < b.x or (a.x == b.x and (a.y < b.y or (a.y == b.y and a.z < b.z))):
		return "%d,%d,%d|%d,%d,%d" % [a.x, a.y, a.z, b.x, b.y, b.z]
	return "%d,%d,%d|%d,%d,%d" % [b.x, b.y, b.z, a.x, a.y, a.z]


func _rock_noise_3d(p: Vector3) -> float:
	var n1: float = sin(p.x * 0.42 + cos(p.z * 0.37 + p.y * 0.29)) * cos(p.y * 0.48 - sin(p.x * 0.31))
	var n2: float = sin(p.z * 0.95 - cos(p.x * 0.88) + p.y * 0.72) * 0.45
	var n3: float = cos(p.x * 1.75 + p.y * 1.45 - p.z * 1.62) * 0.22
	return clampf((n1 + n2 + n3) * 0.62, -1.0, 1.0)


func _load_obj_split(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to open OBJ file: %s" % path)
		return {}

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var solid_groups: Dictionary = {}
	var water_groups: Dictionary = {}
	var cur_mat := "default"

	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var parts := line.split(" ", false)
		if parts.is_empty():
			continue
		match parts[0]:
			"v":
				if parts.size() >= 4:
					verts.append(Vector3(parts[1].to_float(), parts[2].to_float(), parts[3].to_float()))
			"vt":
				if parts.size() >= 3:
					uvs.append(Vector2(parts[1].to_float(), parts[2].to_float()))
			"usemtl":
				if parts.size() >= 2:
					cur_mat = parts[1]
			"f":
				if parts.size() >= 4:
					var f_verts: Array[int] = []
					var f_uvs: Array[int] = []
					for k in range(1, parts.size()):
						var sub := parts[k].split("/")
						f_verts.append(sub[0].to_int() - 1)
						f_uvs.append((sub[1].to_int() - 1) if sub.size() >= 2 and not sub[1].is_empty() else 0)
					var target_dict: Dictionary = water_groups if _is_water_mat(cur_mat) else solid_groups
					if not target_dict.has(cur_mat):
						target_dict[cur_mat] = []
					var arr: Array = target_dict[cur_mat]
					for k in range(1, f_verts.size() - 1):
						arr.append([f_verts[0], f_uvs[0], f_verts[k], f_uvs[k], f_verts[k + 1], f_uvs[k + 1]])

	var light_pts: Array = []
	var wall_spots: Array = []
	if multiplayer.is_server() and (name.to_lower().contains("oasis") or name.to_lower() == "m10"):
		# Delay measurement until the finished terrain can be queried.
		set_meta("grid_source",[solid_groups,verts])
	var solid_mesh := _build_solid_mesh_organic(solid_groups, water_groups, verts, uvs, light_pts, wall_spots)
	var water_tris: Array = []
	var water_mesh := _build_mesh_from_groups(water_groups, verts, uvs, [], water_tris, [], {}, 0.85)

	return {
		"solid_mesh": solid_mesh,
		"water_mesh": water_mesh,
		"water_tris": water_tris,
		"light_pts": light_pts,
		"wall_spots": wall_spots,
	}


# Move from the centroid toward the high or low corner. Changing only Y
# would put the mount behind a tilted face or outside a tapered triangle.
func _wall_anchor(a: Vector3, b: Vector3, c: Vector3, height: float) -> Vector3:
	var center := (a + b + c) / 3.0
	var tip := center
	for point: Vector3 in [a, b, c]:
		if (height > center.y and point.y > tip.y) or (height < center.y and point.y < tip.y):
			tip = point
	if is_equal_approx(center.y, tip.y):
		return center
	return center.lerp(tip, clampf(inverse_lerp(center.y, tip.y, height), 0.0, 0.88))


# Find inside corners on the source faces before rounding changes their slopes.
# A wall must rise above the adjoining floor plane. Ledge lips and ceilings
# therefore never seed a dust band. Weld by position across material/UV splits.
func _stone_contacts(groups: Dictionary, verts: Array[Vector3]) -> Array:
	var floors := {}
	var walls := {}
	for name_key: String in groups:
		if not _is_blend_stone(name_key):
			continue
		for tri in groups[name_key]:
			var points := [verts[tri[0]], verts[tri[2]], verts[tri[4]]]
			var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
			if normal == Vector3.ZERO or (normal.y < 0.68 and absf(normal.y) > 0.52):
				continue
			for i in 3:
				var a: Vector3 = points[i]
				var b: Vector3 = points[(i+1)%3]
				var key := _edge_key(_vkey(a), _vkey(b))
				if normal.y >= 0.68:
					floors[key] = [a, b, normal]
				else:
					walls[key] = points[(i+2)%3]
	var contacts := []
	for key in floors:
		if walls.has(key):
			var floor_face: Array = floors[key]
			if floor_face[2].dot(walls[key] - floor_face[0]) > 0.02:
				contacts.append(floor_face)
	return contacts


# Index the displaced contact segments by welded vertex. Include nearby
# small triangles, without projecting through walls onto disconnected floors.
func _index_contacts(contacts: Array, steps: int, positions: Dictionary, neighbors: Dictionary) -> Dictionary:
	var nearby := {}
	for edge in contacts:
		var start: Vector3 = edge[0]
		var end: Vector3 = edge[1]
		var keys := []
		for i in range(steps + 1):
			var k := _vkey(start.lerp(end, float(i) / steps))
			if i == 0 or i == steps or positions.has(k):
				keys.append(k)
		for i in range(1, keys.size()):
			var a: Vector3 = positions.get(keys[i-1], start)
			var b: Vector3 = positions.get(keys[i], end)
			var segment := [a, b]
			var pending := [keys[i-1], keys[i]]
			var visited := {}
			while not pending.is_empty():
				var k: Vector3i = pending.pop_back()
				if visited.has(k):
					continue
				visited[k] = true
				if not nearby.has(k):
					nearby[k] = []
				nearby[k].append(segment)
				for other in neighbors.get(k, {}):
					var point: Vector3 = positions[other]
					if point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point, a, b)) < 0.64:
						pending.append(other)
	return nearby


# Keep the two closest lines separate through interpolation. Taking the
# minimum at vertices would cover entire floor triangles in enclosed rooms.
func _contact_uv(nearby: Dictionary, keys: Array, a: Vector3, b: Vector3, c: Vector3) -> Array:
	if not nearby.has(keys[0]) and not nearby.has(keys[1]) and not nearby.has(keys[2]):
		return [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var first := Vector3.ONE * 1000.0
	var second := first
	var seen := {}
	for key in keys:
		if not nearby.has(key):
			continue
		for line in nearby[key]:
			if seen.has(line):
				continue
			seen[line] = true
			var d := Vector3(
				a.distance_to(Geometry3D.get_closest_point_to_segment(a, line[0], line[1])),
				b.distance_to(Geometry3D.get_closest_point_to_segment(b, line[0], line[1])),
				c.distance_to(Geometry3D.get_closest_point_to_segment(c, line[0], line[1])))
			if d.dot(Vector3.ONE) < first.dot(Vector3.ONE):
				second = first
				first = d
			elif d.dot(Vector3.ONE) < second.dot(Vector3.ONE):
				second = d
	# Offset both channels by one so absent UV2 data (zero) is unambiguous.
	return [Vector2(first.x, second.x) + Vector2.ONE, Vector2(first.y, second.y) + Vector2.ONE,
			Vector2(first.z, second.z) + Vector2.ONE]


func _build_solid_mesh_organic(
	solid_groups: Dictionary,
	water_groups: Dictionary,
	verts: Array[Vector3],
	uvs: Array[Vector2],
	light_pts: Array,
	wall_spots: Array
) -> ArrayMesh:
	# 1. Pin every vertex touched by man-made (non-rock) geometry or water so zero cracks ever open!
	var pinned: Dictionary = {}
	var lower_water_y: float = 1e9
	for w_mat in water_groups.keys():
		var wtris: Array = water_groups[w_mat]
		for t in wtris:
			var wp0: Vector3 = verts[t[0]]
			var wp1: Vector3 = verts[t[2]]
			var wp2: Vector3 = verts[t[4]]
			lower_water_y = minf(lower_water_y, minf(wp0.y, minf(wp1.y, wp2.y)))
			pinned[_vkey(wp0)] = true
			pinned[_vkey(wp1)] = true
			pinned[_vkey(wp2)] = true

	var organic_tris_by_mat: Dictionary = {}
	var crisp_groups: Dictionary = {}
	var total_rock_tris: int = 0

	for mat_name_var in solid_groups.keys():
		var mat_name: String = str(mat_name_var)
		var tris: Array = solid_groups[mat_name]
		if tris.is_empty():
			continue
		if _is_organic_rock_mat(mat_name):
			var list: Array = []
			for t in tris:
				var p0: Vector3 = verts[t[0]]
				var p1: Vector3 = verts[t[2]]
				var p2: Vector3 = verts[t[4]]
				list.append([p0, p1, p2])
				# Collect Star Wars sconce spots from ORIGINAL un-subdivided rock walls at corridor height!
				var cv := (p2 - p0).cross(p1 - p0)
				var area: float = cv.length() * 0.5
				if area >= 1.5:
					var fn := cv.normalized()
					if absf(fn.y) < 0.25:
						var min_y: float = minf(p0.y, minf(p1.y, p2.y))
						var max_y: float = maxf(p0.y, maxf(p1.y, p2.y))
						var height := max_y - min_y
						var sy := min_y + minf(height * 0.5, clampf(height * 0.42, 1.8, 2.8))
						var spot := {"pos": _wall_anchor(p0, p1, p2, sy), "normal": fn}
						if height >= 4.2:
							var target := minf(max_y - 0.7, sy + minf(height * 0.38, 3.6))
							spot["shelf"] = _wall_anchor(p0, p1, p2, target)
						wall_spots.append(spot)
			organic_tris_by_mat[mat_name] = list
			total_rock_tris += list.size()
		else:
			crisp_groups[mat_name] = tris
			for t in tris:
				pinned[_vkey(verts[t[0]])] = true
				pinned[_vkey(verts[t[2]])] = true
				pinned[_vkey(verts[t[4]])] = true

	# 2. Uniform 1-to-4 subdivision on organic rock surfaces (T-junction free!)
	var subdiv_passes: int = 2 if total_rock_tris <= 1600 else 1
	for _pass in range(subdiv_passes):
		for mat_name in organic_tris_by_mat.keys():
			var src: Array = organic_tris_by_mat[mat_name]
			var dst: Array = []
			for tri in src:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c: Vector3 = tri[2]
				var ab: Vector3 = (a + b) * 0.5
				var bc: Vector3 = (b + c) * 0.5
				var ca: Vector3 = (c + a) * 0.5
				var ka := _vkey(a)
				var kb := _vkey(b)
				var kc := _vkey(c)
				if pinned.has(ka) and pinned.has(kb):
					pinned[_vkey(ab)] = true
				if pinned.has(kb) and pinned.has(kc):
					pinned[_vkey(bc)] = true
				if pinned.has(kc) and pinned.has(ka):
					pinned[_vkey(ca)] = true
				dst.append([a, ab, ca])
				dst.append([ab, b, bc])
				dst.append([ca, bc, c])
				dst.append([ab, bc, ca])
			organic_tris_by_mat[mat_name] = dst

	# 3. Weld rock vertices, build neighbor graph, and pin open boundary edges
	var pos_by_key: Dictionary = {}
	var adj: Dictionary = {}
	var edge_counts: Dictionary = {}
	var edge_verts: Dictionary = {}
	var indexed_by_mat: Dictionary = {}
	var max_rock_y: float = -1e9

	for mat_name in organic_tris_by_mat.keys():
		var src: Array = organic_tris_by_mat[mat_name]
		var idx_list: Array = []
		for tri in src:
			var k0 := _vkey(tri[0])
			var k1 := _vkey(tri[1])
			var k2 := _vkey(tri[2])
			if not pos_by_key.has(k0):
				pos_by_key[k0] = tri[0]
				adj[k0] = {}
				max_rock_y = maxf(max_rock_y, tri[0].y)
			if not pos_by_key.has(k1):
				pos_by_key[k1] = tri[1]
				adj[k1] = {}
				max_rock_y = maxf(max_rock_y, tri[1].y)
			if not pos_by_key.has(k2):
				pos_by_key[k2] = tri[2]
				adj[k2] = {}
				max_rock_y = maxf(max_rock_y, tri[2].y)
			adj[k0][k1] = true
			adj[k0][k2] = true
			adj[k1][k0] = true
			adj[k1][k2] = true
			adj[k2][k0] = true
			adj[k2][k1] = true
			for pair in [[k0, k1], [k1, k2], [k2, k0]]:
				var ek: String = _edge_key(pair[0], pair[1])
				edge_counts[ek] = int(edge_counts.get(ek, 0)) + 1
				edge_verts[ek] = pair
			idx_list.append([k0, k1, k2])
		indexed_by_mat[mat_name] = idx_list

	var top_rim_keys: Dictionary = {}
	for ek in edge_counts.keys():
		if int(edge_counts[ek]) < 2:
			var ev: Array = edge_verts[ek]
			for bkey in ev:
				var bp: Vector3 = pos_by_key[bkey]
				# Top sky-border canyon rim edge: mark for natural upward sandstone ridge undulation!
				if not pinned.has(bkey) and bp.y >= max_rock_y - 1.8:
					top_rim_keys[bkey] = true
				pinned[bkey] = true

	# 4. Laplacian corner rounding (2 passes) to soften 90-degree rock edges & sharp wedges!
	for _smooth_i in range(2):
		var next_pos: Dictionary = {}
		for k in pos_by_key.keys():
			var p: Vector3 = pos_by_key[k]
			if pinned.has(k):
				next_pos[k] = p
				continue
			var nbrs: Dictionary = adj[k]
			if nbrs.is_empty():
				next_pos[k] = p
				continue
			var avg := Vector3.ZERO
			for nk in nbrs.keys():
				avg += pos_by_key[nk]
			avg /= float(nbrs.size())
			next_pos[k] = p.lerp(avg, 0.36)
		pos_by_key = next_pos

	# 5. Compute smooth vertex normals, then apply organic 3D craggy rock displacement
	#    + genuine walkable ~0.95m rolling hills across the open bottom oasis basin!
	var smooth_n := _compute_smooth_normals(indexed_by_mat, pos_by_key)
	var hill_w: Dictionary = {}
	if lower_water_y < 1e8:
		for k in pos_by_key.keys():
			var p: Vector3 = pos_by_key[k]
			var n: Vector3 = smooth_n.get(k, Vector3.ZERO)
			var is_basin_floor: bool = (
				not pinned.has(k)
				and n.length_squared() > 0.0001
				and n.normalized().y >= 0.68
				and p.y >= lower_water_y - 0.15
				and p.y <= lower_water_y + 2.8
			)
			hill_w[k] = 1.0 if is_basin_floor else 0.0
		# Single gentle neighbor ease keeps pinned walls/water at 0 while letting open basin reach full height!
		var eased_w: Dictionary = {}
		for k in hill_w.keys():
			var w: float = float(hill_w[k])
			if w <= 0.0:
				eased_w[k] = 0.0
				continue
			var nbrs: Dictionary = adj[k]
			var sum_w: float = 0.0
			for nk in nbrs.keys():
				sum_w += float(hill_w.get(nk, 0.0))
			var avg_w: float = sum_w / maxf(float(nbrs.size()), 1.0)
			eased_w[k] = lerpf(w, avg_w, 0.45)
		hill_w = eased_w

	var hill_verts: int = 0
	var max_hill_lift: float = 0.0
	for k in pos_by_key.keys():
		var p: Vector3 = pos_by_key[k]
		if top_rim_keys.has(k):
			# Undulate top canyon rim organically upward so it looks like a natural eroded ridge, not a flat box!
			var ridge_lift: float = (sin(p.x * 0.22 + cos(p.z * 0.19)) * 0.5 + 0.5) * 2.4 + (sin(p.z * 0.55 - p.x * 0.41) * 0.5 + 0.5) * 0.9
			pos_by_key[k] = Vector3(p.x, p.y + ridge_lift, p.z)
			continue
		if pinned.has(k):
			continue
		var n: Vector3 = smooth_n.get(k, Vector3.UP)
		if n.length_squared() < 0.0001:
			continue
		n = n.normalized()
		var noise_v: float = _rock_noise_3d(p)
		var amp: float = 0.24 if absf(n.y) < 0.6 else 0.11
		var displaced: Vector3 = p + n * (noise_v * amp)
		var bw: float = float(hill_w.get(k, 0.0))
		if bw > 0.01:
			var h1: float = sin(p.x * 0.27 + cos(p.z * 0.23) * 1.4) * 0.5 + 0.5
			var h2: float = sin(p.z * 0.45 - p.x * 0.36 + 1.7) * 0.5 + 0.5
			var hill_lift: float = (h1 * 0.66 + h2 * 0.34) * 0.95 * bw
			displaced.y += hill_lift
			hill_verts += 1
			max_hill_lift = maxf(max_hill_lift, hill_lift)
		pos_by_key[k] = displaced
	if hill_verts > 0:
		print("Sculpted %d bottom oasis hill verts (max lift %.2fm)" % [hill_verts, max_hill_lift])

	# 6. Recompute final smooth normals after displacement so lighting wraps around every curve!
	smooth_n = _compute_smooth_normals(indexed_by_mat, pos_by_key)

	# 7. Commit crisp man-made surfaces first, then sculpted organic rock surfaces
	var contacts := _stone_contacts(solid_groups, verts)
	var nearby := _index_contacts(contacts, 1 << subdiv_passes, pos_by_key, adj)
	# Crisp faces have no subdivision vertices. Use the full original segments.
	var crisp_contacts := _index_contacts(contacts, 1, {}, {})
	var mesh := _build_mesh_from_groups(crisp_groups, verts, uvs, light_pts, null, wall_spots, crisp_contacts)
	for mat_name_var in indexed_by_mat.keys():
		var mat_name: String = str(mat_name_var)
		var tris: Array = indexed_by_mat[mat_name]
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			var k0: Vector3i = tri[0]
			var k1: Vector3i = tri[1]
			var k2: Vector3i = tri[2]
			var p0: Vector3 = pos_by_key[k0]
			var p1: Vector3 = pos_by_key[k1]
			var p2: Vector3 = pos_by_key[k2]
			var cross_v := (p2 - p0).cross(p1 - p0)
			var area: float = cross_v.length() * 0.5
			var fn := cross_v.normalized() if area > 0.0001 else Vector3.UP
			if absf(fn.y) < 0.25 and area >= 1.8:
				wall_spots.append({"pos": (p0 + p1 + p2) / 3.0, "normal": fn})
			var n0: Vector3 = smooth_n.get(k0, fn).normalized()
			var n1: Vector3 = smooth_n.get(k1, fn).normalized()
			var n2: Vector3 = smooth_n.get(k2, fn).normalized()
			var contact := _contact_uv(nearby, tri, p0, p1, p2)
			st.set_uv2(contact[0])
			st.set_normal(n0)
			st.add_vertex(p0)
			st.set_uv2(contact[1])
			st.set_normal(n1)
			st.add_vertex(p1)
			st.set_uv2(contact[2])
			st.set_normal(n2)
			st.add_vertex(p2)
		var surf_idx := mesh.get_surface_count()
		st.commit(mesh)
		mesh.surface_set_name(surf_idx, mat_name)

	print("Organic rock sculpt complete (%d passes, %d welded rock verts)" % [subdiv_passes, pos_by_key.size()])
	return mesh


func _compute_smooth_normals(indexed_by_mat: Dictionary, pos_by_key: Dictionary) -> Dictionary:
	var acc: Dictionary = {}
	for mat_name in indexed_by_mat.keys():
		var tris: Array = indexed_by_mat[mat_name]
		for tri in tris:
			var k0: Vector3i = tri[0]
			var k1: Vector3i = tri[1]
			var k2: Vector3i = tri[2]
			var p0: Vector3 = pos_by_key[k0]
			var p1: Vector3 = pos_by_key[k1]
			var p2: Vector3 = pos_by_key[k2]
			var fn := (p2 - p0).cross(p1 - p0)
			acc[k0] = acc.get(k0, Vector3.ZERO) + fn
			acc[k1] = acc.get(k1, Vector3.ZERO) + fn
			acc[k2] = acc.get(k2, Vector3.ZERO) + fn
	return acc


func _build_mesh_from_groups(
	groups: Dictionary,
	verts: Array[Vector3],
	uvs: Array[Vector2],
	light_pts: Array,
	horiz_tris: Variant,
	wall_spots: Array = [],
	contacts: Dictionary = {},
	subdivide_max_edge: float = 0.0
) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat_name_var in groups.keys():
		var mat_name: String = str(mat_name_var)
		var tris: Array = groups[mat_name]
		if tris.is_empty():
			continue
		var blend_stone := not contacts.is_empty() and _is_blend_stone(mat_name)
		var is_light := mat_name.to_lower().contains("light")
		var is_amber := mat_name.to_lower().contains("light2")
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in tris:
			var p0: Vector3 = verts[t[0]]
			var p1: Vector3 = verts[t[2]]
			var p2: Vector3 = verts[t[4]]
			var cross_v := (p2 - p0).cross(p1 - p0)
			var area: float = cross_v.length() * 0.5
			var n := cross_v.normalized() if area > 0.0001 else Vector3.UP

			if is_light:
				var center := (p0 + p1 + p2) / 3.0 + n * 0.6
				light_pts.append({"pos": center, "amber": is_amber})
			elif absf(n.y) < 0.25 and area >= 1.8:
				wall_spots.append({"pos": (p0 + p1 + p2) / 3.0, "normal": n})

			if horiz_tris != null and absf(n.y) > 0.65:
				var min_x: float = minf(p0.x, minf(p1.x, p2.x))
				var max_x: float = maxf(p0.x, maxf(p1.x, p2.x))
				var min_z: float = minf(p0.z, minf(p1.z, p2.z))
				var max_z: float = maxf(p0.z, maxf(p1.z, p2.z))
				var avg_y: float = (p0.y + p1.y + p2.y) / 3.0
				horiz_tris.append({
					"y": avg_y,
					"centroid": (p0 + p1 + p2) / 3.0,
					"footprint": PackedVector2Array([Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(p2.x, p2.z)]),
					"min_xz": Vector2(min_x, min_z),
					"max_xz": Vector2(max_x, max_z),
				})

			var uv0: Vector2 = uvs[t[1]] if (t[1] >= 0 and t[1] < uvs.size()) else Vector2.ZERO
			var uv1: Vector2 = uvs[t[3]] if (t[3] >= 0 and t[3] < uvs.size()) else Vector2.ZERO
			var uv2: Vector2 = uvs[t[5]] if (t[5] >= 0 and t[5] < uvs.size()) else Vector2.ZERO
			if subdivide_max_edge > 0.0 and absf(n.y) > 0.65:
				_emit_subdivided_tri(st, p0, p1, p2, uv0, uv1, uv2, n, subdivide_max_edge, 0)
				continue

			var contact := []
			if blend_stone:
				contact = _contact_uv(contacts, [_vkey(p0), _vkey(p1), _vkey(p2)], p0, p1, p2)
				st.set_uv2(contact[0])
			st.set_normal(n)
			if t[1] >= 0 and t[1] < uvs.size():
				st.set_uv(uv0)
			st.add_vertex(p0)
			if not contact.is_empty():
				st.set_uv2(contact[1])
			st.set_normal(n)
			if t[3] >= 0 and t[3] < uvs.size():
				st.set_uv(uv1)
			st.add_vertex(p1)
			if not contact.is_empty():
				st.set_uv2(contact[2])
			st.set_normal(n)
			if t[5] >= 0 and t[5] < uvs.size():
				st.set_uv(uv2)
			st.add_vertex(p2)
		var surf_idx := mesh.get_surface_count()
		st.commit(mesh)
		mesh.surface_set_name(surf_idx, mat_name)
	return mesh


func _emit_subdivided_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2,
	n: Vector3, max_edge: float, depth: int
) -> void:
	var ab: float = a.distance_to(b)
	var bc: float = b.distance_to(c)
	var ca: float = c.distance_to(a)
	var longest: float = maxf(ab, maxf(bc, ca))
	if depth >= 6 or longest <= max_edge:
		st.set_normal(n)
		st.set_uv(ua)
		st.add_vertex(a)
		st.set_normal(n)
		st.set_uv(ub)
		st.add_vertex(b)
		st.set_normal(n)
		st.set_uv(uc)
		st.add_vertex(c)
		return
	# Split along the longest edge to keep triangles well-shaped with zero slivers
	if ab >= bc and ab >= ca:
		var m: Vector3 = (a + b) * 0.5
		var um: Vector2 = (ua + ub) * 0.5
		_emit_subdivided_tri(st, a, m, c, ua, um, uc, n, max_edge, depth + 1)
		_emit_subdivided_tri(st, m, b, c, um, ub, uc, n, max_edge, depth + 1)
	elif bc >= ab and bc >= ca:
		var m: Vector3 = (b + c) * 0.5
		var um: Vector2 = (ub + uc) * 0.5
		_emit_subdivided_tri(st, a, b, m, ua, ub, um, n, max_edge, depth + 1)
		_emit_subdivided_tri(st, a, m, c, ua, um, uc, n, max_edge, depth + 1)
	else:
		var m: Vector3 = (c + a) * 0.5
		var um: Vector2 = (uc + ua) * 0.5
		_emit_subdivided_tri(st, a, b, m, ua, ub, um, n, max_edge, depth + 1)
		_emit_subdivided_tri(st, m, b, c, um, ub, uc, n, max_edge, depth + 1)


func _has_any(s: String, keys: Array[String]) -> bool:
	for k in keys:
		if s.contains(k):
			return true
	return false


func _industrial(family: String, tint: Color, metalness: float, scale_uv: float,
		depth: float, oxidation: float) -> ShaderMaterial:
	var path := "res://assets/materials/chasm/" + family
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/oasis_metal.gdshader")
	mat.set_shader_parameter("paint", load(path + "_albedo.jpg"))
	mat.set_shader_parameter("relief", load(path + "_normal.png"))
	mat.set_shader_parameter("finish", load(path + "_roughness.png"))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("metalness", metalness)
	mat.set_shader_parameter("tile_scale", scale_uv)
	mat.set_shader_parameter("depth", depth)
	mat.set_shader_parameter("oxidation", oxidation)
	mat.set_shader_parameter("panel_joints", family != "blast_door")
	return mat


func _make_pbr(
	alb_p: String,
	nrm_p: String,
	rgh_p: String,
	tint: Color,
	met: float,
	tri_scale: float,
	nrm_scale: float = 0.8
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(alb_p):
		mat.albedo_texture = load(alb_p)
	if ResourceLoader.exists(nrm_p):
		mat.normal_enabled = true
		mat.normal_texture = load(nrm_p)
		mat.normal_scale = nrm_scale
	if ResourceLoader.exists(rgh_p):
		mat.roughness_texture = load(rgh_p)
	mat.metallic = met
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
	return mat


func _make_emissive(albedo: Color, emit_col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = emit_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	return mat


# Optional seamless color maps. Resolve once at map load, never per frame.
func _stone_variant(family: String, fallback: Texture2D) -> Texture2D:
	for extension in ["png", "jpg", "webp"]:
		var path := "res://assets/materials/oasis/variants/%s_albedo.%s" % [family, extension]
		if ResourceLoader.exists(path, "Texture2D"):
			var texture := load(path) as Texture2D
			if texture != null:
				return texture
	return fallback


func _make_canyon_rock(
	shader: Shader,
	alb_p: String,
	nrm_p: String,
	alt_p: String,
	sand_p: String,
	base_tint: Color,
	strata_dark: Color,
	strata_light: Color,
	tri_scale: float,
	strata_scale: float,
	strata_strength: float,
	sand_slope_blend: float,
	normal_strength: float,
	water_y: float
) -> Material:
	if shader == null:
		return _make_pbr(alb_p, nrm_p, "", base_tint, 0.04, tri_scale, normal_strength)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if ResourceLoader.exists(alb_p):
		mat.set_shader_parameter("rock_albedo", load(alb_p))
	if ResourceLoader.exists(nrm_p):
		mat.set_shader_parameter("rock_normal", load(nrm_p))
	if ResourceLoader.exists(alt_p):
		mat.set_shader_parameter("alt_albedo", load(alt_p))
	if ResourceLoader.exists(sand_p):
		mat.set_shader_parameter("sand_albedo", load(sand_p))
	mat.set_shader_parameter("base_tint", base_tint)
	mat.set_shader_parameter("strata_dark", strata_dark)
	mat.set_shader_parameter("strata_light", strata_light)
	mat.set_shader_parameter("tri_scale", tri_scale)
	mat.set_shader_parameter("alt_scale", tri_scale * 0.72)
	mat.set_shader_parameter("alt_blend_strength", 0.55)
	mat.set_shader_parameter("strata_scale", strata_scale)
	mat.set_shader_parameter("strata_strength", strata_strength)
	mat.set_shader_parameter("sand_slope_blend", sand_slope_blend)
	mat.set_shader_parameter("normal_strength", normal_strength)
	mat.set_shader_parameter("water_level_y", water_y)
	return mat
