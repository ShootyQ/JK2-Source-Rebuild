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
		wind_player.bus = &"SFX"
		wind_player.stream = wind_wav
		wind_player.volume_db = -18.5
		wind_player.autoplay = true
		add_child(wind_player)


func spawn_natural_waterfall_for_pool(
	pool_min_xz: Vector2,
	pool_max_xz: Vector2,
	water_y: float,
	rim_y: float,
	rock_shader: Shader,
	outlet: Vector3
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

	_build_organic_waterfall_and_basin(best_hit_pos, best_hit_norm, rim_y, water_y, rock_shader, outlet)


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
	rock_shader: Shader,
	outlet: Vector3
) -> void:
	var wf_root := Node3D.new()
	wf_root.name = "NaturalCliffWaterfall"
	add_child(wf_root)

	var top_y: float = rim_y - 0.6
	var right := Vector3.UP.cross(wall_norm).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var wall_basis := Basis(right, Vector3.UP, wall_norm)

	var plunge_center := cliff_base + wall_norm * 2.6
	var current := outlet - plunge_center
	current.y = 0.0
	var downstream := current.normalized() if current.length() > 0.5 else wall_norm
	var run := maxf(current.length(), 3.5)
	var surface := _make_outflow(plunge_center, downstream, run)
	var landing_y := _surface_height(plunge_center)
	var bot_y := water_y - 0.18
	var drop_h := top_y - bot_y
	var water := MeshInstance3D.new()
	water.name = "PlungeAndOutflow"
	water.mesh = surface
	var current_mat := ShaderMaterial.new()
	current_mat.shader = preload("res://shaders/oasis_current.gdshader")
	current_mat.set_shader_parameter("run_length", run)
	current_mat.render_priority = 1
	water.material_override = current_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(water)

	var fall := MeshInstance3D.new()
	fall.name = "Cascade"
	fall.mesh = _make_cascade(drop_h)
	fall.basis = wall_basis
	fall.position = Vector3(cliff_base.x, bot_y, cliff_base.z)
	var fall_mat := ShaderMaterial.new()
	fall_mat.shader = preload("res://shaders/oasis_cascade.gdshader")
	fall_mat.render_priority = 2
	fall.material_override = fall_mat
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(fall)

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

	plunge_center.y = landing_y
	get_parent().set_meta("plunge_center", plunge_center)
	var bank_right := Vector3.UP.cross(downstream)
	# Curved mossy river-rock & sloped sandy bank rimming the widened plunge pool!
	var rim_mat := _make_sandstone_mat(rock_shader, Color(0.76, 0.60, 0.42), water_y)
	for k in range(14):
		var a := (float(k) / 14.0) * TAU
		# Leave the front edge open where it flows into the main oasis stream
		if cos(a) > 0.45:
			continue
		var rx := sin(a) * (4.4 + sin(a * 3.0) * 0.45)
		var rz := cos(a) * (3.6 + cos(a * 2.0) * 0.35)
		var rb := MeshInstance3D.new()
		rb.mesh = rock_mesh
		rb.material_override = rim_mat
		rb.position = plunge_center + bank_right * rx + downstream * rz + Vector3(0.0, -0.05, 0.0)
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
	mist.scale_amount_max = 1.55
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	mist.color_ramp = fade
	var cloud := GradientTexture2D.new()
	cloud.fill = GradientTexture2D.FILL_RADIAL
	cloud.fill_from = Vector2(0.5, 0.5)
	cloud.fill_to = Vector2(1.0, 0.5)
	cloud.gradient = Gradient.new()
	cloud.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var mist_mesh := QuadMesh.new()
	mist_mesh.size = Vector2(2.4, 1.8)
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_texture = cloud
	mist_mat.vertex_color_use_as_albedo = true
	mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mist_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mist_mat.emission_enabled = true
	mist_mat.emission = Color(0.18, 0.26, 0.33)
	mist_mat.albedo_color = Color(0.84, 0.94, 0.98, 0.21)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.render_priority = 3
	mist_mesh.material = mist_mat
	mist.mesh = mist_mesh
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = plunge_center + Vector3.UP * 0.25
	wf_root.add_child(mist)

	var splash := CPUParticles3D.new()
	splash.name = "ImpactSpray"
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splash.emission_box_extents = Vector3(1.65, 0.05, 0.35)
	splash.basis = wall_basis
	splash.position = plunge_center
	splash.direction = Vector3(0, 1, 0.35)
	splash.spread = 52.0
	splash.amount = 170
	splash.lifetime = 0.85
	splash.preprocess = splash.lifetime
	splash.initial_velocity_min = 2.0
	splash.initial_velocity_max = 5.0
	splash.gravity = Vector3.DOWN * 10.0
	splash.color_ramp = fade
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop := QuadMesh.new()
	drop.size = Vector2(0.055, 0.085)
	var drop_mat := mist_mat.duplicate() as StandardMaterial3D
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.emission_enabled = false
	drop_mat.albedo_color = Color(0.9, 0.98, 1.0, 0.85)
	drop.material = drop_mat
	splash.mesh = drop
	wf_root.add_child(splash)

	# 5. 3D Spatial Waterfall Roar (plays automatically once OG sounds are extracted!)
	var w_wav := JKAudio.load_wav("ambient_water.wav", true)
	if w_wav != null:
		var ap3d := AudioStreamPlayer3D.new()
		ap3d.bus = &"SFX"
		ap3d.stream = w_wav
		ap3d.unit_size = 14.0
		ap3d.max_distance = 60.0
		ap3d.volume_db = -3.0
		ap3d.autoplay = true
		ap3d.position = plunge_center + Vector3(0.0, 2.0, 0.0)
		wf_root.add_child(ap3d)

	print("Built natural cliff waterfall & widened plunge basin at %s (drop=%.1fm)" % [str(cliff_base), drop_h])


func _index_grid(st: SurfaceTool, start: int, rows: int, cols: int) -> void:
	for row in range(rows):
		for col in range(cols):
			var i := start + row * (cols + 1) + col
			var next := i + cols + 1
			for index in [i, next, i + 1, i + 1, next, next + 1]:
				st.add_index(index)


func _make_cascade(height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 64
	const COLS := 10
	# Offset, half-width and forward throw of each overlapping jet.
	var jets := [Vector3(0, 0.88, 2.4), Vector3(-0.58, 0.48, 2.85),
		Vector3(0.48, 0.56, 2.65), Vector3(-0.94, 0.17, 2.1), Vector3(0.91, 0.22, 3.05)]
	for j in range(jets.size()):
		var jet: Vector3 = jets[j]
		for row in range(ROWS + 1):
			# Equal time steps, accelerating under gravity.
			var t := float(row) / ROWS
			var spread := 1.0 + t * t * (0.85 + 0.15 * sin(j * 4.0))
			for col in range(COLS + 1):
				var u := float(col) / COLS
				var side := u * 2.0 - 1.0
				var x := (jet.x + jet.y * side) * spread + t * 0.12 * sin(8.0 * t + j)
				var z := lerpf(-0.3, jet.z, t) + 0.23 * (1.0 - side * side) + 0.07 * sin(9.0 * u + j)
				st.set_uv(Vector2(u, t))
				st.set_uv2(Vector2(j, jet.y))
				st.add_vertex(Vector3(x, height * (1.0 - t * t), z))
		_index_grid(st, j * (ROWS + 1) * (COLS + 1), ROWS, COLS)
	return st.commit()


func _surface_height(pos: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.5, pos))
	return (pos.y if hit.is_empty() else hit.position.y) + 0.045


func _make_outflow(origin: Vector3, direction: Vector3, run: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := Vector3.UP.cross(direction)
	const COLS := 12
	var rows := ceili((run + 3.0) * 2.0)
	for row in range(rows + 1):
		var distance := lerpf(-3.0, run, float(row) / rows)
		var progress := clampf(distance / run, 0.0, 1.0)
		var bend := sin(progress * TAU) * minf(0.65, run * 0.06)
		var basin := sqrt(maxf(0.0, 1.0 - pow(distance / 3.8, 2.0)))
		var width := maxf(4.25 * basin, 1.35 + 0.24 * sin(distance * 1.6) + progress * progress)
		for col in range(COLS + 1):
			var side := float(col) / COLS * 2.0 - 1.0
			var offset := side * width + bend + 0.18 * sin(distance * 2.1 + side * 2.0)
			var pos := origin + direction * distance + across * offset
			# Follow shallow sandbars between the cliff and the imported water.
			pos.y = _surface_height(pos)
			st.set_uv(Vector2(side, distance))
			st.set_uv2(Vector2(offset, distance))
			st.add_vertex(pos)
	_index_grid(st, 0, rows, COLS)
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
	hull_mat.disable_fog = true

	var engine_mat := StandardMaterial3D.new()
	engine_mat.albedo_color = Color(0.55, 0.88, 1.0)
	engine_mat.emission_enabled = true
	engine_mat.emission = Color(0.28, 0.78, 1.0)
	engine_mat.emission_energy_multiplier = 2.5
	engine_mat.disable_fog = true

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
