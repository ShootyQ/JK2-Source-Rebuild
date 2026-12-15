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

	# Collect high, prominent inward-facing canyon bowl walls (tall & near the upper half of the canyon)
	var bowl_spots: Array = []
	for ws in wall_spots:
		var wp: Vector3 = ws["pos"]
		var wn: Vector3 = ws["normal"].normalized()
		var wh: float = float(ws.get("height", 0.0))
		if wh < 5.5:
			continue
		# Must face roughly inward toward the canyon center
		var to_center := Vector3(center.x - wp.x, 0.0, center.z - wp.z)
		if to_center.length_squared() < 4.0:
			continue
		if wn.dot(to_center.normalized()) < 0.35:
			continue
		# Prefer upper/mid bowl walls facing the main open chasm
		if wp.y >= main_water_y + 2.5:
			bowl_spots.append(ws)

	# Sort tallest/most prominent first
	bowl_spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("height", 0.0)) > float(b.get("height", 0.0))
	)

	# 1. GRAND UNIFIED ANCIENT JEDI CLIFF SANCTUARY + CENTERPIECE WATERFALL!
	# (Instead of 3 random disconnected arches, builds ONE cohesive temple colonnade & waterfall
	#  carved directly into the main curved canyon bowl wall!)
	if not bowl_spots.is_empty():
		var hero_spot: Dictionary = bowl_spots[0]
		var hero_pos: Vector3 = hero_spot["pos"]
		var hero_norm: Vector3 = hero_spot["normal"].normalized()
		_build_cliff_waterfall(hero_pos, hero_norm, rim_y, main_water_y, rock_shader)
		_build_unified_jedi_sanctuary(hero_pos, hero_norm, rim_y, main_water_y, rock_shader)

	# 2. STAR WARS RIDGE OUTPOST TOWER (Moisture Vaporator + Comms Dish silhouetted on the mountain rim!)
	_build_ridge_vaporator_tower(center, diag_r, rim_y)

	# 3. CRUISING DISTANT STAR WARS SHIPS (Corellian Freighter + Twin-Wing Escort Shuttle!)
	_spawn_sky_ships(diag_r)

	# 4. Subtle looping desert canyon wind ambient (if extracted via tools/extract_jk_sounds.py)
	var wind_wav := JKAudio.load_wav("ambient_wind.wav", true)
	if wind_wav != null:
		var wind_player := AudioStreamPlayer.new()
		wind_player.stream = wind_wav
		wind_player.volume_db = -14.0
		wind_player.autoplay = true
		add_child(wind_player)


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


func _build_cliff_waterfall(
	wall_pos: Vector3,
	wall_norm: Vector3,
	rim_y: float,
	water_y: float,
	rock_shader: Shader
) -> void:
	var wf_root := Node3D.new()
	wf_root.name = "CliffWaterfall"
	add_child(wf_root)

	var top_y: float = maxf(wall_pos.y + 4.5, rim_y - 1.2)
	var bot_y: float = water_y - 0.1
	var drop_h: float = maxf(6.0, top_y - bot_y)
	var mid_y: float = (top_y + bot_y) * 0.5

	var right := Vector3.UP.cross(wall_norm).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var wall_basis := Basis(right, Vector3.UP, wall_norm)

	# Carved sandstone chute frame flanking the waterfall so it looks naturally eroded into the cliff!
	var chute_mat := _make_sandstone_mat(rock_shader, Color(0.58, 0.44, 0.32), water_y + drop_h)
	var rock_side := BoxMesh.new()
	rock_side.size = Vector3(1.1, drop_h * 0.96, 0.9)
	for side_x in [-2.35, 2.35]:
		var bank := MeshInstance3D.new()
		bank.mesh = rock_side
		bank.material_override = chute_mat
		bank.basis = wall_basis
		bank.position = Vector3(wall_pos.x, mid_y, wall_pos.z) + right * side_x + wall_norm * 0.25
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_root.add_child(bank)

	# Stepped rock cascade ledge halfway down so water breaks into two natural tiers!
	var step_mesh := BoxMesh.new()
	step_mesh.size = Vector3(4.2, 0.85, 1.35)
	var step_ledge := MeshInstance3D.new()
	step_ledge.mesh = step_mesh
	step_ledge.material_override = chute_mat
	step_ledge.basis = wall_basis
	step_ledge.position = Vector3(wall_pos.x, mid_y + drop_h * 0.08, wall_pos.z) + wall_norm * 0.55
	step_ledge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(step_ledge)

	# Animated flowing vertical waterfall sheet (uses our flowing_water.gdshader automatic waterfall mode!)
	var wf_shader: Shader = load("res://shaders/flowing_water.gdshader")
	var wf_mat := ShaderMaterial.new()
	if wf_shader != null:
		wf_mat.shader = wf_shader
		wf_mat.set_shader_parameter("flow_speed", 0.95)
		wf_mat.set_shader_parameter("wave_scale", 0.65)

	var sheet_mesh := PlaneMesh.new()
	sheet_mesh.size = Vector2(3.9, drop_h)
	sheet_mesh.subdivide_width = 4
	sheet_mesh.subdivide_depth = 10
	sheet_mesh.orientation = PlaneMesh.FACE_Z

	var sheet := MeshInstance3D.new()
	sheet.mesh = sheet_mesh
	sheet.material_override = wf_mat
	sheet.basis = wall_basis
	sheet.position = Vector3(wall_pos.x, mid_y, wall_pos.z) + wall_norm * 0.72
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(sheet)

	# Drifting white mist plume rising at the waterfall plunge base!
	var mist := CPUParticles3D.new()
	mist.name = "WaterfallMist"
	mist.amount = 28
	mist.lifetime = 2.6
	mist.preprocess = 2.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(2.2, 0.5, 1.2)
	mist.direction = Vector3(wall_norm.x * 0.5, 0.85, wall_norm.z * 0.5).normalized()
	mist.spread = 38.0
	mist.gravity = Vector3(0.0, 0.25, 0.0)
	mist.initial_velocity_min = 0.8
	mist.initial_velocity_max = 1.9
	mist.scale_amount_min = 0.65
	mist.scale_amount_max = 1.75
	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 0.55
	mist_mesh.height = 1.1
	mist_mesh.radial_segments = 6
	mist_mesh.rings = 4
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.88, 0.95, 0.98, 0.24)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.roughness = 0.95
	mist_mesh.material = mist_mat
	mist.mesh = mist_mesh
	mist.position = Vector3(wall_pos.x, bot_y + 0.6, wall_pos.z) + wall_norm * 1.15
	wf_root.add_child(mist)

	# 3D Spatial Waterfall Sound (loads automatically once tools/extract_jk_sounds.py is run!)
	var w_wav := JKAudio.load_wav("ambient_water.wav", true)
	if w_wav != null:
		var ap3d := AudioStreamPlayer3D.new()
		ap3d.stream = w_wav
		ap3d.unit_size = 12.0
		ap3d.max_distance = 55.0
		ap3d.volume_db = -4.0
		ap3d.autoplay = true
		ap3d.position = Vector3(wall_pos.x, bot_y + 2.5, wall_pos.z) + wall_norm * 1.4
		wf_root.add_child(ap3d)


func _build_unified_jedi_sanctuary(
	wall_pos: Vector3,
	wall_norm: Vector3,
	rim_y: float,
	water_y: float,
	rock_shader: Shader
) -> void:
	# ONE grand, cohesive Ancient Jedi Cliff Sanctuary colonnade flanking the waterfall!
	# Continuous upper sandstone cornice + lower terrace plinth + 6 tall fluted pilasters + warm braziers.
	var sanc := Node3D.new()
	sanc.name = "JediCliffSanctuary"
	var right := Vector3.UP.cross(wall_norm).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	sanc.basis = Basis(right, Vector3.UP, wall_norm)
	var sanc_y: float = maxf(water_y + 4.8, minf(wall_pos.y + 2.2, rim_y - 5.2))
	sanc.position = Vector3(wall_pos.x, sanc_y, wall_pos.z) + wall_norm * 0.22
	add_child(sanc)

	var stone_mat := _make_sandstone_mat(rock_shader, Color(0.76, 0.56, 0.38), -999.0)
	var dark_stone := _make_sandstone_mat(rock_shader, Color(0.48, 0.34, 0.24), -999.0)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.84, 0.52)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.68, 0.24)
	ember_mat.emission_energy_multiplier = 1.6

	# Continuous carved upper cornice & lower terrace plinth spanning left & right wings of the waterfall
	var wing_beam := BoxMesh.new()
	wing_beam.size = Vector3(9.6, 0.95, 1.35)
	var wing_plinth := BoxMesh.new()
	wing_plinth.size = Vector3(9.8, 0.85, 1.45)

	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.44
	col_mesh.bottom_radius = 0.56
	col_mesh.height = 6.8
	col_mesh.radial_segments = 8

	var brazier_bowl := CylinderMesh.new()
	brazier_bowl.top_radius = 0.48
	brazier_bowl.bottom_radius = 0.24
	brazier_bowl.height = 0.42
	brazier_bowl.radial_segments = 8

	for side_sign in [-1.0, 1.0]:
		var wing_cx: float = side_sign * 7.6

		# Upper continuous stepped cornice beam
		var beam := MeshInstance3D.new()
		beam.mesh = wing_beam
		beam.material_override = stone_mat
		beam.position = Vector3(wing_cx, 3.6, 0.42)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sanc.add_child(beam)

		# Lower continuous terrace ledge
		var plinth := MeshInstance3D.new()
		plinth.mesh = wing_plinth
		plinth.material_override = dark_stone
		plinth.position = Vector3(wing_cx, -3.5, 0.46)
		plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sanc.add_child(plinth)

		# 3 monumental fluted columns per wing (6 total, framing the waterfall symmetrically!)
		for k in range(3):
			var px: float = side_sign * (3.6 + float(k) * 3.8)
			var col := MeshInstance3D.new()
			col.mesh = col_mesh
			col.material_override = stone_mat
			col.position = Vector3(px, 0.05, 0.38)
			col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sanc.add_child(col)

		# Warm glowing sandstone temple brazier + golden uplight washing each wing!
		var bx: float = side_sign * 7.4
		var bowl := MeshInstance3D.new()
		bowl.mesh = brazier_bowl
		bowl.material_override = dark_stone
		bowl.position = Vector3(bx, -2.85, 0.85)
		bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sanc.add_child(bowl)

		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.26
		fm.height = 0.36
		flame.mesh = fm
		flame.material_override = ember_mat
		flame.position = Vector3(bx, -2.55, 0.85)
		sanc.add_child(flame)

		var uplight := OmniLight3D.new()
		uplight.position = Vector3(bx, -1.8, 2.0)
		uplight.light_color = Color(1.0, 0.72, 0.36)
		uplight.light_energy = 2.6
		uplight.omni_range = 19.0
		uplight.omni_attenuation = 1.1
		uplight.shadow_enabled = false
		sanc.add_child(uplight)

	# Grand bridge lintel spanning right over the top of the waterfall chute (like an ancient Jedi aqueduct!)
	var aqua := MeshInstance3D.new()
	var aq_mesh := BoxMesh.new()
	aq_mesh.size = Vector3(6.2, 1.15, 1.55)
	aqua.mesh = aq_mesh
	aqua.material_override = stone_mat
	aqua.position = Vector3(0.0, 3.75, 0.52)
	aqua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sanc.add_child(aqua)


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
