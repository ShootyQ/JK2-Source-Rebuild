extends Node3D

# Auto-generates Trimesh physics collision for imported .OBJ JK maps
# and applies Godot 4 PBR / flowing water materials by surface material name.

@onready var map_mesh: MeshInstance3D = $MapMesh


func _ready() -> void:
	if map_mesh == null:
		return
	if map_mesh.mesh == null:
		var fallback_path := "res://assets/models/maps/%s.obj" % name
		if ResourceLoader.exists(fallback_path):
			map_mesh.mesh = load(fallback_path)
	if map_mesh.mesh == null:
		push_warning("MapMesh has no mesh loaded for %s!" % name)
		return
	print("Loaded JK map '%s': %d surfaces, AABB=%s" % [name, map_mesh.mesh.get_surface_count(), str(map_mesh.mesh.get_aabb())])

	# Auto-create exact 1:1 Trimesh collision (with backface_collision enabled for JK winding!)
	map_mesh.create_trimesh_collision()
	for child in map_mesh.get_children():
		if child is StaticBody3D:
			for sub in child.get_children():
				if sub is CollisionShape3D and sub.shape is ConcavePolygonShape3D:
					sub.shape.backface_collision = true

	# Upgrade surface slots with our Godot 4 PBR materials & flowing water shader
	var mat_rock := _make_pbr(
		"res://assets/materials/chasm/cliff_rock_albedo.jpg",
		"res://assets/materials/chasm/cliff_rock_normal.png",
		"res://assets/materials/chasm/cliff_rock_roughness.png",
		Color(0.86, 0.74, 0.56), 0.05, 0.22
	)
	var mat_metal := _make_pbr(
		"res://assets/materials/chasm/ind_metal_albedo.jpg",
		"res://assets/materials/chasm/ind_metal_normal.png",
		"res://assets/materials/chasm/ind_metal_roughness.png",
		Color(0.78, 0.84, 0.90), 0.78, 0.32
	)
	var mat_grate := _make_pbr(
		"res://assets/materials/chasm/catwalk_grate_albedo.jpg",
		"res://assets/materials/chasm/catwalk_grate_normal.png",
		"res://assets/materials/chasm/catwalk_grate_roughness.png",
		Color(0.86, 0.60, 0.38), 0.62, 0.42
	)
	var mat_door := _make_pbr(
		"res://assets/materials/chasm/blast_door_albedo.jpg",
		"res://assets/materials/chasm/blast_door_normal.png",
		"res://assets/materials/chasm/blast_door_roughness.png",
		Color(0.85, 0.85, 0.88), 0.72, 0.35
	)
	var mat_water := ShaderMaterial.new()
	mat_water.shader = load("res://shaders/flowing_water.gdshader")

	var surf_count := map_mesh.mesh.get_surface_count()
	for i in range(surf_count):
		var m := map_mesh.mesh.surface_get_material(i)
		var mname := (m.resource_name if m else "").to_lower()
		if _has_any(mname, ["wat", "wtr", "riv", "fll", "pool", "liq", "fall"]):
			map_mesh.set_surface_override_material(i, mat_water)
		elif _has_any(mname, ["dor", "door", "btn", "sw_"]):
			map_mesh.set_surface_override_material(i, mat_door)
		elif _has_any(mname, ["grt", "cat", "flr2", "ceil", "bridg"]):
			map_mesh.set_surface_override_material(i, mat_grate)
		elif _has_any(mname, ["met", "mach", "haz", "cyl", "trim", "wall2", "pipe"]):
			map_mesh.set_surface_override_material(i, mat_metal)
		else:
			map_mesh.set_surface_override_material(i, mat_rock)


func _has_any(s: String, keys: Array[String]) -> bool:
	for k in keys:
		if s.contains(k):
			return true
	return false


func _make_pbr(alb_p: String, nrm_p: String, rgh_p: String, tint: Color, met: float, tri_scale: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(alb_p):
		mat.albedo_texture = load(alb_p)
	if ResourceLoader.exists(nrm_p):
		mat.normal_enabled = true
		mat.normal_texture = load(nrm_p)
		mat.normal_scale = 1.4
	if ResourceLoader.exists(rgh_p):
		mat.roughness_texture = load(rgh_p)
	mat.metallic = met
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
	return mat
