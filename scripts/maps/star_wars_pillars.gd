extends RefCounted
class_name StarWarsPillarsBuilder

# Builds detailed, multi-part Star Wars architectural support pillars (carved sandstone + gunmetal ribs,
# stepped octagonal plinth, armored mid-collar with recessed amber light slits, and flared steel capital
# with angled support struts bracing cleanly into the overhead catwalk!) + 1:1 StaticBody3D collision!


static func spawn_catwalk_pillars(
	parent: Node3D,
	upper_min_xz: Vector2,
	upper_max_xz: Vector2,
	deck_y: float,
	rock_shader: Shader
) -> void:
	var space := parent.get_world_3d().direct_space_state
	if space == null:
		return

	var pillar_root := Node3D.new()
	pillar_root.name = "CatwalkPillars"
	parent.add_child(pillar_root)

	# Build shared materials once for high FPS on Intel UHD
	var stone_mat := _make_pillar_stone_mat(rock_shader)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.24, 0.23, 0.22)
	metal_mat.metallic = 0.72
	metal_mat.roughness = 0.44

	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.42, 0.34, 0.24)
	bronze_mat.metallic = 0.62
	bronze_mat.roughness = 0.48

	var slit_mat := StandardMaterial3D.new()
	slit_mat.albedo_color = Color(1.0, 0.88, 0.65)
	slit_mat.emission_enabled = true
	slit_mat.emission = Color(1.0, 0.74, 0.38)
	slit_mat.emission_energy_multiplier = 1.15
	slit_mat.roughness = 0.25

	# Candidate support grid around the upper pool deck + surrounding catwalk overhang!
	var candidates: Array[Vector2] = []
	var pads: Array[float] = [1.35, 3.2, 5.2]
	var cx: float = (upper_min_xz.x + upper_max_xz.x) * 0.5
	var cz: float = (upper_min_xz.y + upper_max_xz.y) * 0.5

	for pad in pads:
		var x0: float = upper_min_xz.x - pad
		var x1: float = upper_max_xz.x + pad
		var z0: float = upper_min_xz.y - pad
		var z1: float = upper_max_xz.y + pad
		candidates.append(Vector2(x0, z0))
		candidates.append(Vector2(x1, z0))
		candidates.append(Vector2(x1, z1))
		candidates.append(Vector2(x0, z1))
		candidates.append(Vector2(cx, z0))
		candidates.append(Vector2(cx, z1))
		candidates.append(Vector2(x0, cz))
		candidates.append(Vector2(x1, cz))

	var placed: Array[Vector2] = []
	var count := 0

	for c_xz in candidates:
		if count >= 12:
			break
		var too_close := false
		for prev in placed:
			if prev.distance_to(c_xz) < 4.2:
				too_close = true
				break
		if too_close:
			continue

		# 1. Raycast DOWN to find the exact solid stone deck floor here
		var down_q := PhysicsRayQueryParameters3D.create(
			Vector3(c_xz.x, deck_y + 1.8, c_xz.y),
			Vector3(c_xz.x, deck_y - 2.5, c_xz.y)
		)
		var down_hit := space.intersect_ray(down_q)
		if down_hit.is_empty():
			continue
		var floor_pos: Vector3 = down_hit["position"]
		# Must land on flat walkable floor (not a steep wall)
		if Vector3(down_hit["normal"]).y < 0.7:
			continue

		# 2. Raycast UP to find the exact underside of the overhead catwalk!
		var up_q := PhysicsRayQueryParameters3D.create(
			Vector3(c_xz.x, floor_pos.y + 0.4, c_xz.y),
			Vector3(c_xz.x, floor_pos.y + 16.0, c_xz.y)
		)
		var up_hit := space.intersect_ray(up_q)
		if up_hit.is_empty():
			continue
		var ceil_pos: Vector3 = up_hit["position"]
		var span_h: float = ceil_pos.y - floor_pos.y
		if span_h < 2.4 or span_h > 14.5:
			continue

		placed.append(c_xz)
		count += 1
		var pillar := _build_single_pillar(span_h, stone_mat, metal_mat, bronze_mat, slit_mat)
		pillar.position = Vector3(c_xz.x, floor_pos.y, c_xz.y)
		pillar_root.add_child(pillar)

	print("Spawned %d custom Star Wars catwalk support pillars!" % count)


static func _build_single_pillar(
	height: float,
	stone_mat: Material,
	metal_mat: Material,
	bronze_mat: Material,
	slit_mat: Material
) -> Node3D:
	var p := Node3D.new()
	p.name = "SupportPillar"

	# 1. Stepped Octagonal Carved Stone Plinth Base
	var base_low := MeshInstance3D.new()
	var bl_m := CylinderMesh.new()
	bl_m.top_radius = 0.68
	bl_m.bottom_radius = 0.78
	bl_m.height = 0.36
	bl_m.radial_segments = 8
	base_low.mesh = bl_m
	base_low.material_override = stone_mat
	base_low.position = Vector3(0.0, 0.18, 0.0)
	p.add_child(base_low)

	var base_collar := MeshInstance3D.new()
	var bc_m := CylinderMesh.new()
	bc_m.top_radius = 0.56
	bc_m.bottom_radius = 0.66
	bc_m.height = 0.24
	bc_m.radial_segments = 8
	base_collar.mesh = bc_m
	base_collar.material_override = metal_mat
	base_collar.position = Vector3(0.0, 0.48, 0.0)
	p.add_child(base_collar)

	# 2. Tapered Octagonal Carved Sandstone Main Shaft
	var shaft_h: float = maxf(0.5, height - 1.15)
	var shaft := MeshInstance3D.new()
	var sh_m := CylinderMesh.new()
	sh_m.top_radius = 0.38
	sh_m.bottom_radius = 0.48
	sh_m.height = shaft_h
	sh_m.radial_segments = 8
	shaft.mesh = sh_m
	shaft.material_override = stone_mat
	shaft.position = Vector3(0.0, 0.55 + shaft_h * 0.5, 0.0)
	p.add_child(shaft)

	# 3. Four Vertical Gunmetal Structural Ribs/Buttresses running up the shaft!
	var rib_m := BoxMesh.new()
	rib_m.size = Vector3(0.11, shaft_h * 0.96, 0.16)
	for i in range(4):
		var ang := (float(i) / 4.0) * TAU + PI * 0.25
		var rib := MeshInstance3D.new()
		rib.mesh = rib_m
		rib.material_override = metal_mat
		rib.position = Vector3(cos(ang) * 0.43, 0.55 + shaft_h * 0.5, sin(ang) * 0.43)
		rib.rotation.y = -ang + PI * 0.5
		p.add_child(rib)

	# 4. Mid-Shaft Armored Bronze Band + 4 Subtle Recessed Warm-Amber Light Slits
	var mid_y: float = height * 0.52
	var band := MeshInstance3D.new()
	var bd_m := CylinderMesh.new()
	bd_m.top_radius = 0.52
	bd_m.bottom_radius = 0.52
	bd_m.height = 0.32
	bd_m.radial_segments = 8
	band.mesh = bd_m
	band.material_override = bronze_mat
	band.position = Vector3(0.0, mid_y, 0.0)
	p.add_child(band)

	var slit_m := BoxMesh.new()
	slit_m.size = Vector3(0.07, 0.46, 0.05)
	for i in range(4):
		var ang := (float(i) / 4.0) * TAU
		var slit := MeshInstance3D.new()
		slit.mesh = slit_m
		slit.material_override = slit_mat
		slit.position = Vector3(cos(ang) * 0.47, mid_y, sin(ang) * 0.47)
		slit.rotation.y = -ang + PI * 0.5
		p.add_child(slit)

	# 5. Flared Steel & Sandstone Capital + 4 Angled Bracing Gussets into the Catwalk Underside!
	var cap_low := MeshInstance3D.new()
	var cl_m := CylinderMesh.new()
	cl_m.top_radius = 0.64
	cl_m.bottom_radius = 0.42
	cl_m.height = 0.34
	cl_m.radial_segments = 8
	cap_low.mesh = cl_m
	cap_low.material_override = metal_mat
	cap_low.position = Vector3(0.0, height - 0.42, 0.0)
	p.add_child(cap_low)

	var cap_top := MeshInstance3D.new()
	var ct_m := BoxMesh.new()
	ct_m.size = Vector3(1.38, 0.24, 1.38)
	cap_top.mesh = ct_m
	cap_top.material_override = bronze_mat
	cap_top.position = Vector3(0.0, height - 0.12, 0.0)
	p.add_child(cap_top)

	var strut_m := BoxMesh.new()
	strut_m.size = Vector3(0.12, 0.85, 0.14)
	for i in range(4):
		var ang := (float(i) / 4.0) * TAU
		var strut := MeshInstance3D.new()
		strut.mesh = strut_m
		strut.material_override = metal_mat
		strut.position = Vector3(cos(ang) * 0.52, height - 0.56, sin(ang) * 0.52)
		strut.rotation.y = -ang + PI * 0.5
		strut.rotation.x = deg_to_rad(32.0)
		p.add_child(strut)

	# 6. Solid 1:1 Cylinder Collision so players can use pillars for real cover in duels!
	var body := StaticBody3D.new()
	var col_shape := CollisionShape3D.new()
	var cyl_col := CylinderShape3D.new()
	cyl_col.radius = 0.52
	cyl_col.height = height
	col_shape.shape = cyl_col
	col_shape.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(col_shape)
	p.add_child(body)

	return p


static func _make_pillar_stone_mat(rock_shader: Shader) -> Material:
	if rock_shader == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.66, 0.52, 0.38)
		m.roughness = 0.85
		return m
	var mat := ShaderMaterial.new()
	mat.shader = rock_shader
	if ResourceLoader.exists("res://assets/materials/oasis/temple_stone_albedo.jpg"):
		mat.set_shader_parameter("rock_albedo", load("res://assets/materials/oasis/temple_stone_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/temple_stone_normal.png"):
		mat.set_shader_parameter("rock_normal", load("res://assets/materials/oasis/temple_stone_normal.png"))
	if ResourceLoader.exists("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"):
		mat.set_shader_parameter("alt_albedo", load("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_sand_albedo.jpg"):
		mat.set_shader_parameter("sand_albedo", load("res://assets/materials/oasis/canyon_sand_albedo.jpg"))
	mat.set_shader_parameter("base_tint", Color(0.76, 0.62, 0.46))
	mat.set_shader_parameter("strata_dark", Color(0.36, 0.26, 0.18))
	mat.set_shader_parameter("strata_light", Color(0.88, 0.74, 0.54))
	mat.set_shader_parameter("tri_scale", 0.28)
	mat.set_shader_parameter("alt_scale", 0.18)
	mat.set_shader_parameter("alt_blend_strength", 0.35)
	mat.set_shader_parameter("strata_scale", 0.35)
	mat.set_shader_parameter("strata_strength", 0.28)
	mat.set_shader_parameter("sand_slope_blend", 0.22)
	mat.set_shader_parameter("normal_strength", 0.72)
	mat.set_shader_parameter("water_level_y", -999.0)
	return mat
