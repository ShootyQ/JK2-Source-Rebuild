extends RefCounted

const SABER_HILT_PATH := "res://assets/models/weapons/shootyq_saber.glb"


static func build_saber(blade_color: Color = Color(0.18, 1.0, 0.36), include_fp_hand: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "LightsaberAssembly"

	# 1. Custom Meshy lightsaber hilt (falls back to metallic cylinder if missing)
	var hilt_loaded := false
	if ResourceLoader.exists(SABER_HILT_PATH):
		var packed := load(SABER_HILT_PATH) as PackedScene
		if packed != null:
			var hilt_node := packed.instantiate()
			hilt_node.name = "CustomHilt"
			_disable_shadows_recursive(hilt_node)
			root.add_child(hilt_node)
			hilt_loaded = true

	if not hilt_loaded:
		var fallback := MeshInstance3D.new()
		fallback.name = "FallbackHilt"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.020
		cyl.bottom_radius = 0.022
		cyl.height = 0.28
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.48, 0.52, 1.0)
		mat.metallic = 0.85
		mat.roughness = 0.28
		fallback.mesh = cyl
		fallback.material_override = mat
		fallback.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fallback)

	# 1b. Optional Carlson-matched 1st-person Jedi hand & forearm gripping the hilt
	if include_fp_hand:
		root.add_child(_build_first_person_hand())

	# 2. Blade pivot seated at the emitter lip (Y = +0.135m on the 28cm centered hilt)
	# Scaling blade_pivot.scale.y from 0.0 -> 1.0 gives smooth ignition & retraction!
	var blade_pivot := Node3D.new()
	blade_pivot.name = "BladePivot"
	blade_pivot.position = Vector3(0.0, 0.135, 0.0)
	root.add_child(blade_pivot)

	# Hot white plasma core (tapered rounded tip via CapsuleMesh)
	var core := MeshInstance3D.new()
	core.name = "PlasmaCore"
	var core_mesh := CapsuleMesh.new()
	core_mesh.radius = 0.0105
	core_mesh.height = 1.04
	core_mesh.radial_segments = 12
	core_mesh.rings = 4
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.96, 1.0, 0.97, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 1.0, 1.0, 1.0)
	core_mat.emission_energy_multiplier = 3.2
	core.mesh = core_mesh
	core.material_override = core_mat
	core.position = Vector3(0.0, 0.51, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_pivot.add_child(core)

	# Inner bright colored plasma sheath (additive glow)
	var inner_glow := MeshInstance3D.new()
	inner_glow.name = "InnerGlow"
	var inner_mesh := CapsuleMesh.new()
	inner_mesh.radius = 0.0185
	inner_mesh.height = 1.07
	inner_mesh.radial_segments = 12
	inner_mesh.rings = 4
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	inner_mat.albedo_color = Color(blade_color.r, blade_color.g, blade_color.b, 0.58)
	inner_glow.mesh = inner_mesh
	inner_glow.material_override = inner_mat
	inner_glow.position = Vector3(0.0, 0.515, 0.0)
	inner_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_pivot.add_child(inner_glow)

	# Outer soft cinematic aura halo (additive glow)
	var outer_aura := MeshInstance3D.new()
	outer_aura.name = "OuterAura"
	var outer_mesh := CapsuleMesh.new()
	outer_mesh.radius = 0.031
	outer_mesh.height = 1.11
	outer_mesh.radial_segments = 12
	outer_mesh.rings = 4
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	outer_mat.albedo_color = Color(blade_color.r, blade_color.g, blade_color.b, 0.24)
	outer_aura.mesh = outer_mesh
	outer_aura.material_override = outer_mat
	outer_aura.position = Vector3(0.0, 0.52, 0.0)
	outer_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_pivot.add_child(outer_aura)

	# Bright plasma flare right at the emitter mouth
	var flare := MeshInstance3D.new()
	flare.name = "EmitterFlare"
	var flare_mesh := SphereMesh.new()
	flare_mesh.radius = 0.022
	flare_mesh.height = 0.044
	flare_mesh.radial_segments = 10
	flare_mesh.rings = 6
	var flare_mat := StandardMaterial3D.new()
	flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flare_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	flare_mat.albedo_color = Color(0.85, 1.0, 0.90, 0.72)
	flare.mesh = flare_mesh
	flare.material_override = flare_mat
	flare.position = Vector3(0.0, 0.015, 0.0)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_pivot.add_child(flare)

	# Dynamic saber glow light
	var light := OmniLight3D.new()
	light.name = "BladeLight"
	light.position = Vector3(0.0, 0.62, 0.0)
	light.light_color = blade_color
	light.light_energy = 1.65
	light.omni_range = 7.5
	light.shadow_enabled = false
	root.add_child(light)

	return {
		"root": root,
		"blade_pivot": blade_pivot,
		"aura": outer_aura,
		"light": light,
	}


static func _build_first_person_hand() -> Node3D:
	# Matches Carlson's Jedi outfit: warm skin-toned hand, weathered brown leather wrist cuff,
	# and dark charcoal-navy tunic sleeve extending off the bottom-right of the 1st-person view!
	var hand_root := Node3D.new()
	hand_root.name = "FirstPersonHand"

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.56, 0.44, 1.0)
	skin_mat.roughness = 0.68
	skin_mat.metallic = 0.0

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.24, 0.17, 0.12, 1.0)
	cuff_mat.roughness = 0.72

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.14, 0.16, 0.21, 1.0)
	sleeve_mat.roughness = 0.85

	# Palm seated against right-back of the hilt grip
	var palm := MeshInstance3D.new()
	var palm_mesh := CapsuleMesh.new()
	palm_mesh.radius = 0.029
	palm_mesh.height = 0.098
	palm.mesh = palm_mesh
	palm.material_override = skin_mat
	palm.position = Vector3(0.026, -0.042, 0.012)
	palm.rotation_degrees = Vector3(8.0, 12.0, -8.0)
	palm.scale = Vector3(0.78, 1.0, 1.08)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(palm)

	# 4 curled fingers wrapping snugly around the front/left of the lightsaber grip
	var finger_ys := [-0.008, -0.029, -0.050, -0.070]
	var finger_rads := [0.0098, 0.0102, 0.0096, 0.0084]
	for i in range(4):
		var y_pos: float = finger_ys[i]
		var r: float = finger_rads[i]

		# Proximal segment (across front of hilt)
		var f1 := MeshInstance3D.new()
		var f1_mesh := CapsuleMesh.new()
		f1_mesh.radius = r
		f1_mesh.height = 0.052
		f1.mesh = f1_mesh
		f1.material_override = skin_mat
		f1.position = Vector3(0.004, y_pos, -0.022)
		f1.rotation_degrees = Vector3(0.0, 0.0, 86.0)
		f1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand_root.add_child(f1)

		# Distal curled fingertip wrapping around left side of hilt
		var f2 := MeshInstance3D.new()
		var f2_mesh := CapsuleMesh.new()
		f2_mesh.radius = r * 0.92
		f2_mesh.height = 0.040
		f2.mesh = f2_mesh
		f2.material_override = skin_mat
		f2.position = Vector3(-0.022, y_pos - 0.002, -0.004)
		f2.rotation_degrees = Vector3(82.0, 14.0, 0.0)
		f2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand_root.add_child(f2)

	# Thumb angled across the upper grip toward the activation switch
	var thumb := MeshInstance3D.new()
	var thumb_mesh := CapsuleMesh.new()
	thumb_mesh.radius = 0.0115
	thumb_mesh.height = 0.064
	thumb.mesh = thumb_mesh
	thumb.material_override = skin_mat
	thumb.position = Vector3(-0.002, 0.008, 0.023)
	thumb.rotation_degrees = Vector3(12.0, 18.0, 62.0)
	thumb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(thumb)

	# Wrist + weathered brown leather cuff
	var wrist_pivot := Node3D.new()
	wrist_pivot.position = Vector3(0.032, -0.088, 0.026)
	wrist_pivot.rotation_degrees = Vector3(-48.0, -18.0, -36.0)
	hand_root.add_child(wrist_pivot)

	var wrist := MeshInstance3D.new()
	var wrist_mesh := CylinderMesh.new()
	wrist_mesh.top_radius = 0.027
	wrist_mesh.bottom_radius = 0.031
	wrist_mesh.height = 0.052
	wrist.mesh = wrist_mesh
	wrist.material_override = skin_mat
	wrist.position = Vector3(0.0, -0.02, 0.0)
	wrist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wrist_pivot.add_child(wrist)

	var cuff := MeshInstance3D.new()
	var cuff_mesh := CylinderMesh.new()
	cuff_mesh.top_radius = 0.033
	cuff_mesh.bottom_radius = 0.037
	cuff_mesh.height = 0.068
	cuff.mesh = cuff_mesh
	cuff.material_override = cuff_mat
	cuff.position = Vector3(0.0, -0.068, 0.0)
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wrist_pivot.add_child(cuff)

	# Dark charcoal-navy Jedi tunic forearm extending cleanly off-screen
	var forearm := MeshInstance3D.new()
	var forearm_mesh := CylinderMesh.new()
	forearm_mesh.top_radius = 0.038
	forearm_mesh.bottom_radius = 0.052
	forearm_mesh.height = 0.34
	forearm.mesh = forearm_mesh
	forearm.material_override = sleeve_mat
	forearm.position = Vector3(0.0, -0.255, 0.0)
	forearm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wrist_pivot.add_child(forearm)

	return hand_root


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)
