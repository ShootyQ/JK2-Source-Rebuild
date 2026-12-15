extends RefCounted
class_name StarWarsLightsBuilder

# Builds classic Star Wars / Dark Forces II outpost wall sconce fixtures:
# - Weathered gunmetal-bronze angled housing + top/bottom light-shield hoods
# - Louvered horizontal grille slats over a warm golden-amber glowing core
# - Warm OmniLight3D offset into the corridor to wash light cleanly across walls & floors


static func build_wall_sconce(pos: Vector3, wall_normal: Vector3, resources: Dictionary) -> Node3D:
	var sconce := Node3D.new()
	sconce.position = pos

	# Orient local +Z along the wall normal (pointing outward into the corridor/room)
	var n := wall_normal.normalized()
	var up := Vector3.UP
	if absf(n.dot(up)) > 0.95:
		up = Vector3.FORWARD
	var right := up.cross(n).normalized()
	var true_up := n.cross(right).normalized()
	sconce.basis = Basis(right, true_up, n)

	# 1. Backplate mounted flush to wall
	var back := MeshInstance3D.new()
	back.mesh = resources["back_mesh"]
	back.material_override = resources["metal_mat"]
	back.position = Vector3(0.0, 0.0, 0.04)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sconce.add_child(back)

	# 2. Angled top & bottom light-shield hoods (iconic OT Star Wars corridor sconce silhouette!)
	var top_hood := MeshInstance3D.new()
	top_hood.mesh = resources["hood_mesh"]
	top_hood.material_override = resources["metal_mat"]
	top_hood.position = Vector3(0.0, 0.36, 0.14)
	top_hood.rotation.x = deg_to_rad(18.0)
	top_hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sconce.add_child(top_hood)

	var bot_hood := MeshInstance3D.new()
	bot_hood.mesh = resources["hood_mesh"]
	bot_hood.material_override = resources["metal_mat"]
	bot_hood.position = Vector3(0.0, -0.36, 0.14)
	bot_hood.rotation.x = deg_to_rad(-18.0)
	bot_hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sconce.add_child(bot_hood)

	# 3. Left & right side cheek plates
	for side_x in [-0.20, 0.20]:
		var cheek := MeshInstance3D.new()
		cheek.mesh = resources["cheek_mesh"]
		cheek.material_override = resources["metal_mat"]
		cheek.position = Vector3(side_x, 0.0, 0.12)
		cheek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sconce.add_child(cheek)

	# 4. Warm golden-amber glowing diffuser core
	var core := MeshInstance3D.new()
	core.mesh = resources["core_mesh"]
	core.material_override = resources["glow_mat"]
	core.position = Vector3(0.0, 0.0, 0.10)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sconce.add_child(core)

	# 5. Three horizontal Star Wars louver slats across the glowing core
	for slat_y in [-0.14, 0.0, 0.14]:
		var slat := MeshInstance3D.new()
		slat.mesh = resources["slat_mesh"]
		slat.material_override = resources["metal_mat"]
		slat.position = Vector3(0.0, slat_y, 0.17)
		slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sconce.add_child(slat)

	# 6. Warm golden-amber OmniLight3D offset into the room so it washes light down the wall!
	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 0.0, 0.65)
	omni.light_color = Color(1.0, 0.78, 0.48)
	omni.light_energy = 1.65
	omni.omni_range = 14.0
	omni.omni_attenuation = 1.25
	omni.shadow_enabled = false
	sconce.add_child(omni)

	return sconce


static func create_shared_resources() -> Dictionary:
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.24, 0.23, 0.22)
	metal_mat.metallic = 0.72
	metal_mat.roughness = 0.46

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.90, 0.70)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.76, 0.42)
	glow_mat.emission_energy_multiplier = 1.25
	glow_mat.roughness = 0.25

	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(0.46, 0.76, 0.08)

	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(0.48, 0.07, 0.26)

	var cheek_mesh := BoxMesh.new()
	cheek_mesh.size = Vector3(0.06, 0.68, 0.18)

	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(0.32, 0.58, 0.08)

	var slat_mesh := BoxMesh.new()
	slat_mesh.size = Vector3(0.36, 0.045, 0.06)

	return {
		"metal_mat": metal_mat,
		"glow_mat": glow_mat,
		"back_mesh": back_mesh,
		"hood_mesh": hood_mesh,
		"cheek_mesh": cheek_mesh,
		"core_mesh": core_mesh,
		"slat_mesh": slat_mesh,
	}
