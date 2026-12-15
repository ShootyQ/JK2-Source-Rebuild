extends Node3D
class_name OasisEnvironmentBuilder

# Builds a Classic Desert Oasis scenic vista around any converted Canyon Oasis arena:
# - 360° inner canyon mountain walls & stepped desert mesas
# - Outer distant jagged mountain peaks fading into golden haze
# - Sculpted rim rock outcrops breaking up the 1997 flat roofline
# - Lush stylized desert oasis palm trees & shoreline fern/reed tufts
# Purely visual (zero collision) and lightweight for Intel UHD / OpenGL 3.3!


static func build(parent: Node3D, map_aabb: AABB, water_level_y: float, rock_shader: Shader) -> void:
	var root := Node3D.new()
	root.name = "OasisVista"
	parent.add_child(root)

	var center := map_aabb.get_center()
	var base_y: float = map_aabb.position.y - 12.0
	var rim_y: float = map_aabb.position.y + map_aabb.size.y
	var map_r: float = maxf(map_aabb.size.x, map_aabb.size.z) * 0.5

	# 1. Inner Towering Canyon Mountains & Mesas (right behind the playable rim!)
	var mat_inner := _make_mountain_mat(
		rock_shader,
		Color(0.68, 0.42, 0.26),
		Color(0.32, 0.16, 0.10),
		Color(0.80, 0.56, 0.36),
		0.055, 0.16, water_level_y
	)
	var inner_ring := _build_mountain_ring(
		Vector3(center.x, base_y, center.z),
		map_r * 1.06, map_r * 2.15,
		(rim_y - base_y) + 18.0, (rim_y - base_y) + 74.0,
		60, 17, mat_inner, true
	)
	inner_ring.name = "InnerCanyonMountains"
	root.add_child(inner_ring)

	# 2. Outer Distant Desert Mountain Range (sweeping sunlit silhouettes!)
	var mat_outer := _make_mountain_mat(
		rock_shader,
		Color(0.62, 0.36, 0.24),
		Color(0.30, 0.15, 0.12),
		Color(0.76, 0.50, 0.34),
		0.035, 0.10, -999.0
	)
	var outer_ring := _build_mountain_ring(
		Vector3(center.x, base_y - 10.0, center.z),
		map_r * 2.10, map_r * 4.40,
		(rim_y - base_y) + 52.0, (rim_y - base_y) + 155.0,
		68, 43, mat_outer, false
	)
	outer_ring.name = "OuterDesertPeaks"
	root.add_child(outer_ring)

	# 3. Sculpted Rim Rock Outcrops & Boulders (breaks up the flat 1997 wall tops!)
	var mat_outcrop := _make_mountain_mat(
		rock_shader,
		Color(0.70, 0.46, 0.28),
		Color(0.36, 0.20, 0.12),
		Color(0.82, 0.60, 0.40),
		0.10, 0.24, water_level_y
	)
	_spawn_rim_outcrops(root, center, map_aabb, rim_y, mat_outcrop)

	# 4. Lush Oasis Palm Trees perched along the sunlit canyon rim
	_spawn_oasis_palms(root, center, map_aabb, rim_y)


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


static func _ridge_height(angle: float, seed_val: int, min_h: float, max_h: float, mesa_style: bool) -> float:
	var s := float(seed_val)
	var n1 := sin(angle * 3.0 + s * 1.3) * 0.45 + 0.5
	var n2 := sin(angle * 7.0 - s * 2.1) * 0.30 + 0.5
	var n3 := cos(angle * 13.0 + s * 0.7) * 0.25 + 0.5
	var n4 := sin(angle * 21.0 + s * 3.9) * 0.15 + 0.5
	var h := clampf(n1 * 0.46 + n2 * 0.28 + n3 * 0.17 + n4 * 0.09, 0.0, 1.0)
	if mesa_style:
		# Terraced desert mesa plateaus with dramatic canyon notches
		h = clampf(pow(h, 0.85), 0.0, 1.0)
		if h > 0.55 and h < 0.78:
			h = lerpf(h, 0.68, 0.55)
	else:
		# Sharper dramatic desert mountain peaks
		h = pow(h, 1.15)
	return lerpf(min_h, max_h, h)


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

	# 4 radial profile bands: inner skirt -> steep lower cliff -> jagged peak ridge -> outer back-slope
	var rings := 4
	var grid: Array = []
	for ring_i in range(rings):
		var row: Array[Vector3] = []
		var t_rad := float(ring_i) / float(rings - 1)
		for i in range(segs + 1):
			var ang := (float(i) / float(segs)) * TAU
			var peak_h := _ridge_height(ang, seed_val, min_h, max_h, mesa_style)
			var r_jitter := sin(ang * 11.0 + float(seed_val)) * (r_outer - r_inner) * 0.08
			var rad: float = lerpf(r_inner, r_outer, t_rad) + r_jitter * (1.0 - absf(t_rad - 0.5) * 1.4)
			var y: float = 0.0
			if ring_i == 0:
				y = 0.0
			elif ring_i == 1:
				y = peak_h * (0.62 + 0.12 * sin(ang * 9.0 + float(seed_val)))
				rad = lerpf(r_inner, r_outer, 0.26) + r_jitter * 0.5
			elif ring_i == 2:
				y = peak_h
				rad = lerpf(r_inner, r_outer, 0.56) + r_jitter
			else:
				y = peak_h * 0.25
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


static func _spawn_rim_outcrops(parent: Node3D, center: Vector3, map_aabb: AABB, rim_y: float, mat: Material) -> void:
	# Place sculpted outcrops cleanly OUTSIDE the playable rim (seated deep into the mountain skirt so none ever float!)
	var map_r := maxf(map_aabb.size.x, map_aabb.size.z) * 0.5
	var rock_mesh := _make_jagged_rock_mesh()

	for i in range(20):
		var ang := (float(i) / 20.0) * TAU + 0.17
		var dist := map_r * (1.22 + fmod(float(i) * 0.13, 0.18))
		var rx := dist * cos(ang)
		var rz := dist * sin(ang)
		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		rock.material_override = mat
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sx := 9.0 + fmod(float(i) * 3.7, 9.0)
		var sy := 14.0 + fmod(float(i) * 5.3, 18.0)
		var sz := 8.5 + fmod(float(i) * 2.9, 8.0)
		rock.scale = Vector3(sx, sy, sz)
		rock.rotation = Vector3(sin(float(i)) * 0.08, ang + float(i) * 0.7, cos(float(i)) * 0.08)
		# Seat deeply below rim_y so base is anchored in the mountain slope, never floating!
		rock.position = Vector3(center.x + rx, rim_y - sy * 0.45, center.z + rz)
		parent.add_child(rock)


static func _make_jagged_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pt := Vector3(0.08, 1.0, -0.05)

	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU
		var r1 := 0.95 + 0.25 * sin(float(i) * 2.3)
		var r2 := 0.62 + 0.22 * cos(float(i) * 3.1)
		var h2 := 0.55 + 0.18 * sin(float(i) * 1.9)
		base_pts.append(Vector3(cos(a) * r1, -0.8, sin(a) * r1))
		mid_pts.append(Vector3(cos(a + 0.18) * r2, h2, sin(a + 0.18) * r2))

	for i in range(sides):
		var nxt := (i + 1) % sides
		# Lower wall
		st.add_vertex(base_pts[i])
		st.add_vertex(mid_pts[i])
		st.add_vertex(base_pts[nxt])
		st.add_vertex(base_pts[nxt])
		st.add_vertex(mid_pts[i])
		st.add_vertex(mid_pts[nxt])
		# Upper spire cap
		st.add_vertex(mid_pts[i])
		st.add_vertex(top_pt)
		st.add_vertex(mid_pts[nxt])

	st.generate_normals()
	return st.commit()


static func _spawn_oasis_palms(parent: Node3D, center: Vector3, map_aabb: AABB, rim_y: float) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.30, 0.19)
	trunk_mat.roughness = 0.94

	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.22, 0.44, 0.16)
	frond_mat.roughness = 0.78
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var map_r := maxf(map_aabb.size.x, map_aabb.size.z) * 0.5

	# Place 10 desert palms rooted outside the canyon rim with fronds peeking over the ridge
	for i in range(10):
		var ang := (float(i) / 10.0) * TAU + 0.35
		var dist := map_r * (1.12 + fmod(float(i) * 0.11, 0.12))
		var px := center.x + cos(ang) * dist
		var pz := center.z + sin(ang) * dist
		var h := 8.0 + fmod(float(i) * 2.1, 4.5)

		var palm := _build_palm_tree(h, trunk_mat, frond_mat)
		palm.position = Vector3(px, rim_y - 2.2, pz)
		palm.look_at_from_position(palm.position, Vector3(center.x, rim_y, center.z), Vector3.UP)
		parent.add_child(palm)


static func _build_palm_tree(height: float, trunk_mat: Material, frond_mat: Material) -> Node3D:
	var tree := Node3D.new()
	var segs := 6
	var cur_pos := Vector3.ZERO

	# Curved segmented trunk
	for s in range(segs):
		var t := float(s) / float(segs)
		var seg_h := height / float(segs)
		var cyl := CylinderMesh.new()
		cyl.top_radius = lerpf(0.24, 0.11, t + 1.0 / float(segs))
		cyl.bottom_radius = lerpf(0.28, 0.13, t)
		cyl.height = seg_h * 1.08
		cyl.radial_segments = 6

		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = trunk_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var lean := (t * t) * 1.4
		var next_pos := Vector3(0.0, (t + 1.0 / float(segs)) * height, -lean)
		mi.position = (cur_pos + next_pos) * 0.5
		mi.rotation.x = -t * 0.38
		tree.add_child(mi)
		cur_pos = next_pos

	# Crown of 8 arching palm fronds
	var frond_mesh := _make_frond_mesh()
	for f in range(8):
		var fang := (float(f) / 8.0) * TAU
		var frond := MeshInstance3D.new()
		frond.mesh = frond_mesh
		frond.material_override = frond_mat
		frond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frond.position = cur_pos + Vector3(0.0, -0.1, 0.0)
		frond.rotation = Vector3(0.18 + fmod(float(f) * 0.13, 0.25), fang, 0.0)
		var fscale := 0.85 + fmod(float(f) * 0.19, 0.35)
		frond.scale = Vector3(fscale, fscale, fscale)
		tree.add_child(frond)

	return tree


static func _make_frond_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 4 arched diamond segments forming a graceful drooping palm leaf
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.42, 1.05),
		Vector3(0.0, 0.48, 2.25),
		Vector3(0.0, 0.12, 3.35),
		Vector3(0.0, -0.65, 4.15),
	]
	var widths: Array[float] = [0.08, 0.55, 0.68, 0.42, 0.02]
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var wa := widths[i]
		var wb := widths[i + 1]
		var al := a + Vector3(-wa, -wa * 0.22, 0.0)
		var ar := a + Vector3(wa, -wa * 0.22, 0.0)
		var bl := b + Vector3(-wb, -wb * 0.22, 0.0)
		var br := b + Vector3(wb, -wb * 0.22, 0.0)
		# Left blade
		st.add_vertex(a)
		st.add_vertex(al)
		st.add_vertex(b)
		st.add_vertex(b)
		st.add_vertex(al)
		st.add_vertex(bl)
		# Right blade
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(ar)
		st.add_vertex(b)
		st.add_vertex(br)
		st.add_vertex(ar)

	st.generate_normals()
	return st.commit()
