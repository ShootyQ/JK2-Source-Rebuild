extends RefCounted

const EnvironmentArt := preload("res://scripts/maps/oasis_environment.gd")
const LIMIT := 1200
var stones: Array[Transform3D] = []
var shadows: Array[Transform3D] = []
var pools: Array = []


# UV2 contains two independent distances plus one. Both ends must belong
# to the same seam, otherwise a diagonal across a corner looks like a wall.
func collect(mesh: ArrayMesh, water_y: float) -> void:
	for surface in mesh.get_surface_count():
		if not (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2):
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var seams: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i in range(0, vertices.size(), 3):
			if stones.size() >= LIMIT:
				return
			if seams[i] == Vector2.ZERO:
				continue
			for j in 3:
				var a := i + j
				var b := i + (j + 1) % 3
				for channel in 2:
					if is_equal_approx(seams[a][channel], 1.0) and is_equal_approx(seams[b][channel], 1.0):
						_scatter_edge(vertices[a], vertices[b], vertices[i + (j+2)%3], water_y)
						break


func _scatter_edge(a: Vector3, b: Vector3, c: Vector3, water_y: float) -> void:
	var normal := (c-a).cross(b-a).normalized()
	var length := a.distance_to(b)
	if normal.y < 0.85 or length < 0.35 or maxf(a.y, b.y) < water_y + 0.35:
		return
	var along := (b-a).normalized()
	var inward := along.cross(normal)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a, b])
	# Fractional cluster counts keep subdivided and unsplit edges equally dense.
	var count := floori(length / 2.7 + rng.randf())
	for i in count:
		var center := (i + rng.randf_range(0.18, 0.82)) * length / count
		var size := rng.randf_range(0.065, 0.18)
		for j in rng.randi_range(4, 9):
			if stones.size() >= LIMIT:
				return
			var radius := size if j == 0 else size * rng.randf_range(0.18, 0.60)
			var offset := center + rng.randf_range(-0.42, 0.42) if j > 0 else center
			var depth := radius * 1.5 + rng.randf_range(0.03, 0.21)
			var p := a + along * offset + inward * depth
			# Keep each footprint inside its supporting triangle, even on narrow ramps.
			if (p-b).dot((c-b).cross(normal).normalized()) < radius * 1.4:
				continue
			if (p-c).dot((a-c).cross(normal).normalized()) < radius * 1.4:
				continue
			if p.y < water_y + 0.35 or _in_pool(p):
				continue
			var basis := Basis(along, normal, inward).rotated(normal, rng.randf() * TAU)
			var scale := Vector3(1.0, rng.randf_range(0.48, 0.94), rng.randf_range(0.55, 0.98)) * radius
			stones.append(Transform3D(basis.scaled_local(scale), p + normal * scale.y * 0.17))
			shadows.append(Transform3D(basis.scaled_local(scale * 1.38), p + normal * 0.003))


func _in_pool(p: Vector3) -> bool:
	for pool in pools:
		if p.y <= pool.get_meta("surface_y") + 0.35 and pool.contains_surface(Vector2(p.x, p.z)):
			return true
	return false


func build(parent: MeshInstance3D, water_y: float) -> void:
	for child in parent.get_parent().get_children():
		if child.has_meta("raised_pool") and child.has_method("contains_surface"):
			pools.append(child)
	collect(parent.mesh, water_y)
	if stones.is_empty():
		return
	var root := Node3D.new()
	root.name = "DryStoneDetail"
	parent.add_child(root)
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.69, 0.56, 0.45)
	rock.albedo_texture = preload("res://assets/materials/oasis/ochre_sandstone_albedo.jpg")
	rock.uv1_triplanar = true
	rock.uv1_world_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.74
	rock.metallic_specular = 0.12
	rock.roughness = 0.94
	EnvironmentArt._scatter(root, "Chips", EnvironmentArt._make_river_rock_mesh(37), rock, stones)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.vertex_color_use_as_albedo = true
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	EnvironmentArt._scatter(root, "Contact", _shadow_mesh(), shade, shadows)
	for batch: MultiMeshInstance3D in root.get_children():
		batch.visibility_range_end = 32.0
		batch.visibility_range_end_margin = 3.0


# Feathered contact shade shares each chip's tangent plane and orientation.
static func _shadow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		st.set_color(Color(0.035, 0.018, 0.008, 0.78))
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(0.035, 0.018, 0.008, 0.0))
		for k in [i, i + 1]:
			st.add_vertex(Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 10.0))
	return st.commit()
