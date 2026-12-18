extends RefCounted

# A shared UV field across neighboring floor faces, including sloping tiles.
# Sample once at impact. No per-frame raycasts or depth texture required.
const STEPS := 12
const STRIDE := STEPS + 1
const SIZE := 4.2
const RISE := 0.42


static func project(space: PhysicsDirectSpaceState3D, center: Vector3, normal: Vector3) -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var valid := PackedByteArray()
	var indices := PackedInt32Array()
	var axis := Vector3.FORWARD if absf(normal.y) > 0.9 else Vector3.UP
	var right := normal.cross(axis).normalized()
	var forward := right.cross(normal)
	var ray := PhysicsRayQueryParameters3D.new()
	for y in STRIDE:
		for x in STRIDE:
			var uv := Vector2(x, y) / STEPS
			var delta := (uv - Vector2.ONE * 0.5) * SIZE
			var sample_pos := center + right * delta.x + forward * delta.y
			ray.from = sample_pos + normal * 0.78
			ray.to = sample_pos - normal * 0.78
			var hit := space.intersect_ray(ray)
			var ok: bool = not hit.is_empty() and hit.collider is StaticBody3D and normal.dot(hit.normal) > 0.55
			valid.append(1 if ok else 0)
			points.append(hit.position - center + hit.normal * 0.034 if ok else Vector3.ZERO)
			uvs.append(uv)
	for y in STEPS:
		for x in STEPS:
			var i := y * STRIDE + x
			for triangle in [[i, i+1, i+STRIDE], [i+1, i+STRIDE+1, i+STRIDE]]:
				var a: int = triangle[0]
				var b: int = triangle[1]
				var c: int = triangle[2]
				if not valid[a] or not valid[b] or not valid[c]:
					continue
				# Never bridge a ledge down to a lower floor.
				var heights := Vector3(normal.dot(points[a]), normal.dot(points[b]), normal.dot(points[c]))
				if heights[heights.max_axis_index()] - heights[heights.min_axis_index()] > RISE:
					continue
				indices.append_array(PackedInt32Array(triangle))
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
