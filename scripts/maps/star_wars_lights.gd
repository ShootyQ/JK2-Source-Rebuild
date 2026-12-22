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

	# Share a single surface while retaining per-fixture frustum culling.
	var housing := MeshInstance3D.new()
	housing.mesh = resources["housing"]
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sconce.add_child(housing)

	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, 0.0, 0.75)
	omni.light_color = Color(1.0, 0.78, 0.46)
	omni.light_energy = 2.15
	omni.omni_range = 16.0
	omni.omni_attenuation = 1.15
	omni.shadow_enabled = false
	sconce.add_child(omni)

	return sconce


static func create_shared_resources() -> Dictionary:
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

	# Bake the eight rigid metal pieces once, retaining per-fixture culling.
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	metal.append_from(back_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.04)))
	for side in [-1.0, 1.0]:
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(18.0 * side))
		metal.append_from(hood_mesh, 0, Transform3D(tilt, Vector3(0, 0.36 * side, 0.14)))
		metal.append_from(cheek_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0.20 * side, 0, 0.12)))
	for y in [-0.14, 0.0, 0.14]:
		metal.append_from(slat_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, y, 0.17)))
	var metal_count := (metal.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	metal.append_from(core_mesh, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.10)))
	var arrays := metal.commit_to_arrays()
	var mask := PackedColorArray()
	mask.resize(arrays[Mesh.ARRAY_VERTEX].size())
	mask.fill(Color.BLACK)
	for i in range(metal_count, mask.size()):
		mask[i] = Color.WHITE
	arrays[Mesh.ARRAY_COLOR] = mask
	var housing := ArrayMesh.new()
	housing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/wall_sconce.gdshader")
	housing.surface_set_material(0, material)
	return {"housing": housing}
