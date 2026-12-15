extends Node3D

# Loads any converted JK: DF2 .OBJ directly via FileAccess -> ArrayMesh (zero Godot .import issues!),
# generates 1:1 Trimesh collision, and applies Godot 4 PBR + flowing water materials by surface name.

@onready var map_mesh: MeshInstance3D = $MapMesh


func _ready() -> void:
	if map_mesh == null:
		return

	var obj_path := "res://assets/models/maps/%s.obj" % name
	if map_mesh.mesh == null:
		map_mesh.mesh = _load_obj_mesh(obj_path)

	if map_mesh.mesh == null:
		push_warning("Could not load JK map mesh from %s" % obj_path)
		return

	print("Loaded JK map '%s': %d surfaces, AABB=%s" % [name, map_mesh.mesh.get_surface_count(), str(map_mesh.mesh.get_aabb())])

	# Auto-create exact 1:1 Trimesh collision (double-sided for JK geometry)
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
		Color(0.88, 0.75, 0.56), 0.05, 0.18
	)
	var mat_metal := _make_pbr(
		"res://assets/materials/chasm/ind_metal_albedo.jpg",
		"res://assets/materials/chasm/ind_metal_normal.png",
		"res://assets/materials/chasm/ind_metal_roughness.png",
		Color(0.78, 0.84, 0.90), 0.78, 0.30
	)
	var mat_grate := _make_pbr(
		"res://assets/materials/chasm/catwalk_grate_albedo.jpg",
		"res://assets/materials/chasm/catwalk_grate_normal.png",
		"res://assets/materials/chasm/catwalk_grate_roughness.png",
		Color(0.86, 0.60, 0.38), 0.62, 0.40
	)
	var mat_door := _make_pbr(
		"res://assets/materials/chasm/blast_door_albedo.jpg",
		"res://assets/materials/chasm/blast_door_normal.png",
		"res://assets/materials/chasm/blast_door_roughness.png",
		Color(0.85, 0.85, 0.88), 0.72, 0.35
	)
	var mat_water := ShaderMaterial.new()
	mat_water.shader = load("res://shaders/flowing_water.gdshader")

	var amesh := map_mesh.mesh as ArrayMesh
	var surf_count: int = map_mesh.mesh.get_surface_count()
	for i in range(surf_count):
		var mname: String = (amesh.surface_get_name(i) if amesh else "").to_lower()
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


func _load_obj_mesh(path: String) -> ArrayMesh:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Failed to open OBJ file: %s" % path)
		return null

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var groups: Dictionary = {}  # mat_name -> Array of [v0, u0, v1, u1, v2, u2]
	var cur_mat := "default"

	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var parts := line.split(" ", false)
		if parts.is_empty():
			continue
		match parts[0]:
			"v":
				if parts.size() >= 4:
					verts.append(Vector3(parts[1].to_float(), parts[2].to_float(), parts[3].to_float()))
			"vt":
				if parts.size() >= 3:
					uvs.append(Vector2(parts[1].to_float(), parts[2].to_float()))
			"usemtl":
				if parts.size() >= 2:
					cur_mat = parts[1]
			"f":
				if parts.size() >= 4:
					var f_verts: Array[int] = []
					var f_uvs: Array[int] = []
					for k in range(1, parts.size()):
						var sub := parts[k].split("/")
						f_verts.append(sub[0].to_int() - 1)
						f_uvs.append((sub[1].to_int() - 1) if sub.size() >= 2 and not sub[1].is_empty() else 0)
					if not groups.has(cur_mat):
						groups[cur_mat] = []
					var arr: Array = groups[cur_mat]
					for k in range(1, f_verts.size() - 1):
						arr.append([f_verts[0], f_uvs[0], f_verts[k], f_uvs[k], f_verts[k + 1], f_uvs[k + 1]])

	var mesh := ArrayMesh.new()
	for mat_name in groups.keys():
		var tris: Array = groups[mat_name]
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in tris:
			var p0: Vector3 = verts[t[0]]
			var p1: Vector3 = verts[t[2]]
			var p2: Vector3 = verts[t[4]]
			var n := (p2 - p0).cross(p1 - p0).normalized()
			st.set_normal(n)
			if t[1] >= 0 and t[1] < uvs.size():
				st.set_uv(uvs[t[1]])
			st.add_vertex(p0)
			st.set_normal(n)
			if t[3] >= 0 and t[3] < uvs.size():
				st.set_uv(uvs[t[3]])
			st.add_vertex(p1)
			st.set_normal(n)
			if t[5] >= 0 and t[5] < uvs.size():
				st.set_uv(uvs[t[5]])
			st.add_vertex(p2)
		var surf_idx := mesh.get_surface_count()
		st.commit(mesh)
		mesh.surface_set_name(surf_idx, mat_name)

	return mesh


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
