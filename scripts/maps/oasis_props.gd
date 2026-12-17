extends RefCounted

const Oasis := preload("res://scripts/maps/oasis_environment.gd")
const Weapons := preload("res://scripts/weapons/blaster_visual.gd")
const STEEL := Color("465361")
const DARK := Color("1b2430")
const BRASS := Color("e2a444")
const CHROME := Color("b6c0c2")
const RED := Color("a33526")


static func part(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow := false, round_part := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if round_part:
		var tube := CylinderMesh.new()
		tube.top_radius = size.x / 2
		tube.bottom_radius = tube.top_radius
		tube.height = size.y
		tube.radial_segments = 12
		node.mesh = tube
	else:
		var block := BoxMesh.new()
		block.size = size
		node.mesh = block
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.38
	mat.roughness = 0.48
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.4
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node


static func debris(body: RigidBody3D, kind: String, index: int) -> void:
	var shape := CollisionShape3D.new()
	if kind == "rock":
		var rock := MeshInstance3D.new()
		rock.mesh = Oasis._make_river_rock_mesh(11 + index)
		rock.scale = Vector3(0.35, 0.32, 0.31)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("c08055")
		mat.albedo_texture = preload("res://assets/materials/oasis/ochre_sandstone_albedo.jpg")
		mat.uv1_triplanar = true
		mat.roughness = 0.94
		rock.material_override = mat
		body.add_child(rock)
		var ball := SphereShape3D.new()
		ball.radius = 0.22
		shape.position.y = 0.055
		shape.shape = ball
	else:
		var crate := kind == "cargo"
		var size := Vector3(0.65, 0.5, 0.56) if crate else Vector3(0.68, 0.19, 0.26)
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		part(body, size * 0.93, Vector3.ZERO, STEEL if crate else Color("894633"))
		for side in [-1, 1]:
			part(body, Vector3(0.075, size.y, size.z), Vector3(side * 0.24, 0, 0), DARK)
			part(body, Vector3(0.078, 0.035, size.z + 0.005), Vector3(side * 0.24, size.y * 0.28, 0), BRASS)
			if crate:
				part(body, Vector3(0.32, 0.18, 0.025), Vector3(0, 0, side * 0.26), DARK)
				part(body, Vector3(0.13, 0.025, 0.03), Vector3(0, 0, side * 0.27), Color.CYAN, true)
	body.add_child(shape)


static func pickup(root: Node3D, kind: String) -> void:
	match kind:
		"bryar", "rifle":
			var weapon: Node3D = Weapons.build_blaster(kind).root
			weapon.rotation.y = PI / 2
			weapon.scale = Vector3.ONE * 1.3
			root.add_child(weapon)
		"health":
			part(root, Vector3(0.54, 0.34, 0.26), Vector3.ZERO, CHROME)
			part(root, Vector3(0.56, 0.07, 0.28), Vector3.ZERO, RED, true)
			part(root, Vector3(0.07, 0.24, 0.28), Vector3.ZERO, RED, true)
		"shield":
			part(root, Vector3(0.34, 0.5, 0.34), Vector3.ZERO, DARK, false, true)
			for y in [-0.12, 0.0, 0.12]:
				part(root, Vector3(0.36, 0.065, 0.36), Vector3(0, y, 0), Color.DEEP_SKY_BLUE, true, true)
		"energy":
			_ammo(root, preload("res://Meshy_AI_Industrial_Power_Cell_20261217_texture.obj"), 0, 0.46)
		"power":
			_ammo(root, preload("res://Meshy_AI_model_20261217_texture.obj"), 1, 0.56)
		"rail":
			_ammo(root, preload("res://Meshy_AI_Tri_Core_Cargo_Module_20261217_texture.obj"), 2, 0.46)
		"switch":
			part(root, Vector3(0.28, 0.88, 0.28), Vector3(0, -0.28, 0), STEEL)
			part(root, Vector3(0.39, 0.15, 0.39), Vector3.UP * 0.18, DARK)
			part(root, Vector3(0.36, 0.08, 0.36), Vector3.UP * 0.29, Color.ORANGE, true)
			var lamp := OmniLight3D.new()
			lamp.name = "Beacon"
			lamp.position.y = 0.55
			lamp.light_color = Color("77dcff")
			lamp.omni_range = 11
			lamp.light_energy = 5
			root.add_child(lamp)


static func _ammo(root: Node3D, mesh: Mesh, pack_type: int, length: float) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	var bounds := mesh.get_aabb()
	var factor := length / bounds.get_longest_axis_size()
	model.scale = Vector3.ONE * factor
	model.position = -bounds.get_center() * factor
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/ammo.gdshader")
	finish.set_shader_parameter("pack_type", pack_type)
	finish.set_shader_parameter("box_min", bounds.position)
	finish.set_shader_parameter("box_size", bounds.size)
	model.material_override = finish
	root.add_child(model)
