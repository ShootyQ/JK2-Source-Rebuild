extends Node3D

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
	var horiz_water_min: Vector3 = parsed.get("water_min", Vector3.ZERO)
	var horiz_water_max: Vector3 = parsed.get("water_max", Vector3.ZERO)
	var has_horiz_water: bool = parsed.get("has_horiz_water", false)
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

	# 2. Apply curated PBR materials (low-shimmer normal_scale for crisp Intel UHD / OpenGL 3.3 look)
	var mat_cliff_a := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.84, 0.66, 0.46), 0.04, 0.14, 0.72
	)
	var mat_cliff_b := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.74, 0.50, 0.34), 0.04, 0.13, 0.72
	)
	var mat_cliff_c := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.56, 0.43, 0.32), 0.05, 0.15, 0.75
	)
	var mat_floor_rock := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.92, 0.80, 0.60), 0.03, 0.16, 0.42
	)
	var mat_temple := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.52, 0.48, 0.42), 0.18, 0.22, 0.60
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
	var mat_light_cyan := _make_emissive(Color(0.70, 0.95, 1.0), Color(0.18, 0.86, 1.0), 2.3)
	var mat_light_amber := _make_emissive(Color(1.0, 0.90, 0.70), Color(1.0, 0.64, 0.22), 2.3)
	var mat_light_white := _make_emissive(Color(0.92, 0.96, 1.0), Color(0.76, 0.90, 1.0), 2.0)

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

	# 3. Create animated transparent WaterMesh + swimmable Area3D WaterVolume!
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

		if has_horiz_water:
			_spawn_water_volume(horiz_water_min, horiz_water_max, map_aabb.position.y)

	# 4. Place clustered mood OmniLight3Ds near emissive light panels (capped for 60fps on Intel UHD)
	_spawn_mood_lights(light_pts)

	# 5. Polish sky & fog so the canyon has a crisp blue sky zenith + warm desert horizon
	_polish_atmosphere()


func _spawn_water_volume(w_min: Vector3, w_max: Vector3, map_bottom_y: float) -> void:
	var surface_y: float = w_max.y
	var bottom_y: float = minf(map_bottom_y - 3.0, surface_y - 12.0)
	var height: float = maxf(2.0, surface_y - bottom_y)
	var size_x: float = maxf(2.0, w_max.x - w_min.x)
	var size_z: float = maxf(2.0, w_max.z - w_min.z)

	var area := Area3D.new()
	area.name = "WaterVolume"
	area.monitoring = true
	area.monitorable = false

	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size_x, height, size_z)
	shape_node.shape = box
	area.add_child(shape_node)
	area.position = Vector3((w_min.x + w_max.x) * 0.5, bottom_y + height * 0.5, (w_min.z + w_max.z) * 0.5)

	area.body_entered.connect(func(body: Node3D) -> void:
		if body.has_method("enter_water"):
			body.enter_water(surface_y)
	)
	area.body_exited.connect(func(body: Node3D) -> void:
		if body.has_method("exit_water"):
			body.exit_water()
	)
	add_child(area)
	print("Spawned swimmable WaterVolume at surface Y=%.2f (size=%.1fx%.1fx%.1f)" % [surface_y, size_x, height, size_z])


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
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env := we.environment
	env.fog_density = 0.0009
	env.fog_light_color = Color(0.76, 0.62, 0.46, 1.0)
	env.ambient_light_energy = 0.55
	env.glow_bloom = 0.28
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sm := env.sky.sky_material as ProceduralSkyMaterial
		sm.sky_top_color = Color(0.12, 0.34, 0.68, 1.0)
		sm.sky_horizon_color = Color(0.86, 0.64, 0.44, 1.0)
		sm.sky_curve = 0.18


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
	var solid_mesh := _build_mesh_from_groups(solid_groups, verts, uvs, light_pts)
	var water_bounds := {"has": false, "min": Vector3(1e9, 1e9, 1e9), "max": Vector3(-1e9, -1e9, -1e9)}
	var water_mesh := _build_mesh_from_groups(water_groups, verts, uvs, [], water_bounds)

	return {
		"solid_mesh": solid_mesh,
		"water_mesh": water_mesh,
		"has_horiz_water": water_bounds["has"],
		"water_min": water_bounds["min"],
		"water_max": water_bounds["max"],
		"light_pts": light_pts,
	}


func _build_mesh_from_groups(
	groups: Dictionary,
	verts: Array[Vector3],
	uvs: Array[Vector2],
	light_pts: Array,
	water_bounds: Dictionary = {}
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

			if not water_bounds.is_empty() and absf(n.y) > 0.65:
				water_bounds["has"] = true
				for p in [p0, p1, p2]:
					var mn: Vector3 = water_bounds["min"]
					var mx: Vector3 = water_bounds["max"]
					water_bounds["min"] = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
					water_bounds["max"] = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))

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
