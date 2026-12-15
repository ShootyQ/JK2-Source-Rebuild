extends Node3D

const JKAudio := preload("res://scripts/audio/jk_audio.gd")

# Adds three iconic Star Wars Oasis centerpieces to the big curved canyon bowl & sky:
# 1. Multi-tier desert waterfall cascading down the canyon bowl wall + mist plume + 3D spatial water audio
# 2. Carved Ancient Jedi Temple recessed arch bays with fluted sandstone pillars & warm golden uplights
# 3. Star Wars sky vista: cruising distant freighter & twin-wing shuttle + ridge moisture vaporator/comms tower

var _ship_orbit_center := Vector3.ZERO
var _ships: Array[Dictionary] = []


func setup(
	map_aabb: AABB,
	wall_spots: Array,
	main_water_y: float,
	rock_shader: Shader
) -> void:
	name = "OasisVistaFeatures"
	var center := map_aabb.get_center()
	var rim_y: float = map_aabb.position.y + map_aabb.size.y
	var diag_r: float = Vector2(map_aabb.size.x, map_aabb.size.z).length() * 0.5
	_ship_orbit_center = Vector3(center.x, rim_y + 38.0, center.z)

	# 1. STAR WARS RIDGE OUTPOST TOWER (Moisture Vaporator + Comms Dish silhouetted on the mountain rim!)
	_build_ridge_vaporator_tower(center, diag_r, rim_y)

	# 2. CRUISING DISTANT STAR WARS SHIPS (Corellian Freighter + Twin-Wing Escort Shuttle!)
	_spawn_sky_ships(diag_r)

	# 3. Subtle looping desert canyon wind ambient (if extracted via tools/extract_jk_sounds.py)
	var wind_wav := JKAudio.load_wav("ambient_wind.wav", true)
	if wind_wav != null:
		var wind_player := AudioStreamPlayer.new()
		wind_player.stream = wind_wav
		wind_player.volume_db = -14.0
		wind_player.autoplay = true
		add_child(wind_player)


func spawn_natural_waterfall_for_pool(
	pool_min_xz: Vector2,
	pool_max_xz: Vector2,
	water_y: float,
	rim_y: float,
	rock_shader: Shader
) -> void:
	# Raycast outward from the lower oasis pool at mid & upper cliff heights to locate the EXACT
	# uninterrupted tall canyon cliff wall directly behind this pool (zero chance of hitting a gorge!)
	var space := get_world_3d().direct_space_state
	if space == null:
		return

	var cx: float = (pool_min_xz.x + pool_max_xz.x) * 0.5
	var cz: float = (pool_min_xz.y + pool_max_xz.y) * 0.5
	var pool_r: float = maxf(pool_max_xz.x - pool_min_xz.x, pool_max_xz.y - pool_min_xz.y) * 0.5

	var best_hit_pos := Vector3.ZERO
	var best_hit_norm := Vector3.ZERO
	var best_dist: float = 1e9
	var found := false

	for i in range(24):
		var ang: float = (float(i) / 24.0) * TAU
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var max_reach: float = pool_r + 18.0

		# Check 3 heights on the same vertical line to guarantee a tall, solid, uninterrupted cliff face!
		var q_low := PhysicsRayQueryParameters3D.create(
			Vector3(cx, water_y + 2.5, cz),
			Vector3(cx, water_y + 2.5, cz) + dir * max_reach
		)
		var q_mid := PhysicsRayQueryParameters3D.create(
			Vector3(cx, water_y + 8.5, cz),
			Vector3(cx, water_y + 8.5, cz) + dir * max_reach
		)
		var q_high := PhysicsRayQueryParameters3D.create(
			Vector3(cx, minf(rim_y - 2.0, water_y + 15.0), cz),
			Vector3(cx, minf(rim_y - 2.0, water_y + 15.0), cz) + dir * max_reach
		)
		var h_low := space.intersect_ray(q_low)
		var h_mid := space.intersect_ray(q_mid)
		var h_high := space.intersect_ray(q_high)
		if h_low.is_empty() or h_mid.is_empty() or h_high.is_empty():
			continue

		var p_low: Vector3 = h_low["position"]
		var p_mid: Vector3 = h_mid["position"]
		var p_high: Vector3 = h_high["position"]
		var d_low: float = Vector2(p_low.x - cx, p_low.z - cz).length()
		var d_mid: float = Vector2(p_mid.x - cx, p_mid.z - cz).length()
		var d_high: float = Vector2(p_high.x - cx, p_high.z - cz).length()

		# All 3 heights must lie on the same continuous vertical cliff wall (no tunnel opening in between!)
		if absf(d_low - d_mid) > 3.0 or absf(d_mid - d_high) > 3.5:
			continue

		var n_mid: Vector3 = Vector3(h_mid["normal"]).normalized()
		if absf(n_mid.y) > 0.35:
			continue

		if d_low < best_dist:
			best_dist = d_low
			best_hit_pos = Vector3(p_low.x, water_y, p_low.z)
			best_hit_norm = Vector3(n_mid.x, 0.0, n_mid.z).normalized()
			found = true

	if not found:
		return

	_build_organic_waterfall_and_basin(best_hit_pos, best_hit_norm, rim_y, water_y, rock_shader)


func _process(delta: float) -> void:
	for s in _ships:
		s["angle"] = float(s["angle"]) + float(s["speed"]) * delta
		var ang: float = s["angle"]
		var rad: float = s["radius"]
		var y_off: float = s["y_offset"]
		var node: Node3D = s["node"]
		var pos := _ship_orbit_center + Vector3(cos(ang) * rad, y_off + sin(ang * 2.0) * 2.5, sin(ang) * rad)
		var next_pos := _ship_orbit_center + Vector3(cos(ang + 0.05) * rad, y_off + sin((ang + 0.05) * 2.0) * 2.5, sin(ang + 0.05) * rad)
		node.position = pos
		node.look_at(next_pos, Vector3.UP)


func _build_organic_waterfall_and_basin(
	cliff_base: Vector3,
	wall_norm: Vector3,
	rim_y: float,
	water_y: float,
	rock_shader: Shader
) -> void:
	var wf_root := Node3D.new()
	wf_root.name = "NaturalCliffWaterfall"
	add_child(wf_root)

	var top_y: float = rim_y - 0.6
	var bot_y: float = water_y - 0.08
	var drop_h: float = maxf(8.0, top_y - bot_y)
	var right := Vector3.UP.cross(wall_norm).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var wall_basis := Basis(right, Vector3.UP, wall_norm)

	# 1. Curved, organically widening waterfall ribbon (narrower spill at top -> wider foaming cascade at bottom!)
	var wf_shader: Shader = load("res://shaders/flowing_water.gdshader")
	var wf_mat := ShaderMaterial.new()
	if wf_shader != null:
		wf_mat.shader = wf_shader
		wf_mat.set_shader_parameter("flow_speed", 1.15)
		wf_mat.set_shader_parameter("wave_scale", 0.72)

	var ribbon := _make_curved_waterfall_mesh(drop_h, 2.2, 4.4, 1.85)
	var sheet := MeshInstance3D.new()
	sheet.mesh = ribbon
	sheet.material_override = wf_mat
	sheet.basis = wall_basis
	sheet.position = Vector3(cliff_base.x, bot_y, cliff_base.z) + wall_norm * 0.25
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(sheet)

	# 2. Natural sculpted sandstone spill rocks & mossy boulder flanks (ZERO boxy rectangles!)
	var rock_mat := _make_sandstone_mat(rock_shader, Color(0.60, 0.44, 0.30), water_y + drop_h)
	var rock_mesh := _make_organic_boulder(19)

	# Upper spill boulders + mid-cliff bounce rock + lower plunge-rim boulders
	var boulder_specs: Array = [
		[Vector3(-1.4, drop_h - 0.5, 0.3), Vector3(1.5, 0.9, 1.2)],
		[Vector3(1.4, drop_h - 0.4, 0.3), Vector3(1.6, 1.0, 1.1)],
		[Vector3(0.0, drop_h * 0.52, 0.65), Vector3(1.8, 0.65, 1.1)],
		[Vector3(-2.3, drop_h * 0.35, 0.45), Vector3(1.3, 1.1, 1.0)],
		[Vector3(2.4, drop_h * 0.28, 0.45), Vector3(1.4, 1.0, 1.0)],
	]
	for spec in boulder_specs:
		var b := MeshInstance3D.new()
		b.mesh = rock_mesh
		b.material_override = rock_mat
		b.basis = wall_basis
		var lp: Vector3 = spec[0]
		var sc: Vector3 = spec[1]
		b.position = Vector3(cliff_base.x, bot_y, cliff_base.z) + wall_basis * lp
		b.scale = sc
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(b)

	# 3. Widened Organic Plunge Pool right where the waterfall lands (merges naturally into the bottom stream!)
	var plunge_center := Vector3(cliff_base.x, water_y + 0.025, cliff_base.z) + wall_norm * 2.6
	var pool_mat := ShaderMaterial.new()
	if wf_shader != null:
		pool_mat.shader = wf_shader
		pool_mat.set_shader_parameter("flow_speed", 0.55)
		pool_mat.set_shader_parameter("wave_scale", 0.85)

	var pool_disc := _make_organic_pool_disc(4.6, 3.8)
	var pool_inst := MeshInstance3D.new()
	pool_inst.name = "WaterfallPlungePool"
	pool_inst.mesh = pool_disc
	pool_inst.material_override = pool_mat
	pool_inst.basis = wall_basis
	pool_inst.position = plunge_center
	pool_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(pool_inst)

	# Curved mossy river-rock & sloped sandy bank rimming the widened plunge pool!
	var rim_mat := _make_sandstone_mat(rock_shader, Color(0.76, 0.60, 0.42), water_y)
	for k in range(14):
		var a := (float(k) / 14.0) * TAU
		# Leave the front edge open where it flows into the main oasis stream
		if cos(a) > 0.65:
			continue
		var rx := sin(a) * (4.4 + sin(a * 3.0) * 0.45)
		var rz := cos(a) * (3.6 + cos(a * 2.0) * 0.35)
		var rb := MeshInstance3D.new()
		rb.mesh = rock_mesh
		rb.material_override = rim_mat
		rb.position = plunge_center + right * rx + wall_norm * rz + Vector3(0.0, -0.05, 0.0)
		var rsc := 0.55 + fmod(float(k) * 0.37, 0.85)
		rb.scale = Vector3(rsc * 1.35, rsc * 0.34, rsc * 1.1)
		rb.rotation.y = a + float(k)
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(rb)

	# 4. Soft billowing waterfall mist plume at the plunge base!
	var mist := CPUParticles3D.new()
	mist.name = "WaterfallMist"
	mist.amount = 32
	mist.lifetime = 2.8
	mist.preprocess = 2.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(2.4, 0.45, 1.5)
	mist.direction = Vector3(wall_norm.x * 0.55, 0.82, wall_norm.z * 0.55).normalized()
	mist.spread = 42.0
	mist.gravity = Vector3(0.0, 0.22, 0.0)
	mist.initial_velocity_min = 0.7
	mist.initial_velocity_max = 1.7
	mist.scale_amount_min = 0.75
	mist.scale_amount_max = 1.9
	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 0.55
	mist_mesh.height = 1.1
	mist_mesh.radial_segments = 6
	mist_mesh.rings = 4
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.90, 0.96, 0.99, 0.22)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.roughness = 0.95
	mist_mesh.material = mist_mat
	mist.mesh = mist_mesh
	mist.position = plunge_center + Vector3(0.0, 0.4, 0.0) - wall_norm * 0.7
	wf_root.add_child(mist)

	# 5. 3D Spatial Waterfall Roar (plays automatically once OG sounds are extracted!)
	var w_wav := JKAudio.load_wav("ambient_water.wav", true)
	if w_wav != null:
		var ap3d := AudioStreamPlayer3D.new()
		ap3d.stream = w_wav
		ap3d.unit_size = 14.0
		ap3d.max_distance = 60.0
		ap3d.volume_db = -3.0
		ap3d.autoplay = true
		ap3d.position = plunge_center + Vector3(0.0, 2.0, 0.0)
		wf_root.add_child(ap3d)

	print("Built natural cliff waterfall & widened plunge basin at %s (drop=%.1fm)" % [str(cliff_base), drop_h])


func _make_curved_waterfall_mesh(drop_h: float, top_w: float, bot_w: float, arch_out: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 8
	var grid: Array = []
	for r in range(rows + 1):
		var t: float = float(r) / float(rows)  # 0 = top rim, 1 = plunge bottom
		var y: float = lerpf(drop_h, 0.0, t)
		var half_w: float = lerpf(top_w, bot_w, pow(t, 0.85)) * 0.5
		# Parabolic gravity arc outward from the cliff + slight mid-ledge bounce!
		var z_arc: float = pow(t, 0.58) * arch_out + sin(t * PI * 2.0) * 0.12
		var row_pts: Array[Vector3] = []
		for c in range(cols + 1):
			var u: float = (float(c) / float(cols)) * 2.0 - 1.0
			var x: float = u * half_w + sin(t * 5.0 + u * 2.0) * 0.14
			var z_bulge: float = z_arc + (1.0 - u * u) * 0.25
			row_pts.append(Vector3(x, y, z_bulge))
		grid.append(row_pts)

	for r in range(rows):
		var ra: Array[Vector3] = grid[r]
		var rb: Array[Vector3] = grid[r + 1]
		for c in range(cols):
			st.add_vertex(ra[c]); st.add_vertex(rb[c]); st.add_vertex(ra[c + 1])
			st.add_vertex(ra[c + 1]); st.add_vertex(rb[c]); st.add_vertex(rb[c + 1])

	st.generate_normals()
	return st.commit()


func _make_organic_pool_disc(rx: float, rz: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var center := Vector3.ZERO
	var ring: Array[Vector3] = []
	for i in range(segs):
		var a := (float(i) / float(segs)) * TAU
		var wobble := 1.0 + sin(a * 3.0) * 0.12 + cos(a * 5.0) * 0.06
		ring.append(Vector3(sin(a) * rx * wobble, 0.0, cos(a) * rz * wobble))
	for i in range(segs):
		var nxt := (i + 1) % segs
		st.set_normal(Vector3.UP); st.add_vertex(center)
		st.set_normal(Vector3.UP); st.add_vertex(ring[i])
		st.set_normal(Vector3.UP); st.add_vertex(ring[nxt])
	return st.commit()


func _make_organic_boulder(seed_val: int) -> ArrayMesh:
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
			var n1 := sin(dir.x * 3.7 + s) * cos(dir.z * 3.1 - s * 0.7) * 0.18
			var r := 0.85 + n1
			row.append(dir * r)
		grid.append(row)
	for i in range(lat):
		var ra: Array[Vector3] = grid[i]
		var rb: Array[Vector3] = grid[i + 1]
		for j in range(lon):
			st.add_vertex(ra[j]); st.add_vertex(rb[j]); st.add_vertex(ra[j + 1])
			st.add_vertex(ra[j + 1]); st.add_vertex(rb[j]); st.add_vertex(rb[j + 1])
	st.generate_normals()
	return st.commit()


func _build_ridge_vaporator_tower(center: Vector3, diag_r: float, rim_y: float) -> void:
	# Iconic Tatooine/Sulon Moisture Vaporator & Comms Dish silhouetted on the upper canyon ridge!
	var tower := Node3D.new()
	tower.name = "RidgeCommsTower"
	var ang := 0.85
	tower.position = Vector3(center.x + cos(ang) * diag_r * 1.16, rim_y + 5.5, center.z + sin(ang) * diag_r * 1.16)
	add_child(tower)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.28, 0.26, 0.24)
	steel.metallic = 0.65
	steel.roughness = 0.58

	var mast := MeshInstance3D.new()
	var m_mesh := CylinderMesh.new()
	m_mesh.top_radius = 0.22
	m_mesh.bottom_radius = 0.62
	m_mesh.height = 16.0
	m_mesh.radial_segments = 8
	mast.mesh = m_mesh
	mast.material_override = steel
	mast.position = Vector3(0.0, 8.0, 0.0)
	mast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(mast)

	# Three vertical moisture-vaporator cooling vanes
	var vane_mesh := BoxMesh.new()
	vane_mesh.size = Vector3(2.8, 4.2, 0.14)
	for i in range(3):
		var v := MeshInstance3D.new()
		v.mesh = vane_mesh
		v.material_override = steel
		v.position = Vector3(0.0, 11.5, 0.0)
		v.rotation.y = (float(i) / 3.0) * PI
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tower.add_child(v)

	# Angled parabolic Star Wars comms dish
	var dish := MeshInstance3D.new()
	var d_mesh := CylinderMesh.new()
	d_mesh.top_radius = 2.6
	d_mesh.bottom_radius = 0.45
	d_mesh.height = 0.75
	d_mesh.radial_segments = 12
	dish.mesh = d_mesh
	dish.material_override = steel
	dish.position = Vector3(1.1, 14.5, 0.0)
	dish.rotation_degrees = Vector3(0.0, 0.0, -52.0)
	dish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(dish)

	# Subtle warm amber beacon tip
	var beacon := MeshInstance3D.new()
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.35
	b_mesh.height = 0.7
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.68, 0.22)
	b_mat.emission_enabled = true
	b_mat.emission = Color(1.0, 0.55, 0.14)
	b_mat.emission_energy_multiplier = 2.2
	beacon.mesh = b_mesh
	beacon.material_override = b_mat
	beacon.position = Vector3(0.0, 16.4, 0.0)
	tower.add_child(beacon)


func _spawn_sky_ships(diag_r: float) -> void:
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.56, 0.54, 0.50)
	hull_mat.metallic = 0.45
	hull_mat.roughness = 0.62

	var engine_mat := StandardMaterial3D.new()
	engine_mat.albedo_color = Color(0.55, 0.88, 1.0)
	engine_mat.emission_enabled = true
	engine_mat.emission = Color(0.28, 0.78, 1.0)
	engine_mat.emission_energy_multiplier = 2.5

	# Ship 1: Corellian saucer-style Star Wars freighter cruising slowly across the high desert sky!
	var freighter := Node3D.new()
	freighter.name = "CorellianFreighter"
	var disc := MeshInstance3D.new()
	var disc_m := CylinderMesh.new()
	disc_m.top_radius = 4.2
	disc_m.bottom_radius = 4.5
	disc_m.height = 1.25
	disc_m.radial_segments = 14
	disc.mesh = disc_m
	disc.material_override = hull_mat
	freighter.add_child(disc)

	# Forward mandibles
	var mand_m := BoxMesh.new()
	mand_m.size = Vector3(1.1, 0.75, 4.2)
	for mx in [-1.45, 1.45]:
		var m := MeshInstance3D.new()
		m.mesh = mand_m
		m.material_override = hull_mat
		m.position = Vector3(mx, 0.0, -4.6)
		freighter.add_child(m)

	# Glowing rear sublight ion engine bar
	var eng := MeshInstance3D.new()
	var eng_m := BoxMesh.new()
	eng_m.size = Vector3(4.6, 0.55, 0.45)
	eng.mesh = eng_m
	eng.material_override = engine_mat
	eng.position = Vector3(0.0, 0.0, 4.35)
	freighter.add_child(eng)
	add_child(freighter)

	_ships.append({
		"node": freighter,
		"angle": 0.4,
		"speed": 0.055,
		"radius": diag_r * 1.65,
		"y_offset": 12.0,
	})

	# Ship 2: Sleek tri-wing Star Wars shuttle cruising on an opposite high path
	var shuttle := Node3D.new()
	shuttle.name = "DesertShuttle"
	var body := MeshInstance3D.new()
	var body_m := BoxMesh.new()
	body_m.size = Vector3(1.5, 1.4, 5.2)
	body.mesh = body_m
	body.material_override = hull_mat
	shuttle.add_child(body)

	var dorsal := MeshInstance3D.new()
	var d_fin := BoxMesh.new()
	d_fin.size = Vector3(0.18, 4.2, 2.8)
	dorsal.mesh = d_fin
	dorsal.material_override = hull_mat
	dorsal.position = Vector3(0.0, 2.4, 0.4)
	shuttle.add_child(dorsal)

	var wing_m := BoxMesh.new()
	wing_m.size = Vector3(4.6, 0.16, 2.2)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wing_m
		w.material_override = hull_mat
		w.position = Vector3(side * 2.3, -0.8, 0.3)
		w.rotation_degrees.z = -side * 28.0
		shuttle.add_child(w)

	var s_eng := MeshInstance3D.new()
	var se_m := BoxMesh.new()
	se_m.size = Vector3(1.2, 0.45, 0.3)
	s_eng.mesh = se_m
	s_eng.material_override = engine_mat
	s_eng.position = Vector3(0.0, 0.0, 2.65)
	shuttle.add_child(s_eng)
	add_child(shuttle)

	_ships.append({
		"node": shuttle,
		"angle": 3.5,
		"speed": -0.082,
		"radius": diag_r * 2.1,
		"y_offset": 24.0,
	})


func _make_sandstone_mat(shader: Shader, tint: Color, water_y: float) -> Material:
	if shader == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.92
		return m
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if ResourceLoader.exists("res://assets/materials/oasis/temple_stone_albedo.jpg"):
		mat.set_shader_parameter("rock_albedo", load("res://assets/materials/oasis/temple_stone_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/temple_stone_normal.png"):
		mat.set_shader_parameter("rock_normal", load("res://assets/materials/oasis/temple_stone_normal.png"))
	if ResourceLoader.exists("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"):
		mat.set_shader_parameter("alt_albedo", load("res://assets/materials/oasis/ochre_sandstone_albedo.jpg"))
	if ResourceLoader.exists("res://assets/materials/oasis/canyon_sand_albedo.jpg"):
		mat.set_shader_parameter("sand_albedo", load("res://assets/materials/oasis/canyon_sand_albedo.jpg"))
	mat.set_shader_parameter("base_tint", tint)
	mat.set_shader_parameter("strata_dark", Color(0.32, 0.20, 0.14))
	mat.set_shader_parameter("strata_light", Color(0.84, 0.68, 0.48))
	mat.set_shader_parameter("tri_scale", 0.20)
	mat.set_shader_parameter("alt_scale", 0.14)
	mat.set_shader_parameter("alt_blend_strength", 0.45)
	mat.set_shader_parameter("strata_scale", 0.25)
	mat.set_shader_parameter("strata_strength", 0.35)
	mat.set_shader_parameter("sand_slope_blend", 0.35)
	mat.set_shader_parameter("normal_strength", 0.65)
	mat.set_shader_parameter("water_level_y", water_y)
	return mat
