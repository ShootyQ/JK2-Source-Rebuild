extends Node3D

const OasisEnv := preload("res://scripts/maps/oasis_environment.gd")

# Loads any converted JK: DF2 .OBJ directly via FileAccess -> ArrayMesh (zero Godot .import issues!),
# splits solid geometry from water geometry, generates 1:1 Trimesh collision for solids,
# spawns swimmable Area3D water volumes, applies crisp PBR materials & emissive lights,
# and places subtle mood OmniLight3Ds in lit interior corridors.

@onready var map_mesh: MeshInstance3D = $MapMesh


func _ready() -> void:
	if map_mesh == null:
		return

	var obj_path := "res://assets/models/maps/%s.obj" % name
	var parsed: Dictionary = _load_obj_split(obj_path)
	var solid_mesh: ArrayMesh = parsed.get("solid_mesh", null)
	var water_mesh: ArrayMesh = parsed.get("water_mesh", null)
	var water_tris: Array = parsed.get("water_tris", [])
	var solid_tris: Array = parsed.get("solid_tris", [])
	var light_pts: Array = parsed.get("light_pts", [])

	if solid_mesh == null or solid_mesh.get_surface_count() == 0:
		push_warning("Could not load JK map mesh from %s" % obj_path)
		return

	map_mesh.mesh = solid_mesh
	var map_aabb: AABB = solid_mesh.get_aabb()
	print("Loaded JK map '%s': %d solid surfaces, AABB=%s" % [name, solid_mesh.get_surface_count(), str(map_aabb)])

	# 1. Exact 1:1 Trimesh collision on SOLID geometry only (water is pass-through & swimmable!)
	map_mesh.create_trimesh_collision()
	for child in map_mesh.get_children():
		if child is StaticBody3D:
			for sub in child.get_children():
				if sub is CollisionShape3D and sub.shape is ConcavePolygonShape3D:
					sub.shape.backface_collision = true

	# Find main oasis pool surface Y so wet rock & moss hug the exact waterline!
	var main_water_y: float = -999.0
	for wt in water_tris:
		var wy: float = wt["y"]
		if main_water_y < -900.0 or wy < main_water_y:
			main_water_y = wy

	# 2. Apply curated Classic Desert Oasis PBR & Stratified Mountain Rock materials
	var rock_shader: Shader = load("res://shaders/canyon_rock.gdshader")
	var mat_cliff_a := _make_canyon_rock(
		rock_shader, Color(0.90, 0.65, 0.42), Color(0.48, 0.27, 0.17), Color(0.96, 0.82, 0.58),
		0.11, 0.28, 0.58, 0.65, 0.65, main_water_y
	)
	var mat_cliff_b := _make_canyon_rock(
		rock_shader, Color(0.78, 0.46, 0.30), Color(0.42, 0.20, 0.14), Color(0.92, 0.70, 0.48),
		0.10, 0.24, 0.65, 0.55, 0.68, main_water_y
	)
	var mat_cliff_c := _make_canyon_rock(
		rock_shader, Color(0.62, 0.46, 0.34), Color(0.32, 0.22, 0.16), Color(0.84, 0.68, 0.50),
		0.12, 0.32, 0.52, 0.50, 0.65, main_water_y
	)
	var mat_floor_rock := _make_canyon_rock(
		rock_shader, Color(0.94, 0.80, 0.58), Color(0.62, 0.46, 0.30), Color(0.98, 0.88, 0.68),
		0.14, 0.18, 0.30, 0.85, 0.40, main_water_y
	)
	var mat_temple := _make_canyon_rock(
		rock_shader, Color(0.68, 0.58, 0.46), Color(0.38, 0.30, 0.22), Color(0.86, 0.78, 0.62),
		0.18, 0.45, 0.32, 0.30, 0.55, main_water_y
	)
	var mat_metal := _make_pbr(
		"res://assets/materials/chasm/ind_metal_albedo.jpg",
		"res://assets/materials/chasm/ind_metal_normal.png",
		"res://assets/materials/chasm/ind_metal_roughness.png",
		Color(0.72, 0.80, 0.88), 0.74, 0.28, 0.70
	)
	var mat_rust := _make_pbr(
		"res://assets/materials/chasm/ind_metal_albedo.jpg",
		"res://assets/materials/chasm/ind_metal_normal.png",
		"res://assets/materials/chasm/ind_metal_roughness.png",
		Color(0.68, 0.48, 0.36), 0.58, 0.26, 0.80
	)
	var mat_trim := _make_pbr(
		"res://assets/materials/chasm/ind_ceiling_albedo.jpg",
		"res://assets/materials/chasm/ind_ceiling_normal.png",
		"res://assets/materials/chasm/ind_ceiling_roughness.png",
		Color(0.62, 0.68, 0.74), 0.68, 0.28, 0.65
	)
	var mat_grate := _make_pbr(
		"res://assets/materials/chasm/catwalk_grate_albedo.jpg",
		"res://assets/materials/chasm/catwalk_grate_normal.png",
		"res://assets/materials/chasm/catwalk_grate_roughness.png",
		Color(0.80, 0.62, 0.44), 0.66, 0.36, 0.80
	)
	var mat_door := _make_pbr(
		"res://assets/materials/chasm/blast_door_albedo.jpg",
		"res://assets/materials/chasm/blast_door_normal.png",
		"res://assets/materials/chasm/blast_door_roughness.png",
		Color(0.84, 0.86, 0.90), 0.72, 0.32, 0.75
	)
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
		water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var mat_water := ShaderMaterial.new()
		mat_water.shader = load("res://shaders/flowing_water.gdshader")
		for wi in range(water_mesh.get_surface_count()):
			water_inst.set_surface_override_material(wi, mat_water)
		add_child(water_inst)

		if not water_tris.is_empty():
			_spawn_water_volumes(water_tris, solid_tris, map_aabb.position.y)

	# 4. Build 360-degree Classic Desert Oasis mountain vista, rim rocks & palms!
	if rock_shader != null:
		OasisEnv.build(self, map_aabb, main_water_y, rock_shader)

	# 5. Place clustered mood OmniLight3Ds near emissive light panels (capped for 60fps on Intel UHD)
	_spawn_mood_lights(light_pts)

	# 6. Polish sky & fog for Classic Desert Oasis (deep cobalt zenith + warm golden horizon)
	_polish_atmosphere()


func _spawn_water_volumes(water_tris: Array, solid_tris: Array, map_bottom_y: float) -> void:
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
					merged = true
					break
		if not merged:
			clusters.append({
				"y": wy,
				"min_xz": wmin,
				"max_xz": wmax,
				"count": 1,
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

		# Estimate riverbed floor directly below this water island's center
		var cx: float = (min_xz.x + max_xz.x) * 0.5
		var cz: float = (min_xz.y + max_xz.y) * 0.5
		var best_floor_y: float = map_bottom_y - 1.0
		var found_floor := false
		for st in solid_tris:
			var sy: float = st["y"]
			if sy >= surface_y - 0.15:
				continue
			var smin: Vector2 = st["min_xz"]
			var smax: Vector2 = st["max_xz"]
			if cx >= smin.x - 1.0 and cx <= smax.x + 1.0 and cz >= smin.y - 1.0 and cz <= smax.y + 1.0:
				if not found_floor or sy > best_floor_y:
					best_floor_y = sy
					found_floor = true

		var bottom_y: float = (best_floor_y - 0.6) if found_floor else (surface_y - 6.0)
		bottom_y = minf(bottom_y, surface_y - 1.5)
		var height: float = maxf(1.5, surface_y - bottom_y)

		var area := Area3D.new()
		area.name = "WaterVolume_%d" % idx
		area.monitoring = true
		area.monitorable = false

		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size_x, height, size_z)
		shape_node.shape = box
		area.add_child(shape_node)
		area.position = Vector3(cx, bottom_y + height * 0.5, cz)

		area.body_entered.connect(func(body: Node3D) -> void:
			if body.has_method("enter_water"):
				body.enter_water(surface_y)
		)
		area.body_exited.connect(func(body: Node3D) -> void:
			if body.has_method("exit_water"):
				body.exit_water()
		)
		add_child(area)
		print("Spawned WaterVolume_%d at surface Y=%.2f, floor Y=%.2f (size=%.1fx%.1fx%.1f)" % [idx, surface_y, bottom_y, size_x, height, size_z])


func _spawn_mood_lights(light_pts: Array) -> void:
	var placed: Array[Vector3] = []
	for item in light_pts:
		if placed.size() >= 10:
			break
		var pt: Vector3 = item["pos"]
		var is_amber: bool = item["amber"]
		var too_close := false
		for prev in placed:
			if prev.distance_to(pt) < 11.0:
				too_close = true
				break
		if too_close:
			continue
		placed.append(pt)
		var omni := OmniLight3D.new()
		omni.position = pt
		omni.light_color = Color(1.0, 0.68, 0.34) if is_amber else Color(0.32, 0.84, 1.0)
		omni.light_energy = 1.6
		omni.omni_range = 16.0
		omni.shadow_enabled = false
		add_child(omni)


func _polish_atmosphere() -> void:
	# Dial back SunLight energy so OpenGL 3.3 Compatibility doesn't blow out sunlit sandstone to white
	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 0.92
		sun.light_color = Color(1.0, 0.90, 0.76, 1.0)

	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env := we.environment
	env.fog_enabled = true
	env.fog_density = 0.0010
	env.fog_light_color = Color(0.78, 0.64, 0.50, 1.0)
	env.fog_sky_affect = 0.22
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_color = Color(0.46, 0.62, 0.82, 1.0)
	env.ambient_light_energy = 0.52
	env.tonemap_exposure = 0.90
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.35
	env.glow_intensity = 0.65
	env.glow_bloom = 0.16
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = Color(0.08, 0.34, 0.74, 1.0)
		sm.sky_horizon_color = Color(0.84, 0.66, 0.48, 1.0)
		sm.sky_curve = 0.09
		sm.sun_angle_max = 12.0
		sm.sun_curve = 0.10


func _is_water_mat(mname: String) -> bool:
	var low := mname.to_lower()
	return _has_any(low, ["wat", "wtr", "riv", "pool", "liq", "fall"])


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
	var solid_tris: Array = []
	var solid_mesh := _build_mesh_from_groups(solid_groups, verts, uvs, light_pts, solid_tris)
	var water_tris: Array = []
	var water_mesh := _build_mesh_from_groups(water_groups, verts, uvs, [], water_tris)

	return {
		"solid_mesh": solid_mesh,
		"water_mesh": water_mesh,
		"water_tris": water_tris,
		"solid_tris": solid_tris,
		"light_pts": light_pts,
	}


func _build_mesh_from_groups(
	groups: Dictionary,
	verts: Array[Vector3],
	uvs: Array[Vector2],
	light_pts: Array,
	horiz_tris: Array
) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat_name_var in groups.keys():
		var mat_name: String = str(mat_name_var)
		var tris: Array = groups[mat_name]
		if tris.is_empty():
			continue
		var is_light := mat_name.to_lower().contains("light")
		var is_amber := mat_name.to_lower().contains("light2")
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in tris:
			var p0: Vector3 = verts[t[0]]
			var p1: Vector3 = verts[t[2]]
			var p2: Vector3 = verts[t[4]]
			var n := (p2 - p0).cross(p1 - p0).normalized()

			if is_light:
				var center := (p0 + p1 + p2) / 3.0 + n * 0.6
				light_pts.append({"pos": center, "amber": is_amber})

			if absf(n.y) > 0.65:
				var min_x: float = minf(p0.x, minf(p1.x, p2.x))
				var max_x: float = maxf(p0.x, maxf(p1.x, p2.x))
				var min_z: float = minf(p0.z, minf(p1.z, p2.z))
				var max_z: float = maxf(p0.z, maxf(p1.z, p2.z))
				var avg_y: float = (p0.y + p1.y + p2.y) / 3.0
				horiz_tris.append({
					"y": avg_y,
					"min_xz": Vector2(min_x, min_z),
					"max_xz": Vector2(max_x, max_z),
				})

			st.set_normal(n)
			if t[1] >= 0 and t[1] < uvs.size():
				st.set_uv(uvs[t[1]])
			st.add_vertex(p0)
			st.set_normal(n)
			if t[3] >= 0 and t[3] < uvs.size():
				st.set_uv(uvs[t[3]])
			st.add_vertex(p1)
			st.set_normal(n)
			if t[5] >= 0 and t[5] < uvs.size():
				st.set_uv(uvs[t[5]])
			st.add_vertex(p2)
		var surf_idx := mesh.get_surface_count()
		st.commit(mesh)
		mesh.surface_set_name(surf_idx, mat_name)
	return mesh


func _has_any(s: String, keys: Array[String]) -> bool:
	for k in keys:
		if s.contains(k):
			return true
	return false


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


func _make_canyon_rock(
	shader: Shader,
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
		return _make_pbr(
			"res://assets/materials/chasm/cliff_rock_albedo.jpg",
			"res://assets/materials/chasm/cliff_rock_normal.png",
			"res://assets/materials/chasm/cliff_rock_roughness.png",
			base_tint, 0.04, tri_scale, normal_strength
		)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if ResourceLoader.exists("res://assets/materials/chasm/cliff_rock_albedo.jpg"):
		mat.set_shader_parameter("rock_albedo", load("res://assets/materials/chasm/cliff_rock_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/chasm/cliff_rock_normal.png"):
		mat.set_shader_parameter("rock_normal", load("res://assets/materials/chasm/cliff_rock_normal.png"))
	mat.set_shader_parameter("base_tint", base_tint)
	mat.set_shader_parameter("strata_dark", strata_dark)
	mat.set_shader_parameter("strata_light", strata_light)
	mat.set_shader_parameter("tri_scale", tri_scale)
	mat.set_shader_parameter("strata_scale", strata_scale)
	mat.set_shader_parameter("strata_strength", strata_strength)
	mat.set_shader_parameter("sand_slope_blend", sand_slope_blend)
	mat.set_shader_parameter("normal_strength", normal_strength)
	mat.set_shader_parameter("water_level_y", water_y)
	return mat
