extends Node3D
class_name OasisEnvironmentBuilder

# Builds a Classic Desert Oasis scenic vista strictly OUTSIDE the playable arena's full diagonal bounds
# so zero background geometry ever clips inside rooms or corners!
# - Layered terraced sandstone canyon walls rising seamlessly behind the playable rim
# - Sweeping outer desert mountain peaks fading into golden haze
# - Lush desert oasis palm groves perched on the outer mountain ledges


static func build(parent: Node3D, map_aabb: AABB, water_level_y: float, rock_shader: Shader) -> void:
	var root := Node3D.new()
	root.name = "OasisVista"
	parent.add_child(root)

	var center := map_aabb.get_center()
	var base_y: float = map_aabb.position.y - 16.0
	var rim_y: float = map_aabb.position.y + map_aabb.size.y
	# Use the FULL diagonal half-extent so NOTHING can ever clip into any corner of the arena!
	var diag_r: float = Vector2(map_aabb.size.x, map_aabb.size.z).length() * 0.5
	var mtn_shader: Shader = load("res://shaders/distant_mountain.gdshader")

	# 1. Inner Monument-Valley Terraced Sandstone Mesas & Cliffs (sharp, dramatic, warm Navajo red-ochre!)
	var mat_inner := _make_distant_mtn_mat(
		mtn_shader, rock_shader,
		Color(0.68, 0.36, 0.22),
		Color(0.36, 0.16, 0.11),
		Color(0.86, 0.60, 0.38),
		Color(0.76, 0.54, 0.34),
		Color(0.80, 0.68, 0.58),
		70.0, 260.0, 0.45
	)
	var inner_ring := _build_mountain_ring(
		Vector3(center.x, base_y, center.z),
		diag_r * 1.12, diag_r * 2.35,
		(rim_y - base_y) + 12.0, (rim_y - base_y) + 78.0,
		128, 17, mat_inner, true
	)
	inner_ring.name = "InnerCanyonMesas"
	root.add_child(inner_ring)

	# 2. Outer Distant Desert Mountain Range (sweeping ridged peaks fading into dusty golden-blue haze!)
	var mat_outer := _make_distant_mtn_mat(
		mtn_shader, rock_shader,
		Color(0.56, 0.34, 0.24),
		Color(0.30, 0.17, 0.14),
		Color(0.74, 0.52, 0.38),
		Color(0.68, 0.50, 0.38),
		Color(0.76, 0.68, 0.64),
		95.0, 320.0, 0.78
	)
	var outer_ring := _build_mountain_ring(
		Vector3(center.x, base_y - 12.0, center.z),
		diag_r * 2.40, diag_r * 5.20,
		(rim_y - base_y) + 55.0, (rim_y - base_y) + 185.0,
		140, 43, mat_outer, false
	)
	outer_ring.name = "OuterDesertPeaks"
	root.add_child(outer_ring)

	# 3. Lush Oasis Palm Groves rooted safely outside the diagonal rim, peeking naturally over the top!
	_spawn_oasis_palms(root, center, diag_r, rim_y)


static func _make_distant_mtn_mat(
	mtn_shader: Shader,
	fallback_shader: Shader,
	cliff_col: Color,
	band_a: Color,
	band_b: Color,
	talus_col: Color,
	haze_col: Color,
	h_start: float,
	h_end: float,
	h_strength: float
) -> Material:
	if mtn_shader == null:
		return _make_mountain_mat(fallback_shader, cliff_col, band_a, band_b, 0.04, 0.12, -999.0)
	var mat := ShaderMaterial.new()
	mat.shader = mtn_shader
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_cliff_albedo.jpg"):
		mat.set_shader_parameter("rock_albedo", load("res://assets/materials/oasis/canyon_cliff_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_sand_albedo.jpg"):
		mat.set_shader_parameter("sand_albedo", load("res://assets/materials/oasis/canyon_sand_albedo.jpg"))
	mat.set_shader_parameter("cliff_color", cliff_col)
	mat.set_shader_parameter("strata_band_a", band_a)
	mat.set_shader_parameter("strata_band_b", band_b)
	mat.set_shader_parameter("talus_color", talus_col)
	mat.set_shader_parameter("haze_color", haze_col)
	mat.set_shader_parameter("haze_start", h_start)
	mat.set_shader_parameter("haze_end", h_end)
	mat.set_shader_parameter("haze_strength", h_strength)
	return mat


static func _make_mountain_mat(
	shader: Shader,
	base_tint: Color,
	dark_strata: Color,
	light_strata: Color,
	tri_scale: float,
	strata_scale: float,
	water_y: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_cliff_albedo.jpg"):
		mat.set_shader_parameter("rock_albedo", load("res://assets/materials/oasis/canyon_cliff_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_cliff_normal.png"):
		mat.set_shader_parameter("rock_normal", load("res://assets/materials/oasis/canyon_cliff_normal.png"))
	if ResourceLoader.exists("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"):
		mat.set_shader_parameter("alt_albedo", load("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_sand_albedo.jpg"):
		mat.set_shader_parameter("sand_albedo", load("res://assets/materials/oasis/canyon_sand_albedo.jpg"))
	mat.set_shader_parameter("base_tint", base_tint)
	mat.set_shader_parameter("strata_dark", dark_strata)
	mat.set_shader_parameter("strata_light", light_strata)
	mat.set_shader_parameter("tri_scale", tri_scale)
	mat.set_shader_parameter("alt_scale", tri_scale * 0.72)
	mat.set_shader_parameter("alt_blend_strength", 0.58)
	mat.set_shader_parameter("strata_scale", strata_scale)
	mat.set_shader_parameter("strata_strength", 0.62)
	mat.set_shader_parameter("sand_slope_blend", 0.55)
	mat.set_shader_parameter("normal_strength", 0.55)
	mat.set_shader_parameter("water_level_y", water_y)
	return mat


static func _ridged_height(angle: float, radial_t: float, seed_val: int, min_h: float, max_h: float, mesa_style: bool) -> float:
	# Multi-octave ridged multifractal heightfield for realistic sharp desert mountain crests & mesas!
	var s := float(seed_val)
	var r1 := 1.0 - absf(sin(angle * 3.0 + s * 1.3 + radial_t * 1.4))
	var r2 := 1.0 - absf(sin(angle * 7.0 - s * 2.1 - radial_t * 2.2))
	var r3 := 1.0 - absf(cos(angle * 13.0 + s * 0.7 + radial_t * 3.1))
	var r4 := 1.0 - absf(sin(angle * 23.0 + s * 3.9 - radial_t * 4.5))
	var r5 := 1.0 - absf(cos(angle * 37.0 - s * 1.7 + radial_t * 6.0))

	# Sharpen ridges (pow > 1 creates crisp eroded mountain spines and deep canyon saddles!)
	var h := pow(r1, 1.45) * 0.44 + pow(r2, 1.55) * 0.26 + pow(r3, 1.65) * 0.16 + pow(r4, 1.8) * 0.09 + pow(r5, 2.0) * 0.05
	h = clampf(h, 0.0, 1.0)

	if mesa_style:
		# Classic Monument Valley flat-topped stepped mesa plateaus with sheer sandstone cliffs!
		if h > 0.68:
			h = 0.68 + (h - 0.68) * 0.22
		elif h > 0.36 and h < 0.52:
			h = lerpf(h, 0.44, 0.55)
	else:
		# Dramatic sharp jagged desert range peaks
		h = pow(h, 1.12)

	# Radial mountain cross-section envelope: gradual talus skirt -> sheer cliff/peak -> outer back-slope
	var env := 0.0
	if radial_t < 0.15:
		env = radial_t / 0.15 * 0.42
	elif radial_t < 0.42:
		var u := (radial_t - 0.15) / 0.27
		env = lerpf(0.42, 0.92, pow(u, 0.72) if mesa_style else u)
	elif radial_t < 0.66:
		var u := (radial_t - 0.42) / 0.24
		env = lerpf(0.92, 1.0, sin(u * PI * 0.5)) if mesa_style else lerpf(0.92, 1.0, u)
	else:
		var u := (radial_t - 0.66) / 0.34
		env = lerpf(1.0, 0.18, u * u)

	# Fine vertical erosion gullies carved into the flanks
	var gully := sin(angle * 48.0 + s * 2.7) * 0.035 * (1.0 - absf(radial_t - 0.5) * 1.6)
	return lerpf(min_h, max_h, clampf(h + gully, 0.0, 1.0)) * env


static func _build_mountain_ring(
	origin: Vector3,
	r_inner: float,
	r_outer: float,
	min_h: float,
	max_h: float,
	segs: int,
	seed_val: int,
	mat: Material,
	mesa_style: bool
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 9 radial bands x 128-140 angular segments = crisp, natural eroded desert mountains & mesas!
	var rings := 9
	var grid: Array = []
	for ring_i in range(rings):
		var row: Array[Vector3] = []
		var t_rad := float(ring_i) / float(rings - 1)
		for i in range(segs + 1):
			var ang := (float(i) / float(segs)) * TAU
			var r_warp := sin(ang * 9.0 + float(seed_val)) * (r_outer - r_inner) * 0.045
			var rad: float = lerpf(r_inner, r_outer, t_rad)
			if ring_i > 0 and ring_i < rings - 1:
				rad += r_warp
			var y: float = 0.0 if ring_i == 0 else _ridged_height(ang, t_rad, seed_val, min_h, max_h, mesa_style)
			row.append(Vector3(cos(ang) * rad, y, sin(ang) * rad))
		grid.append(row)

	for r_i in range(rings - 1):
		var row_a: Array[Vector3] = grid[r_i]
		var row_b: Array[Vector3] = grid[r_i + 1]
		for i in range(segs):
			var p00: Vector3 = row_a[i]
			var p10: Vector3 = row_a[i + 1]
			var p01: Vector3 = row_b[i]
			var p11: Vector3 = row_b[i + 1]
			st.add_vertex(p00)
			st.add_vertex(p01)
			st.add_vertex(p10)
			st.add_vertex(p10)
			st.add_vertex(p01)
			st.add_vertex(p11)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _spawn_oasis_palms(parent: Node3D, center: Vector3, diag_r: float, rim_y: float) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.30, 0.19)
	trunk_mat.roughness = 0.94

	var frond_mat := ShaderMaterial.new()
	frond_mat.shader = preload("res://shaders/oasis_foliage.gdshader")
	frond_mat.set_shader_parameter("sway_amount", 0.68)
	frond_mat.set_shader_parameter("sway_speed", 0.88)
	var crown := _make_palm_crown()

	# Place 14 desert palms (2x grand scale!) in natural clusters outside the full diagonal rim
	for i in range(14):
		var ang := (float(i) / 14.0) * TAU + 0.25 + sin(float(i) * 3.1) * 0.12
		var dist := diag_r * (1.08 + fmod(float(i) * 0.09, 0.14))
		var px := center.x + cos(ang) * dist
		var pz := center.z + sin(ang) * dist
		var h := 18.0 + fmod(float(i) * 4.6, 11.0)

		var palm := _build_palm_tree(h, trunk_mat, frond_mat, crown)
		palm.position = Vector3(px, rim_y - 3.5, pz)
		palm.look_at_from_position(palm.position, Vector3(center.x, rim_y, center.z), Vector3.UP)
		parent.add_child(palm)


static func _build_palm_tree(height: float, trunk_mat: Material, frond_mat: Material, crown: ArrayMesh) -> Node3D:
	var tree := Node3D.new()
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 6
	var cur_pos := Vector3.ZERO

	for s in range(segs):
		var t := float(s) / float(segs)
		var seg_h := height / float(segs)
		var cyl := CylinderMesh.new()
		cyl.top_radius = lerpf(0.48, 0.22, t + 1.0 / float(segs))
		cyl.bottom_radius = lerpf(0.56, 0.26, t)
		cyl.height = seg_h * 1.08
		cyl.radial_segments = 6
		cyl.rings = 0  # Each trunk segment has straight sides.

		var lean := (t * t) * 3.0
		var next_pos := Vector3(0.0, (t + 1.0 / float(segs)) * height, -lean)
		trunk.append_from(cyl, 0, Transform3D(Basis(Vector3.RIGHT, -t * 0.38), (cur_pos + next_pos) * 0.5))
		cur_pos = next_pos

	var stem := MeshInstance3D.new()
	stem.mesh = trunk.commit()
	stem.material_override = trunk_mat
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.add_child(stem)

	# Share one crown mesh across the grove instead of drawing each frond separately.
	var leaves := MeshInstance3D.new()
	leaves.mesh = crown
	leaves.material_override = frond_mat
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.position = cur_pos - Vector3.UP * 0.2
	leaves.scale = Vector3.ONE * 2.0
	leaves.rotation.y = height * 1.8
	leaves.extra_cull_margin = 1.4
	tree.add_child(leaves)
	return tree


# A folded blade with a raised central rib. UV.x spans the leaf, UV.y controls wind.
static func _add_leaf(st: SurfaceTool, root: Vector3, reach: Vector3, side: Vector3,
		arch: Vector3, segments: int, weight := 0.0, tip_weight := 1.0, split := false) -> void:
	var previous: Array[Vector3] = []
	var prev_weight := weight
	for k in range(segments + 1):
		var t := float(k) / segments
		var curve := sin(PI * t)
		var center := root + reach * t + arch * curve
		var width := 0.10 * (1.0 - t) + 0.94 * curve
		if split and k % 2 == 0:
			width *= 0.54
		var fold := arch.normalized() * side.length() * width * 0.24
		var row: Array[Vector3] = [center - side * width - fold, center, center + side * width - fold]
		var flex := lerpf(weight, tip_weight, t)
		if k > 0:
			for half in 2:
				var u := half * 0.5
				st.set_uv(Vector2(u, prev_weight)); st.add_vertex(previous[half])
				st.set_uv(Vector2(u + 0.5, prev_weight)); st.add_vertex(previous[half + 1])
				st.set_uv(Vector2(u, flex)); st.add_vertex(row[half])
				if k < segments:
					st.set_uv(Vector2(u + 0.5, prev_weight)); st.add_vertex(previous[half + 1])
					st.set_uv(Vector2(u + 0.5, flex)); st.add_vertex(row[half + 1])
					st.set_uv(Vector2(u, flex)); st.add_vertex(row[half])
		previous = row
		prev_weight = flex


static func _make_palm_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var reach := dir * (3.9 + 0.7 * sin(i * 3.4)) - Vector3.UP * (1.1 + cos(i * 2.1))
		_add_leaf(st, Vector3.ZERO, reach, dir.cross(Vector3.UP) * 0.69,
				Vector3.UP * (1.1 + 0.4 * sin(i)), 14, 0.0, 1.0, true)
	st.index()
	st.generate_normals()
	return st.commit()


static func _scatter(parent: Node3D, label: String, mesh: Mesh, material: Material,
		placements: Array[Transform3D], cast_shadows: bool = false, cull_margin: float = 0.15) -> void:
	if placements.is_empty():
		return
	# Keep small pools together. Split large banks so a glimpse of one corner
	# doesn't submit all the rocks and vegetation on the other shores.
	var bounds := AABB(placements[0].origin, Vector3.ZERO)
	for placement in placements:
		bounds = bounds.expand(placement.origin)
	if bounds.get_longest_axis_size() <= 24.0:
		_scatter_batch(parent, label, mesh, material, placements, cast_shadows, cull_margin)
		return
	var cells := {}
	for placement in placements:
		var offset := placement.origin - bounds.position
		var key := Vector2i(int(offset.x / 20.0), int(offset.z / 20.0))
		if not cells.has(key):
			var group: Array[Transform3D] = []
			cells[key] = group
		cells[key].append(placement)
	for key in cells:
		_scatter_batch(parent, "%s_%d_%d" % [label, key.x, key.y], mesh, material, cells[key], cast_shadows, cull_margin)


static func _scatter_batch(parent: Node3D, label: String, mesh: Mesh, material: Material,
		placements: Array[Transform3D], cast_shadows: bool = false, cull_margin: float = 0.15) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = placements.size()
	for i in placements.size():
		batch.set_instance_transform(i, placements[i])
	var scatter := MultiMeshInstance3D.new()
	scatter.name = label
	scatter.multimesh = batch
	scatter.material_override = material
	scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scatter.extra_cull_margin = cull_margin
	parent.add_child(scatter)


static func _load_wind_glb(
	path: String,
	sway_amount: float,
	sway_speed: float,
	flutter_amount: float,
	bend_power: float = 1.85,
	lantern_glow: float = 0.0
) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var packed := load(path) as PackedScene
	if packed == null:
		return {}
	var inst := packed.instantiate()
	if inst == null:
		return {}
	var mi: MeshInstance3D = null
	if inst is MeshInstance3D:
		mi = inst as MeshInstance3D
	else:
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			mi = found[0] as MeshInstance3D
	if mi == null or mi.mesh == null:
		inst.free()
		return {}
	var mesh: Mesh = mi.mesh
	var aabb: AABB = mesh.get_aabb()
	var orig_mat: Material = mi.get_active_material(0)
	var wind_mat: Material = orig_mat
	var wind_shader: Shader = load("res://shaders/oasis_glb_wind.gdshader")
	if wind_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = wind_shader
		sm.set_shader_parameter("mesh_min_y", aabb.position.y)
		sm.set_shader_parameter("mesh_height", maxf(aabb.size.y, 0.001))
		sm.set_shader_parameter("mesh_radius", maxf(maxf(aabb.size.x, aabb.size.z) * 0.5, 0.001))
		sm.set_shader_parameter("sway_amount", sway_amount)
		sm.set_shader_parameter("sway_speed", sway_speed)
		sm.set_shader_parameter("flutter_amount", flutter_amount)
		sm.set_shader_parameter("bend_power", bend_power)
		sm.set_shader_parameter("lantern_glow", lantern_glow)
		if orig_mat is BaseMaterial3D:
			var bm := orig_mat as BaseMaterial3D
			sm.set_shader_parameter("albedo_color", bm.albedo_color)
			if bm.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				sm.set_shader_parameter("has_albedo_tex", true)
			var orm: Texture2D = bm.roughness_texture if bm.roughness_texture != null else bm.metallic_texture
			if orm != null:
				sm.set_shader_parameter("orm_tex", orm)
				sm.set_shader_parameter("has_orm_tex", true)
			sm.set_shader_parameter("roughness_val", bm.roughness)
			sm.set_shader_parameter("metallic_val", bm.metallic)
			if bm.normal_texture != null:
				sm.set_shader_parameter("normal_tex", bm.normal_texture)
				sm.set_shader_parameter("has_normal_tex", true)
				sm.set_shader_parameter("normal_scale", bm.normal_scale)
		wind_mat = sm
	inst.free()
	return {
		"mesh": mesh,
		"material": wind_mat,
		"min_y": aabb.position.y,
		"height": maxf(aabb.size.y, 0.001),
	}


static func dress_shoreline(
	parent: Node3D,
	min_xz: Vector2,
	max_xz: Vector2,
	surface_y: float,
	rock_shader: Shader
) -> void:
	var shore_root := Node3D.new()
	shore_root.name = "OasisShoreline"
	parent.add_child(shore_root)

	# 1. Irregular, gently SLOPED sandy beach bank that dips smoothly UNDER the transparent water!
	# Completely hides the straight 1997 rectangular cutout and gives the water an organic curved shoreline!
	var bank_mat := _make_mountain_mat(
		rock_shader,
		Color(0.84, 0.70, 0.50),
		Color(0.46, 0.34, 0.22),
		Color(0.92, 0.80, 0.60),
		0.36, 0.24, surface_y
	)
	bank_mat.set_shader_parameter("shore_bank", true)
	var bank_mesh := build_sloped_bank(min_xz, max_xz, surface_y)
	var bank_inst := MeshInstance3D.new()
	bank_inst.name = "SlopedSandyBank"
	bank_inst.mesh = bank_mesh
	bank_inst.material_override = bank_mat
	bank_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore_root.add_child(bank_inst)

	# 2. Warm weathered desert sandstone river-boulders & low flush flagstones
	var boulder_mat := _make_mountain_mat(
		rock_shader,
		Color(0.74, 0.54, 0.36),
		Color(0.34, 0.20, 0.12),
		Color(0.86, 0.70, 0.48),
		0.45, 0.55, surface_y
	)
	boulder_mat.set_shader_parameter("shore_stone", true)
	var flagstone_mat: Material = _make_mountain_mat(
		rock_shader,
		Color(0.80, 0.66, 0.48),
		Color(0.46, 0.34, 0.22),
		Color(0.90, 0.78, 0.58),
		0.55, 0.35, surface_y - 0.5
	)

	var foliage_shader: Shader = load("res://shaders/oasis_foliage.gdshader")
	var reed_mat: Material
	if foliage_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = foliage_shader
		reed_mat = sm
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.24, 0.36, 0.16)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		reed_mat = m

	var rock_mesh_a := _make_river_rock_mesh(11)
	var rock_mesh_b := _make_river_rock_mesh(29)
	var sedge_mesh := _make_graceful_sedge_mesh()
	var fern_mesh := _make_broad_fern_mesh()

	# Place low, natural rock clusters & swaying foliage along the irregular shoreline (zero obstacles!)
	var cx := (min_xz.x + max_xz.x) * 0.5
	var cz := (min_xz.y + max_xz.y) * 0.5
	var sx_len := max_xz.x - min_xz.x
	var sz_len := max_xz.y - min_xz.y
	var pebbles: Array[Transform3D] = []
	var reeds: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var plant_rng := RandomNumberGenerator.new()
	plant_rng.seed = hash(max_xz)
	var plant_scale := clampf(minf(sx_len, sz_len) / 4.0, 0.42, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(min_xz)
	var stones_a: Array[Transform3D] = []
	var stones_b: Array[Transform3D] = []
	var flags: Array[Transform3D] = []
	var edge_pts := _sample_pool_perimeter(min_xz, max_xz, 1.45)

	for idx in range(edge_pts.size()):
		var pt_info: Dictionary = edge_pts[idx]
		var pt: Vector3 = pt_info["pos"]
		var out_dir: Vector3 = pt_info["out"]
		var seed_f := float(idx) * 2.13 + pt.x * 0.53 + pt.z * 0.71
		var cluster_val := sin(seed_f * 1.15) * 0.5 + 0.5

		# Scatter small groups in gaps between the big boulders.
		if cluster_val < 0.40:
			var along := out_dir.cross(Vector3.UP)
			for j in range(rng.randi_range(4, 9)):
				var radius := rng.randf_range(0.04, 0.14)
				var pos := pt + along * rng.randf_range(-0.5, 0.5) + out_dir * rng.randf_range(0.05, 0.46)
				pos.y = surface_y + 0.032
				var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
				pebbles.append(Transform3D(basis.scaled_local(Vector3(1.2, 0.54, 0.85) * radius), pos))

		# Low river stones nestled along the curving wet bank (kept low <= 0.24m so you walk right over them!)
		if cluster_val > 0.30:
			var sx := 0.45 + fmod(absf(sin(seed_f * 3.1)) * 0.9, 0.75)
			var sy := 0.12 + fmod(absf(cos(seed_f * 2.7)) * 0.18, 0.16)
			var sz := 0.42 + fmod(absf(sin(seed_f * 4.3)) * 0.85, 0.70)
			var rotation := Basis.from_euler(Vector3(sin(seed_f) * 0.10, seed_f * 1.7, cos(seed_f) * 0.10))
			var pos := Vector3(pt.x, surface_y - 0.03, pt.z) + out_dir * 0.12
			var stones := stones_a if idx % 2 == 0 else stones_b
			stones.append(Transform3D(rotation.scaled_local(Vector3(sx, sy, sz)), pos))

		# Flush weathered sandstone stepping stones scattered across the open sandy basin (zero trip hazard!)
		if cluster_val > 0.40:
			var fsx := 0.65 + fmod(absf(sin(seed_f * 1.9)), 0.85)
			var fsz := 0.52 + fmod(absf(cos(seed_f * 2.3)), 0.75)
			var rotation := Basis(Vector3.UP, seed_f * 2.9)
			var bank_dist := 1.15 + fmod(absf(sin(seed_f * 3.7)) * 3.8, 3.6)
			var pos := Vector3(pt.x, surface_y + 0.02, pt.z) + out_dir * bank_dist + Vector3(cos(seed_f) * 0.7, 0.0, sin(seed_f) * 0.7)
			flags.append(Transform3D(rotation.scaled_local(Vector3(fsx, 0.045, fsz)), pos))

		# Leave clear pockets between groups. Shorter plants flank the main clump.
		if cluster_val > 0.56:
			var along := out_dir.cross(Vector3.UP)
			for j in plant_rng.randi_range(2, 4):
				var scale := plant_scale * plant_rng.randf_range(0.76, 1.12)
				var pos := Vector3(pt.x, surface_y + 0.01, pt.z)
				if j > 0:
					scale *= plant_rng.randf_range(0.42, 0.74)
					pos += along * plant_rng.randf_range(-0.68, 0.68) * plant_scale
				var broad := j == 0 and plant_rng.randf() < 0.44
				pos += out_dir * (0.60 if broad else plant_rng.randf_range(0.20, 0.54))
				var basis := Basis(Vector3.UP, plant_rng.randf_range(0.0, TAU))
				var placement := Transform3D(basis.scaled(Vector3.ONE * scale), pos)
				if broad:
					ferns.append(placement)
				else:
					reeds.append(placement)

	_scatter(shore_root, "StonesA", rock_mesh_a, boulder_mat, stones_a)
	_scatter(shore_root, "StonesB", rock_mesh_b, boulder_mat, stones_b)
	_scatter(shore_root, "Flagstones", rock_mesh_b, flagstone_mat, flags)
	_scatter(shore_root, "RiverPebbles", rock_mesh_a, boulder_mat, pebbles)
	_scatter(shore_root, "Reeds", sedge_mesh, reed_mat, reeds)
	_scatter(shore_root, "Ferns", fern_mesh, reed_mat, ferns)

	# 2b. Lush wind-swaying Lantern Fruit Trees & Desert Cacti framing the bottom oasis banks!
	var lantern_info: Dictionary = _load_wind_glb("res://lanternfruittree.glb", 0.0115, 1.35, 0.0048, 1.85, 0.55)
	var cactus_info: Dictionary = _load_wind_glb("res://cactusplant.glb", 0.0038, 1.15, 0.0012, 2.0, 0.0)
	var tree_transforms: Array[Transform3D] = []
	var tree_positions: Array[Vector3] = []
	var cactus_transforms: Array[Transform3D] = []
	var cactus_positions: Array[Vector3] = []
	var glb_rng := RandomNumberGenerator.new()
	glb_rng.seed = hash(min_xz) ^ 0x51A7

	for idx in range(edge_pts.size()):
		var pt_info: Dictionary = edge_pts[idx]
		var pt: Vector3 = pt_info["pos"]
		var out_dir: Vector3 = pt_info["out"]
		var along: Vector3 = out_dir.cross(Vector3.UP)

		if not lantern_info.is_empty() and glb_rng.randf() < 0.28:
			var bank_off: float = glb_rng.randf_range(1.30, 2.35)
			var candidate: Vector3 = Vector3(pt.x, surface_y, pt.z) + out_dir * bank_off + along * glb_rng.randf_range(-0.45, 0.45)
			var too_close: bool = false
			for tp in tree_positions:
				if tp.distance_to(candidate) < 5.2:
					too_close = true
					break
			if not too_close:
				var target_h: float = glb_rng.randf_range(4.8, 6.8)
				var sc: float = target_h / float(lantern_info["height"])
				var pos: Vector3 = Vector3(candidate.x, surface_y - float(lantern_info["min_y"]) * sc - 0.08, candidate.z)
				var rot := Basis.from_euler(Vector3(glb_rng.randf_range(-0.05, 0.05), glb_rng.randf_range(0.0, TAU), glb_rng.randf_range(-0.05, 0.05)))
				tree_transforms.append(Transform3D(rot.scaled_local(Vector3.ONE * sc), pos))
				tree_positions.append(candidate)

		if not cactus_info.is_empty() and glb_rng.randf() < 0.42:
			var c_off: float = glb_rng.randf_range(0.90, 2.40)
			var c_cand: Vector3 = Vector3(pt.x, surface_y, pt.z) + out_dir * c_off + along * glb_rng.randf_range(-0.55, 0.55)
			var c_close: bool = false
			for tp in tree_positions:
				if tp.distance_to(c_cand) < 1.65:
					c_close = true
					break
			if not c_close:
				for cp in cactus_positions:
					if cp.distance_to(c_cand) < 2.5:
						c_close = true
						break
			if not c_close:
				var c_h: float = glb_rng.randf_range(1.15, 1.85)
				var c_sc: float = c_h / float(cactus_info["height"])
				var c_pos: Vector3 = Vector3(c_cand.x, surface_y - float(cactus_info["min_y"]) * c_sc - 0.04, c_cand.z)
				var c_rot := Basis.from_euler(Vector3(glb_rng.randf_range(-0.06, 0.06), glb_rng.randf_range(0.0, TAU), glb_rng.randf_range(-0.06, 0.06)))
				cactus_transforms.append(Transform3D(c_rot.scaled_local(Vector3.ONE * c_sc), c_pos))
				cactus_positions.append(c_cand)

	if not lantern_info.is_empty() and not tree_transforms.is_empty():
		var t_mesh: Mesh = lantern_info["mesh"]
		var t_mat: Material = lantern_info["material"]
		_scatter(shore_root, "LanternFruitTrees", t_mesh, t_mat, tree_transforms, true, 1.2)
	if not cactus_info.is_empty() and not cactus_transforms.is_empty():
		var c_mesh: Mesh = cactus_info["mesh"]
		var c_mat: Material = cactus_info["material"]
		_scatter(shore_root, "OasisCacti", c_mesh, c_mat, cactus_transforms, true, 0.5)

	# 3. Fine sunlit dust drifts across the basin and fades in shadow.
	var motes := CPUParticles3D.new()
	motes.name = "OasisMotes"
	motes.amount = 42
	motes.lifetime = 5.5
	motes.preprocess = 3.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(maxf(sx_len * 0.65, 3.5), 1.4, maxf(sz_len * 0.65, 3.5))
	motes.direction = Vector3(0.92, 0.24, 0.32)
	motes.spread = 65.0
	motes.gravity = Vector3(0.0, 0.05, 0.0)
	motes.initial_velocity_min = 0.08
	motes.initial_velocity_max = 0.22
	motes.scale_amount_min = 0.012
	motes.scale_amount_max = 0.038
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.WHITE, Color.TRANSPARENT])
	motes.color_ramp = fade
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.5
	mote_mesh.height = 1.0
	mote_mesh.radial_segments = 5
	mote_mesh.rings = 3
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(1.0, 0.90, 0.62, 0.72)
	mote_mat.vertex_color_use_as_albedo = true
	mote_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mote_mat.roughness = 1.0
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mesh.material = mote_mat
	motes.mesh = mote_mesh
	motes.position = Vector3(cx, surface_y + 1.5, cz)
	shore_root.add_child(motes)


# Sample straight sides and circular corners at even intervals. Both the bank
# and its plants use the same world-space contour, regardless of sample spacing.
static func _sample_pool_perimeter(min_xz: Vector2, max_xz: Vector2, step: float) -> Array:
	var half := (max_xz - min_xz) * 0.5
	var center := min_xz + half
	var radius := minf(3.4, minf(half.x, half.y) * 0.82)
	var core := half - Vector2.ONE * radius
	var pts := []
	for side in range(4):
		var angle := -PI * 0.5 + side * PI * 0.5
		var normal := Vector2.from_angle(angle)
		var tangent := normal.orthogonal() * -1.0
		var corner := center + (normal + tangent) * core
		var length := 2.0 * absf(tangent.dot(core))
		var segments := maxi(1, ceili(length / step))
		for i in range(segments):
			var base := corner - tangent * length * (1.0 - float(i) / segments)
			pts.append(_bank_sample(base, normal, radius))
		var arc_steps := maxi(4, ceili(PI * 0.5 * radius / step))
		for i in range(arc_steps):
			var radial := Vector2.from_angle(angle + PI * 0.5 * i / arc_steps)
			pts.append(_bank_sample(corner, radial, radius))
	return pts


static func _bank_sample(base: Vector2, normal: Vector2, radius: float) -> Dictionary:
	var p := base + normal * radius
	var bend := sin(p.x * 0.86 + p.y * 0.54) * 0.50 + cos(p.y * 1.38 - p.x * 0.67) * 0.32
	bend += sin(p.x * 2.5 + p.y * 2.9) * 0.18
	var inset := minf(radius * 0.43, 1.25) * (0.54 + 0.43 * bend)
	var edge := p - normal * inset
	return {
		"pos": Vector3(edge.x, 0, edge.y),
		"out": Vector3(normal.x, 0, normal.y),
		"inset": inset,
	}


static func build_sloped_bank(min_xz: Vector2, max_xz: Vector2, surface_y: float, height: float = 0.035) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var samples := _sample_pool_perimeter(min_xz, max_xz, 0.32)
	var size := max_xz - min_xz
	var toe := minf(0.68, minf(size.x, size.y) * 0.15)
	for sample in samples:
		var p: Vector3 = sample["pos"] + Vector3.UP * surface_y
		var outward: Vector3 = sample["out"]
		# Overlap the original square corners, then taper into the surrounding floor.
		var overlap := 1.42 + 0.24 * sin(p.x * 1.31 + p.z * 1.1)
		var edge: Vector3 = p + outward * sample["inset"]
		var rim := edge + outward * overlap
		# Signed distance in metres from the curved waterline, positive inland.
		var inset: float = sample["inset"]
		st.set_uv(Vector2(inset + overlap + 0.5, 0.0))
		st.add_vertex(rim + outward * 0.5 + Vector3.UP * (height - 0.12))
		st.set_uv(Vector2(inset + overlap, 0.0))
		st.add_vertex(rim + Vector3.UP * height)
		st.set_uv(Vector2(inset, 0.0))
		st.add_vertex(edge + Vector3.UP * height)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p + Vector3.UP * 0.035)
		st.set_uv(Vector2(-toe, 0.0))
		st.add_vertex(p - outward * toe - Vector3.UP * 0.85)

	for i in range(samples.size()):
		var next := (i + 1) % samples.size()
		for band in range(4):
			var a := i * 5 + band
			var b := next * 5 + band
			for index in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(index)
	st.generate_normals()
	return st.commit()


static func _make_broad_fern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var inner := i >= 7
		var reach := dir * ((0.55 if inner else 0.96) + 0.14 * cos(i * 1.7))
		reach.y = (0.48 if inner else 0.12) + 0.09 * sin(i * 3.5)
		_add_leaf(st, Vector3.ZERO, reach, dir.cross(Vector3.UP) * 0.115,
				Vector3.UP * (0.27 + 0.08 * sin(i)), 5)
	st.index()
	st.generate_normals()
	return st.commit()


static func _make_river_rock_mesh(seed_val: int) -> ArrayMesh:
	# Organic sculpted river-worn sandstone boulder (faceted displaced sphere, zero plastic smoothness!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := 6
	var lon := 9
	var s := float(seed_val)
	var grid: Array = []

	for i in range(lat + 1):
		var row: Array[Vector3] = []
		var phi := (float(i) / float(lat)) * PI
		for j in range(lon + 1):
			var theta := (float(j) / float(lon)) * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var n1 := sin(dir.x * 3.7 + s) * cos(dir.z * 3.1 - s * 0.7) * 0.16
			var n2 := sin(dir.y * 4.5 + dir.x * 2.9 + s * 1.3) * 0.10
			var r := 0.85 + n1 + n2
			var py := dir.y * r
			if py < -0.25:
				py = -0.25 + (py + 0.25) * 0.35
			row.append(Vector3(dir.x * r, py, dir.z * r))
		grid.append(row)

	for i in range(lat):
		var ra: Array[Vector3] = grid[i]
		var rb: Array[Vector3] = grid[i + 1]
		for j in range(lon):
			# Each polar quad collapses to a single triangle.
			if i > 0:
				st.add_vertex(ra[j])
				st.add_vertex(rb[j])
				st.add_vertex(ra[j + 1])
			if i < lat - 1:
				st.add_vertex(ra[j + 1])
				st.add_vertex(rb[j])
				st.add_vertex(rb[j + 1])

	st.generate_normals()
	st.index()
	return st.commit()


static func _make_graceful_sedge_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var reach := dir * (0.48 + 0.24 * sin(i * 1.7))
		reach.y = 0.58 + 0.26 * cos(i * 2.7)
		_add_leaf(st, dir * 0.04, reach, dir.cross(Vector3.UP) * 0.026,
				Vector3.UP * 0.21, 4)
	st.index()
	st.generate_normals()
	return st.commit()


# Stack irregular rings around a hard cap and a softer, undercut seam.
# All layers share the same broad fractures so the silhouette stays coherent.
static func _make_sandstone_shelf(phase: float) -> ArrayMesh:
	const SIDES := 18
	var profile := [
		Vector2(-0.82, 0.46), Vector2(-0.55, 0.77), Vector2(-0.26, 0.86),
		Vector2(-0.14, 0.68), Vector2(0.04, 0.94), Vector2(0.42, 1.0),
		Vector2(0.62, 0.90), Vector2(0.72, 0.62)
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in profile.size():
		var ring: Vector2 = profile[layer]
		for i in SIDES:
			var a := TAU * i / SIDES
			var chip := pow(maxf(0.0, cos(5.0 * a + phase)), 6.0)
			var radius := ring.y * (1.0 + 0.11 * sin(3.0 * a + phase) - 0.19 * chip)
			radius += 0.04 * sin(7.0 * a + layer * 1.2 + phase)
			var y := ring.x + 0.10 * sin(2.0 * a + phase) + 0.04 * cos(7.0 * a)
			st.add_vertex(Vector3(cos(a) * radius, y, sin(a) * radius))

	var bottom := profile.size() * SIDES
	st.add_vertex(Vector3(0, -0.9, 0))
	st.add_vertex(Vector3(0, 0.79, 0))
	var top := bottom - SIDES
	for i in SIDES:
		var j := (i + 1) % SIDES
		for index in [bottom, j, i, bottom + 1, top + i, top + j]:
			st.add_index(index)
		for layer in profile.size() - 1:
			var a := layer * SIDES + i
			var b := layer * SIDES + j
			for index in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				st.add_index(index)
	st.generate_normals()
	return st.commit()


static func dress_cliff_walls(
	parent: Node3D,
	wall_spots: Array,
	water_level_y: float,
	rock_shader: Shader
) -> void:
	var cliff_root := Node3D.new()
	cliff_root.name = "CliffOutcroppings"
	parent.add_child(cliff_root)

	var ledge_mat := _make_mountain_mat(
		rock_shader,
		Color(0.76, 0.52, 0.34),
		Color(0.34, 0.18, 0.12),
		Color(0.88, 0.68, 0.46),
		0.22, 0.38, water_level_y
	)

	var foliage_shader: Shader = load("res://shaders/oasis_foliage.gdshader")
	var vine_mat: Material
	if foliage_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = foliage_shader
		sm.set_shader_parameter("root_color", Color(0.14, 0.24, 0.10))
		sm.set_shader_parameter("tip_color", Color(0.28, 0.42, 0.16))
		sm.set_shader_parameter("sway_speed", 1.2)
		sm.set_shader_parameter("sway_amount", 0.10)
		vine_mat = sm
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.20, 0.34, 0.14)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		vine_mat = m

	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.30, 0.27, 0.24)
	pipe_mat.metallic = 0.62
	pipe_mat.roughness = 0.56

	var bracket_mat := StandardMaterial3D.new()
	bracket_mat.albedo_color = Color(0.18, 0.18, 0.19)
	bracket_mat.metallic = 0.75
	bracket_mat.roughness = 0.48

	ledge_mat.set_shader_parameter("eroded_cliff", true)
	var shelves := [_make_sandstone_shelf(0.0), _make_sandstone_shelf(2.1), _make_sandstone_shelf(4.2)]
	var vine_mesh := _make_hanging_vine_mesh()
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.11
	pipe_mesh.bottom_radius = 0.11
	pipe_mesh.height = 5.4
	pipe_mesh.radial_segments = 8
	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(0.62, 0.16, 0.36)

	var placed: Array[Vector3] = []
	var count := 0

	for idx in range(wall_spots.size()):
		if count >= 22:
			break
		var ws: Dictionary = wall_spots[idx]
		var wnorm: Vector3 = ws["normal"].normalized()
		if not ws.has("shelf"):
			continue

		# Place high up on the cliff face (above player head height so zero obstacles!)
		var feat_pos: Vector3 = ws["shelf"]
		var too_close := false
		for prev in placed:
			if prev.distance_to(feat_pos) < 8.5:
				too_close = true
				break
		if too_close:
			continue
		placed.append(feat_pos)
		count += 1

		var seed_f := float(idx) * 1.91 + feat_pos.x * 0.37 + feat_pos.z * 0.53
		var up := Vector3.UP
		var right := up.cross(wnorm).normalized()
		if right.length_squared() < 0.01:
			right = Vector3.RIGHT
		var wall_basis := Basis(right, wnorm.cross(right), wnorm)

		# 1. Sculpted 3D horizontal sandstone ledge / strata outcropping casting real cliff shadows!
		var ledge := MeshInstance3D.new()
		ledge.mesh = shelves[count % shelves.size()]
		ledge.material_override = ledge_mat
		ledge.basis = wall_basis
		var lw := 2.4 + fmod(absf(sin(seed_f * 2.3)) * 2.4, 2.2)
		var lh := 0.56 + 0.36 * absf(cos(seed_f * 3.1))
		var ld := 0.65 + fmod(absf(sin(seed_f * 4.1)) * 0.55, 0.52)
		ledge.scale = Vector3(lw, lh, ld)
		ledge.position = feat_pos + wnorm * (ld * 0.08)
		ledge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cliff_root.add_child(ledge)

		# Secondary smaller stepped shelf right above/offset for natural layered geology
		if count % 2 == 0:
			var sub_ledge := MeshInstance3D.new()
			sub_ledge.mesh = shelves[(count + 1) % shelves.size()]
			sub_ledge.material_override = ledge_mat
			sub_ledge.basis = wall_basis
			sub_ledge.scale = Vector3(lw * 0.65, lh * 0.72, ld * 0.75)
			sub_ledge.position = feat_pos + right * (lw * 0.32) + Vector3(0.0, lh * 0.96, 0.0) + wnorm * (ld * 0.05)
			sub_ledge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cliff_root.add_child(sub_ledge)

		# 2. Hanging wind-swaying oasis vines cascading down from the sandstone outcropping!
		if count % 2 == 1:
			var vine := MeshInstance3D.new()
			vine.mesh = vine_mesh
			vine.material_override = vine_mat
			vine.basis = wall_basis
			var vscale := 0.85 + fmod(absf(cos(seed_f * 2.7)), 0.75)
			vine.scale = Vector3(vscale, vscale, vscale)
			vine.position = feat_pos + wnorm * (ld * 0.68) + Vector3(0.0, -lh * 0.15, 0.0)
			vine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cliff_root.add_child(vine)

		# 3. Occasional weathered Star Wars outpost vertical pipes bolted along tall cliff faces!
		if count % 4 == 0:
			var pipe_grp := Node3D.new()
			pipe_grp.position = feat_pos + right * (lw * 0.55) + wnorm * 0.14
			pipe_grp.basis = wall_basis
			for px in [-0.16, 0.16]:
				var pm := MeshInstance3D.new()
				pm.mesh = pipe_mesh
				pm.material_override = pipe_mat
				pm.position = Vector3(px, 0.0, 0.08)
				pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pipe_grp.add_child(pm)
			for by in [-1.8, 0.0, 1.8]:
				var bm := MeshInstance3D.new()
				bm.mesh = bracket_mesh
				bm.material_override = bracket_mat
				bm.position = Vector3(0.0, by, 0.02)
				bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pipe_grp.add_child(bm)
			cliff_root.add_child(pipe_grp)


static func _make_hanging_vine_mesh() -> ArrayMesh:
	# 5 slender cascading canyon vine strands hanging downward (UV.y = 0 at root -> 1 at tip for wind sway)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var fi := float(i)
		var ox := (fi - 2.0) * 0.36 + sin(fi * 2.3) * 0.12
		var vlen := 1.6 + fmod(fi * 0.73, 1.8)
		var segs := 10
		for k in range(segs):
			var t0 := float(k) / float(segs)
			var t1 := float(k + 1) / float(segs)
			var w0 := lerpf(0.023, 0.008, t0)
			var w1 := lerpf(0.023, 0.008, t1)
			var x0 := ox + sin(t0 * 5.0 + fi) * 0.08
			var x1 := ox + sin(t1 * 5.0 + fi) * 0.08
			var y0 := -t0 * vlen
			var y1 := -t1 * vlen
			var z0 := sin(t0 * 3.0 + fi) * 0.06
			var z1 := sin(t1 * 3.0 + fi) * 0.06
			var a := Vector3(x0, y0, z0)
			var b := Vector3(x1, y1, z1)
			var u0 := Vector2(0.5, t0)
			var u1 := Vector2(0.5, t1)
			st.set_uv(u0); st.add_vertex(a + Vector3(-w0, 0, 0))
			st.set_uv(u0); st.add_vertex(a + Vector3(w0, 0, 0))
			st.set_uv(u1); st.add_vertex(b + Vector3(w1, 0, 0))
			st.set_uv(u0); st.add_vertex(a + Vector3(-w0, 0, 0))
			st.set_uv(u1); st.add_vertex(b + Vector3(w1, 0, 0))
			st.set_uv(u1); st.add_vertex(b + Vector3(-w1, 0, 0))

			if k > 0:
				var sign_x := 1.0 if (i + k) % 2 == 0 else -1.0
				var reach := Vector3(sign_x * (0.15 + 0.06 * sin(fi + k)), -0.16, 0.08)
				_add_leaf(st, a, reach, Vector3(0.042, sign_x * 0.039, 0.0),
						Vector3.BACK * 0.04, 3, t0, t0 + 0.06)

	st.index()
	st.generate_normals()
	return st.commit()
