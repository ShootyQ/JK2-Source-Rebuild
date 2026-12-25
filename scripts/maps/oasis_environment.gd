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
		70.0, 260.0, 0.28
	)
	var inner_ring := _build_mountain_ring(
		Vector3(center.x, base_y, center.z),
		diag_r * 1.12, diag_r * 2.35,
		(rim_y - base_y) + 3.0, (rim_y - base_y) + minf(68.0, diag_r * 0.74),
		512, 17, mat_inner, true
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
		95.0, 320.0, 0.55
	)
	var outer_ring := _build_mountain_ring(
		Vector3(center.x, base_y - 12.0, center.z),
		diag_r * 2.40, diag_r * 5.20,
		(rim_y - base_y) + 14.0 + diag_r * 0.34, (rim_y - base_y) + 14.0 + diag_r * 1.92,
		448, 43, mat_outer, false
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


# Sample around a circle so the noise is continuous through the closing seam.
# Slow changes across the radius keep each buttress connected to its crest.
static func _ridge_profile(noise: FastNoiseLite, direction: Vector2, t: float, mesa: bool) -> Vector2:
	var broad := noise.get_noise_2dv(direction * (1.85 + t * 0.22))
	var folded := noise.get_noise_2dv(direction * (6.2 + t * 0.85))
	var cut := noise.get_noise_2dv(direction * (29.0 + t * 2.6))
	var ridge := clampf(0.44 + broad * 0.43 + folded * 0.085, 0.0, 1.0)
	var crest := 0.56 + broad * 0.09 + folded * 0.045
	var rise: float
	if mesa:
		# A shallow scree fan, two steep risers and a chipped cap.
		rise = 0.42 * smoothstep(0.0, crest, t)
		rise += 0.21 * smoothstep(crest - 0.30, crest - 0.18, t)
		rise += 0.37 * smoothstep(crest - 0.12, crest - 0.025, t)
		ridge = 0.16 * ridge + 0.33 * smoothstep(0.16, 0.38, ridge) + 0.38 * smoothstep(0.47, 0.65, ridge)
	else:
		rise = smoothstep(0.0, crest, t)
		ridge = ridge * 0.76 + (1.0 - absf(folded)) * 0.19
	rise *= 1.0 - smoothstep(crest + 0.025, 1.0, t)
	return Vector2(rise, clampf(ridge + cut * 0.032, 0.0, 1.0))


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
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var rings := 21 if mesa_style else 15
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var direction := Vector2.from_angle(TAU * i / segs)
		var warp := noise.get_noise_2dv(direction * 4.2) * 0.075
		for j in rings:
			var t := float(j) / (rings - 1)
			# Zero at both boundaries. The derivative stays positive so rows never fold.
			var radius := lerpf(r_inner, r_outer, t + warp * sin(PI * t))
			var profile := _ridge_profile(noise, direction, t, mesa_style)
			var height := profile.x * lerpf(min_h, max_h, profile.y)
			st.add_vertex(Vector3(direction.x * radius, height, direction.y * radius))

	# Reuse both sides of the seam for smooth normals and a closed skyline.
	for i in segs:
		for j in rings - 1:
			var a := i * rings + j
			var b := ((i + 1) % segs) * rings + j
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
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
	frond_mat.set_shader_parameter("sway_amount", 0.34)
	frond_mat.set_shader_parameter("sway_speed", 0.83)
	var crown := _make_palm_crown()

	# Place 14 desert palms in small natural clusters outside the full diagonal rim
	for i in range(14):
		var ang := (float(i) / 14.0) * TAU + 0.25 + sin(float(i) * 3.1) * 0.12
		var dist := diag_r * (1.06 + fmod(float(i) * 0.09, 0.14))
		var px := center.x + cos(ang) * dist
		var pz := center.z + sin(ang) * dist
		var h := 9.0 + fmod(float(i) * 2.3, 5.5)

		var palm := _build_palm_tree(h, trunk_mat, frond_mat, crown)
		palm.position = Vector3(px, rim_y - 2.5, pz)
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
		cyl.top_radius = lerpf(0.24, 0.11, t + 1.0 / float(segs))
		cyl.bottom_radius = lerpf(0.28, 0.13, t)
		cyl.height = seg_h * 1.08
		cyl.radial_segments = 6
		cyl.rings = 0  # Each trunk segment has straight sides.

		var lean := (t * t) * 1.5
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
	leaves.position = cur_pos - Vector3.UP * 0.1
	leaves.rotation.y = height * 1.8
	leaves.extra_cull_margin = 0.45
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
		placements: Array[Transform3D]) -> void:
	if placements.is_empty():
		return
	# Keep small pools together. Split large banks so a glimpse of one corner
	# doesn't submit all the rocks and vegetation on the other shores.
	var bounds := AABB(placements[0].origin, Vector3.ZERO)
	for placement in placements:
		bounds = bounds.expand(placement.origin)
	if bounds.get_longest_axis_size() <= 24.0:
		_scatter_batch(parent, label, mesh, material, placements)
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
		_scatter_batch(parent, "%s_%d_%d" % [label, key.x, key.y], mesh, material, cells[key])


static func _scatter_batch(parent: Node3D, label: String, mesh: Mesh, material: Material,
		placements: Array[Transform3D]) -> void:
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
	scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scatter.extra_cull_margin = 0.15
	parent.add_child(scatter)


static func dress_shoreline(
	parent: Node3D,
	min_xz: Vector2,
	max_xz: Vector2,
	surface_y: float,
	rock_shader: Shader,
	faces = null,
	cluster_tris: Array = [],
	_water_mat: Material = null
) -> void:
	var shore_root := Node3D.new()
	shore_root.name = "OasisShoreline"
	parent.add_child(shore_root)

	# Trace every real water-to-land shoreline chain once at 0.36m resolution
	var fine_loops: Array = _sample_cluster_loops(min_xz, max_xz, 0.36, cluster_tris)

	# 1. Irregular, gently SLOPED sandy beach bank traced along EVERY real water boundary
	# (including narrow channels & inner arms!), completely burying the straight 1997 water edge
	# and sloping smoothly down into the feathered transparent water!
	var bank_mat := _make_mountain_mat(
		rock_shader,
		Color(0.84, 0.70, 0.50),
		Color(0.46, 0.34, 0.22),
		Color(0.92, 0.80, 0.60),
		0.36, 0.24, surface_y
	)
	bank_mat.set_shader_parameter("shore_bank", true)
	var bank_mesh := build_sloped_bank(min_xz, max_xz, surface_y, 0.035, faces, cluster_tris, fine_loops)
	var bank_inst := MeshInstance3D.new()
	bank_inst.name = "SlopedSandyBank"
	bank_inst.mesh = bank_mesh
	bank_inst.material_override = bank_mat
	bank_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore_root.add_child(bank_inst)
	if bank_mesh != null and bank_mesh.get_surface_count() > 0:
		bank_inst.create_trimesh_collision()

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

	# Place low, natural rock clusters & swaying foliage along EVERY traced shoreline chain!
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
	var edge_pts: Array = []
	for chain_entry in fine_loops:
		var cdict: Dictionary = chain_entry
		var csamples: Array = cdict["samples"]
		for si in range(0, csamples.size(), 4):
			edge_pts.append(csamples[si])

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
				pos.y = surface_y + 0.035
				var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
				pebbles.append(Transform3D(basis.scaled_local(Vector3(1.2, 0.54, 0.85) * radius), pos))

		# Low river stones nestled along the curving wet bank (kept low <= 0.24m so you walk right over them!)
		if cluster_val > 0.30:
			var sx := 0.45 + fmod(absf(sin(seed_f * 3.1)) * 0.9, 0.75)
			var sy := 0.12 + fmod(absf(cos(seed_f * 2.7)) * 0.18, 0.16)
			var sz := 0.42 + fmod(absf(sin(seed_f * 4.3)) * 0.85, 0.70)
			var rotation := Basis.from_euler(Vector3(sin(seed_f) * 0.10, seed_f * 1.7, cos(seed_f) * 0.10))
			var pos := Vector3(pt.x, surface_y + 0.02, pt.z) + out_dir * 0.34
			var stones := stones_a if idx % 2 == 0 else stones_b
			stones.append(Transform3D(rotation.scaled_local(Vector3(sx, sy, sz)), pos))

		# Flush weathered sandstone stepping stones scattered across the open sandy basin (zero trip hazard!)
		if cluster_val > 0.40:
			var fsx := 0.65 + fmod(absf(sin(seed_f * 1.9)), 0.85)
			var fsz := 0.52 + fmod(absf(cos(seed_f * 2.3)), 0.75)
			var rotation := Basis(Vector3.UP, seed_f * 2.9)
			var bank_dist := 1.85 + fmod(absf(sin(seed_f * 3.7)) * 3.2, 3.0)
			var pos := Vector3(pt.x, surface_y + 0.02, pt.z) + out_dir * bank_dist + Vector3(cos(seed_f) * 0.5, 0.0, sin(seed_f) * 0.5)
			if faces != null:
				var fy: float = faces.sample_floor_y(Vector2(pos.x, pos.z), surface_y, 1.55)
				if fy > -1e8:
					pos.y = fy + 0.018
			flags.append(Transform3D(rotation.scaled_local(Vector3(fsx, 0.045, fsz)), pos))

		# Leave clear pockets between groups. Shorter plants flank the main clump.
		if cluster_val > 0.56:
			var along := out_dir.cross(Vector3.UP)
			for j in plant_rng.randi_range(2, 4):
				var scale := plant_scale * plant_rng.randf_range(0.76, 1.12)
				var pos := Vector3(pt.x, surface_y + 0.04, pt.z)
				if j > 0:
					scale *= plant_rng.randf_range(0.42, 0.74)
					pos += along * plant_rng.randf_range(-0.68, 0.68) * plant_scale
				var broad := j == 0 and plant_rng.randf() < 0.44
				pos += out_dir * (0.62 if broad else plant_rng.randf_range(0.22, 0.54))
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


static func _point_in_water_tris(pt: Vector2, cluster_tris: Array) -> bool:
	for wt in cluster_tris:
		var mn: Vector2 = wt["min_xz"]
		var mx: Vector2 = wt["max_xz"]
		if pt.x < mn.x - 0.01 or pt.x > mx.x + 0.01 or pt.y < mn.y - 0.01 or pt.y > mx.y + 0.01:
			continue
		var fp: PackedVector2Array = wt["footprint"]
		if fp.size() >= 3 and Geometry2D.is_point_in_polygon(pt, fp):
			return true
	return false


static func _pop_near_seg(pt: Vector2, buckets: Dictionary, pts: PackedVector2Array, used: PackedByteArray) -> int:
	var cell := Vector2i(roundi(pt.x * 5.0), roundi(pt.y * 5.0))
	var best_idx: int = -1
	var best_d2: float = 0.04
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var key := Vector2i(cell.x + dx, cell.y + dy)
			if not buckets.has(key):
				continue
			var list: Array = buckets[key]
			for idx_var in list:
				var idx: int = int(idx_var)
				if used[idx] != 0:
					continue
				var d2: float = pts[idx].distance_squared_to(pt)
				if d2 <= best_d2:
					best_d2 = d2
					best_idx = idx
	return best_idx


# Extract true dry-shoreline chains from the actual water triangles, skipping internal
# JK sector adjoins & T-junction seams in O(N) using Geometry2D.is_point_in_triangle!
static func _extract_water_chains(cluster_tris: Array) -> Array:
	if cluster_tris.is_empty():
		return []
	var segs_a := PackedVector2Array()
	var segs_b := PackedVector2Array()

	for wt in cluster_tris:
		var fp: PackedVector2Array = wt["footprint"]
		if fp.size() < 3:
			continue
		var p0: Vector2 = fp[0]
		var p1: Vector2 = fp[1]
		var p2: Vector2 = fp[2]
		var cross2: float = (p1.x - p0.x) * (p2.y - p0.y) - (p1.y - p0.y) * (p2.x - p0.x)
		if absf(cross2) < 1e-5:
			continue
		if cross2 < 0.0:
			var tmp: Vector2 = p1
			p1 = p2
			p2 = tmp
		for e in range(3):
			var a: Vector2 = p0 if e == 0 else (p1 if e == 1 else p2)
			var b: Vector2 = p1 if e == 0 else (p2 if e == 1 else p0)
			var edge_v: Vector2 = b - a
			var edge_len: float = edge_v.length()
			if edge_len < 0.05:
				continue
			var out_n := Vector2(edge_v.y, -edge_v.x) / edge_len
			# Split at ~0.55m so partial T-junction adjoins keep their dry half and skip their wet half!
			var splits: int = maxi(1, ceili(edge_len / 0.55))
			for s in range(splits):
				var sa: Vector2 = a.lerp(b, float(s) / float(splits))
				var sb: Vector2 = a.lerp(b, float(s + 1) / float(splits))
				var mid: Vector2 = (sa + sb) * 0.5
				if _point_in_water_tris(mid + out_n * 0.14, cluster_tris):
					continue
				segs_a.append(sa)
				segs_b.append(sb)

	var m_count: int = segs_a.size()
	if m_count < 3:
		return []

	var start_buckets: Dictionary = {}
	var end_buckets: Dictionary = {}
	for i in range(m_count):
		var ka := Vector2i(roundi(segs_a[i].x * 5.0), roundi(segs_a[i].y * 5.0))
		if not start_buckets.has(ka):
			start_buckets[ka] = []
		(start_buckets[ka] as Array).append(i)
		var kb := Vector2i(roundi(segs_b[i].x * 5.0), roundi(segs_b[i].y * 5.0))
		if not end_buckets.has(kb):
			end_buckets[kb] = []
		(end_buckets[kb] as Array).append(i)

	var used := PackedByteArray()
	used.resize(m_count)
	var chains: Array = []

	for seed_i in range(m_count):
		if used[seed_i] != 0:
			continue
		used[seed_i] = 1
		var fwd := PackedVector2Array()
		fwd.append(segs_a[seed_i])
		fwd.append(segs_b[seed_i])

		var guard: int = 0
		while guard < m_count:
			guard += 1
			var tail: Vector2 = fwd[fwd.size() - 1]
			if fwd.size() >= 4 and tail.distance_squared_to(fwd[0]) <= 0.0625:
				break
			var nxt: int = _pop_near_seg(tail, start_buckets, segs_a, used)
			if nxt < 0:
				break
			used[nxt] = 1
			fwd.append(segs_b[nxt])

		var is_closed: bool = fwd.size() >= 4 and fwd[0].distance_squared_to(fwd[fwd.size() - 1]) <= 0.0625
		var pre := PackedVector2Array()
		if not is_closed:
			var cur_head: Vector2 = fwd[0]
			var bguard: int = 0
			while bguard < m_count:
				bguard += 1
				var prev_seg: int = _pop_near_seg(cur_head, end_buckets, segs_b, used)
				if prev_seg < 0:
					break
				used[prev_seg] = 1
				cur_head = segs_a[prev_seg]
				pre.append(cur_head)

		var full := PackedVector2Array()
		for bi in range(pre.size() - 1, -1, -1):
			full.append(pre[bi])
		for fi in range(fwd.size()):
			full.append(fwd[fi])

		is_closed = full.size() >= 4 and full[0].distance_squared_to(full[full.size() - 1]) <= 0.09
		if is_closed:
			full.resize(full.size() - 1)
		if full.size() >= 4:
			chains.append({"closed": is_closed, "points": full})

	return chains


# Sample every shoreline chain at `step` intervals, round 90-degree corners into smooth bends,
# probe true local water width, and carve asymmetric meandering bays & sandy peninsulas!
static func _sample_cluster_loops(min_xz: Vector2, max_xz: Vector2, step: float, cluster_tris: Array = []) -> Array:
	var raw_chains: Array = _extract_water_chains(cluster_tris)
	if raw_chains.is_empty():
		return [{"closed": true, "samples": _sample_pool_perimeter(min_xz, max_xz, step)}]

	var result_loops: Array = []
	for chain_var in raw_chains:
		var cdict: Dictionary = chain_var
		var is_closed: bool = bool(cdict["closed"])
		var poly: PackedVector2Array = cdict["points"]
		var n_pts: int = poly.size()
		if n_pts < 4:
			continue

		var dense_p := PackedVector2Array()
		var dense_n := PackedVector2Array()
		var edge_limit: int = n_pts if is_closed else (n_pts - 1)
		for i in range(edge_limit):
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % n_pts]
			var seg: Vector2 = b - a
			var seg_len: float = seg.length()
			if seg_len < 0.02:
				continue
			var out_n: Vector2 = Vector2(seg.y, -seg.x) / seg_len
			var divs: int = maxi(1, ceili(seg_len / step))
			for d in range(divs):
				dense_p.append(a.lerp(b, float(d) / float(divs)))
				dense_n.append(out_n)
			if not is_closed and i == edge_limit - 1:
				dense_p.append(b)
				dense_n.append(out_n)

		var count: int = dense_p.size()
		if count < 4:
			continue

		# Smooth 90-degree corners into natural flowing bends
		var round_passes: int = maxi(3, roundi(1.6 / maxf(step, 0.2)))
		for _rp in range(round_passes):
			var next_p := PackedVector2Array()
			var next_n := PackedVector2Array()
			next_p.resize(count)
			next_n.resize(count)
			for i in range(count):
				if not is_closed and (i == 0 or i == count - 1):
					next_p[i] = dense_p[i]
					next_n[i] = dense_n[i]
					continue
				var pi: int = (i - 1 + count) % count
				var ni: int = (i + 1) % count
				next_p[i] = dense_p[pi] * 0.25 + dense_p[i] * 0.50 + dense_p[ni] * 0.25
				var nn: Vector2 = dense_n[pi] * 0.25 + dense_n[i] * 0.50 + dense_n[ni] * 0.25
				next_n[i] = nn.normalized() if nn.length_squared() > 1e-5 else dense_n[i]
			dense_p = next_p
			dense_n = next_n

		var loop_samples: Array = []
		for i in range(count):
			var p: Vector2 = dense_p[i]
			var out_n: Vector2 = dense_n[i]
			var inward_n: Vector2 = -out_n
			var across_w: float = 8.5
			for d_probe in [0.9, 1.6, 2.4, 3.4, 4.8, 6.5, 8.2]:
				var dp: float = float(d_probe)
				if not _point_in_water_tris(p + inward_n * dp, cluster_tris):
					across_w = maxf(1.2, dp - 0.30)
					break

			# Asymmetric meandering wave: offset phase by bank normal so opposite sides of a straight
			# channel bow in and out together like a real winding oasis stream (never straight, never pinched)!
			var dir_phase: float = out_n.x * 1.15 + out_n.y * 1.45
			var lobe: float = sin(p.x * 0.35 + p.y * 0.26 + dir_phase) * 0.58 + cos(p.y * 0.56 - p.x * 0.42 - dir_phase * 0.7) * 0.28
			var ripple: float = sin(p.x * 1.25 + p.y * 1.42) * 0.14
			var wave01: float = clampf((lobe + ripple) * 0.5 + 0.5, 0.0, 1.0)
			# Keep inset subtle (0.08..0.14*width) so the straight 1997 edge stays hidden while
			# keeping the swimming channel wide open for easy dive-in and swim-out on both sides!
			var min_in: float = 0.08
			var max_in: float = clampf(across_w * 0.14, 0.32, 1.35)
			if not is_closed:
				var end_fade: float = minf(float(i) / 3.0, float(count - 1 - i) / 3.0)
				wave01 *= clampf(end_fade, 0.0, 1.0)
			var inset: float = lerpf(min_in, max_in, wave01)
			var edge: Vector2 = p - out_n * inset
			loop_samples.append({
				"pos": Vector3(edge.x, 0.0, edge.y),
				"raw_pos": Vector3(p.x, 0.0, p.y),
				"out": Vector3(out_n.x, 0.0, out_n.y),
				"inset": inset,
				"width": across_w,
			})
		result_loops.append({"closed": is_closed, "samples": loop_samples})

	if result_loops.is_empty():
		return [{"closed": true, "samples": _sample_pool_perimeter(min_xz, max_xz, step)}]
	return result_loops


# Sample straight sides and circular corners at even intervals (fallback when no water_tris provided).
static func _sample_pool_perimeter(min_xz: Vector2, max_xz: Vector2, step: float) -> Array:
	var half := (max_xz - min_xz) * 0.5
	var center := min_xz + half
	var min_half := minf(half.x, half.y)
	var radius := minf(3.8, min_half * 0.86)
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
			pts.append(_bank_sample(base, normal, radius, min_half))
		var arc_steps := maxi(4, ceili(PI * 0.5 * radius / step))
		for i in range(arc_steps):
			var radial := Vector2.from_angle(angle + PI * 0.5 * i / arc_steps)
			pts.append(_bank_sample(corner, radial, radius, min_half))
	return pts


static func _bank_sample(base: Vector2, normal: Vector2, radius: float, min_half: float = 2.8) -> Dictionary:
	var p := base + normal * radius
	var lobe := sin(p.x * 0.31 + p.y * 0.19 + 0.7) * 0.54 + cos(p.y * 0.52 - p.x * 0.41 + 1.3) * 0.32
	var ripple := sin(p.x * 1.35 + p.y * 1.55) * 0.14
	var wave01 := clampf((lobe + ripple) * 0.5 + 0.5, 0.0, 1.0)
	var max_inset := clampf(min_half * 0.28, 0.32, 1.35)
	var inset := lerpf(0.08, max_inset, wave01)
	var edge := p - normal * inset
	return {
		"pos": Vector3(edge.x, 0.0, edge.y),
		"raw_pos": Vector3(p.x, 0.0, p.y),
		"out": Vector3(normal.x, 0.0, normal.y),
		"inset": inset,
		"width": min_half * 2.0,
	}


static func build_sloped_bank(
	min_xz: Vector2,
	max_xz: Vector2,
	surface_y: float,
	height: float = 0.035,
	faces = null,
	cluster_tris: Array = [],
	precomputed_loops: Array = []
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loops: Array = precomputed_loops if not precomputed_loops.is_empty() else _sample_cluster_loops(min_xz, max_xz, 0.36, cluster_tris)
	var size := max_xz - min_xz
	var global_min_half := minf(size.x, size.y) * 0.5
	var base_idx: int = 0

	for chain_var in loops:
		var cdict: Dictionary = chain_var
		var is_closed: bool = bool(cdict["closed"])
		var samples: Array = cdict["samples"]
		var count: int = samples.size()
		if count < 4:
			continue

		# Sample the REAL canyon floor / hill height inland of the old straight 90-degree pit wall!
		var rim_ys := PackedFloat32Array()
		rim_ys.resize(count)
		var inland_reaches := PackedFloat32Array()
		inland_reaches.resize(count)
		for i in range(count):
			var s: Dictionary = samples[i]
			var raw_p: Vector3 = s["raw_pos"]
			var outward: Vector3 = s["out"]
			var inland: float = 1.75 + 0.30 * sin(raw_p.x * 0.95 + raw_p.z * 0.82)
			inland_reaches[i] = inland
			var rim_xz := Vector2(raw_p.x + outward.x * inland, raw_p.z + outward.z * inland)
			var fallback_y: float = surface_y + height + 0.28
			if faces != null:
				var gy: float = faces.sample_floor_y(rim_xz, surface_y, 1.85)
				if gy > -1e8:
					rim_ys[i] = maxf(gy + 0.03, surface_y + 0.16)
				else:
					rim_ys[i] = fallback_y
			else:
				rim_ys[i] = fallback_y

		# Smooth rim heights along the chain so the draped beach flows seamlessly over hills & corners
		for _pass in range(3):
			var smoothed := PackedFloat32Array()
			smoothed.resize(count)
			for i in range(count):
				if not is_closed and (i == 0 or i == count - 1):
					smoothed[i] = rim_ys[i]
					continue
				var prev_i: int = (i - 1 + count) % count
				var next_i: int = (i + 1) % count
				smoothed[i] = rim_ys[prev_i] * 0.25 + rim_ys[i] * 0.50 + rim_ys[next_i] * 0.25
			rim_ys = smoothed

		for i in range(count):
			var sample: Dictionary = samples[i]
			var p: Vector3 = sample["pos"]
			var raw_p: Vector3 = sample["raw_pos"]
			var outward: Vector3 = sample["out"]
			var inset: float = float(sample["inset"])
			var loc_half: float = minf(float(sample["width"]) * 0.5, global_min_half)
			var shallow_w: float = clampf(loc_half * 0.20, 0.28, 0.85)
			var deep_w: float = shallow_w + clampf(loc_half * 0.14, 0.22, 0.55)
			var inland: float = inland_reaches[i]
			var rim_dist: float = inset + inland
			var rim_x: float = raw_p.x + outward.x * inland
			var rim_z: float = raw_p.z + outward.z * inland
			var ground_y: float = rim_ys[i]

			# Monotonic 7-ring walkable beach slope:
			# Ring 2 sits directly over `raw_p` (the old straight 1997 edge) at >= +0.16..0.42m ABOVE water
			# so the straight WaterMesh edge underneath is 100% buried, then slopes smoothly through
			# upper wet sand (Ring 3) to the meandering waterline `p` (Ring 4) and shallow sandbar (Ring 5)!
			var over_wall_y: float = maxf(lerpf(surface_y + 0.11, ground_y, 0.54), surface_y + 0.15 + inset * 0.09)
			var beach_dist: float = inset * 0.38
			var beach_y: float = maxf(lerpf(surface_y + 0.05, over_wall_y, 0.42), surface_y + 0.075)

			st.set_uv(Vector2(rim_dist + 0.85, 0.0))
			st.add_vertex(Vector3(rim_x + outward.x * 0.85, ground_y - 0.16, rim_z + outward.z * 0.85))
			st.set_uv(Vector2(rim_dist, 0.0))
			st.add_vertex(Vector3(rim_x, ground_y + 0.025, rim_z))
			st.set_uv(Vector2(inset, 0.0))
			st.add_vertex(Vector3(raw_p.x, over_wall_y, raw_p.z))
			st.set_uv(Vector2(beach_dist, 0.0))
			st.add_vertex(Vector3(p.x + outward.x * beach_dist, beach_y, p.z + outward.z * beach_dist))
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(Vector3(p.x, surface_y + 0.004, p.z))
			st.set_uv(Vector2(-shallow_w, 0.0))
			st.add_vertex(Vector3(p.x - outward.x * shallow_w, surface_y - 0.24, p.z - outward.z * shallow_w))
			st.set_uv(Vector2(-deep_w, 0.0))
			st.add_vertex(Vector3(p.x - outward.x * deep_w, surface_y - 1.35, p.z - outward.z * deep_w))

		var seg_count: int = count if is_closed else (count - 1)
		for i in range(seg_count):
			var next: int = (i + 1) % count
			for band in range(6):
				var a: int = base_idx + i * 7 + band
				var b: int = base_idx + next * 7 + band
				for index in [a, b, a + 1, b, b + 1, a + 1]:
					st.add_index(index)
		base_idx += count * 7

	if base_idx == 0:
		return ArrayMesh.new()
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


static func _make_low_grass_mesh() -> ArrayMesh:
	# Compact ankle-high green grass clump (0.16-0.27m tall) for rolling bottom oasis meadows.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var ang := float(i) * 2.39996
		var dir := Vector3.FORWARD.rotated(Vector3.UP, ang)
		var radial := 0.03 + 0.13 * (float(i % 4) / 3.0)
		var root := dir * radial
		var reach := dir * (0.13 + 0.08 * sin(float(i) * 1.9))
		reach.y = 0.16 + 0.10 * (0.5 + 0.5 * cos(float(i) * 2.3))
		_add_leaf(st, root, reach, dir.cross(Vector3.UP) * 0.022,
				Vector3.UP * 0.075, 3)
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
