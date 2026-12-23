extends RefCounted

const BRYAR_PATH := "res://assets/models/weapons/bryar.glb"
const RIFLE_PATH := "res://assets/models/weapons/stormtrooper.glb"


# The editor parses this script through main.tscn. Resolve the field models
# only when building game visuals, and retain the scenes for later shots.
const DISC_PATH := "res://onesequencer.glb"
const STACK_PATH := "res://SequencerPickup.glb"
const REPEATER_PATH := "res://RailGun (2).glb"
static var _field_models := {}


static func field_model(path: String) -> Node3D:
	var scene: PackedScene = _field_models.get(path)
	if scene == null:
		scene = load(path) as PackedScene
		if scene == null:
			push_error("Unable to load %s. Close Godot and run python tools/import_godot.py." % path)
			var placeholder := MeshInstance3D.new()
			# Keep hazards visible even if a local model import is damaged.
			if path == REPEATER_PATH:
				var body := BoxMesh.new()
				body.size = Vector3(0.57, 0.10, 0.08)
				placeholder.mesh = body
			else:
				var shell := CylinderMesh.new()
				shell.top_radius = 0.135 if path == DISC_PATH else 0.082
				shell.bottom_radius = shell.top_radius
				shell.height = 0.12 if path == DISC_PATH else 0.2
				placeholder.mesh = shell
			return placeholder
		_field_models[path] = scene
	return scene.instantiate() as Node3D


static func build_blaster(weapon_id: String) -> Dictionary:
	var bow := weapon_id == "crossbow"
	var is_rifle := (weapon_id == "rifle")
	var model_path := RIFLE_PATH if is_rifle else BRYAR_PATH
	var muzzle_pos := Vector3(0.0, 0.032, -0.28) if is_rifle else Vector3(0.0, 0.036, -0.21)

	var root := Node3D.new()
	root.name = "Blaster_%s" % weapon_id

	# Both bryar.glb & stormtrooper.glb have barrel pointing along -X;
	# rotating -90 deg around Y points the barrel straight forward along Godot's -Z!
	var model_pivot := Node3D.new()
	model_pivot.name = "ModelPivot"
	model_pivot.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	root.add_child(model_pivot)

	if weapon_id == "sequencer":
		model_pivot.rotation = Vector3.ZERO
		var disc := field_model(DISC_PATH)
		_disable_shadows_recursive(disc)
		model_pivot.add_child(disc)
		return {"root": root}
	elif weapon_id == "repeater":
		# The uploaded Repeater has its muzzle on +X and its grip just forward of center.
		model_pivot.rotation_degrees.y = 90
		var repeater := field_model(REPEATER_PATH)
		repeater.scale = Vector3.ONE * 1.5
		repeater.position = Vector3(-0.04, 0.064, 0)
		_disable_shadows_recursive(repeater)
		model_pivot.add_child(repeater)
		muzzle_pos = Vector3(0, 0.13, -0.394)
	elif weapon_id == "concussion":
		# The side grip shifts the export center away from the barrel axis.
		model_pivot.rotation_degrees.y = 90
		var heavy := preload("res://conc_rifle.glb").instantiate() as Node3D
		heavy.scale = Vector3.ONE * 2.2
		heavy.position = Vector3(0.15, 0.0, 0.125)
		_disable_shadows_recursive(heavy)
		model_pivot.add_child(heavy)
		muzzle_pos = Vector3(0, 0.026, -0.65)
	elif weapon_id == "detonator":
		var launcher := preload("res://railgun-2K.glb").instantiate() as Node3D
		launcher.position.x = -0.30 # Grip is near the +X end of this centered export.
		_disable_shadows_recursive(launcher)
		model_pivot.add_child(launcher)
		muzzle_pos = Vector3(0, 0.034, -0.654)
	elif bow:
		var body := MeshInstance3D.new()
		body.mesh = preload("res://Meshy_AI_Orbital_Crossbow_20261217_texture.obj")
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://shaders/crossbow.gdshader")
		body.material_override = finish
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.position.x = -0.09 # Center the grip on the hand.
		model_pivot.add_child(body)
		muzzle_pos = Vector3(0, 0.038, -0.505)
	elif ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			_disable_shadows_recursive(inst)
			model_pivot.add_child(inst)

	# Muzzle marker right at barrel tip
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = muzzle_pos
	root.add_child(muzzle)

	# Muzzle flash glow + dynamic light (briefly lit on each shot!)
	var flash := MeshInstance3D.new()
	flash.name = "MuzzleFlash"
	var fmesh := SphereMesh.new()
	fmesh.radius = 0.065 if is_rifle else 0.052
	fmesh.height = fmesh.radius * 2.0
	fmesh.radial_segments = 10
	fmesh.rings = 6
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fmat.albedo_color = Color(1.0, 0.32, 0.16, 0.90)
	flash.mesh = fmesh
	flash.material_override = fmat
	flash.position = muzzle_pos + Vector3(0.0, 0.0, -0.02)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flash)

	var light := OmniLight3D.new()
	light.name = "MuzzleLight"
	light.position = muzzle_pos + Vector3(0.0, 0.0, -0.05)
	light.light_color = Color(1.0, 0.25, 0.12, 1.0)
	if weapon_id == "repeater":
		fmat.albedo_color = Color(1, 0.8, 0.2, 0.9)
		light.light_color = Color(1, 0.7, 0.18)
	elif bow:
		fmat.albedo_color = Color(0.16, 1.0, 0.42, 0.9)
		light.light_color = Color(0.16, 1.0, 0.42)
	elif weapon_id == "concussion":
		fmat.albedo_color = Color(0.22, 0.73, 1.0, 0.9)
		light.light_color = Color(0.22, 0.73, 1.0)
	light.light_energy = 2.6
	light.omni_range = 5.5
	light.shadow_enabled = false
	light.visible = false
	root.add_child(light)

	return {
		"root": root,
		"muzzle": muzzle,
		"flash": flash,
		"light": light,
	}


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)
