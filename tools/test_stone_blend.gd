# godot --headless --script tools/test_stone_blend.gd
extends SceneTree

const Map := preload("res://scripts/maps/auto_collision_map.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var map := Map.new()
	# Duplicate positions across materials, as in a converted OBJ.
	var verts: Array[Vector3] = [
		Vector3.ZERO, Vector3(4,0,0), Vector3(4,0,4), Vector3(0,0,4),
		Vector3.ZERO, Vector3(4,0,0), Vector3(0,3,0), Vector3(4,3,0)]
	var floor_tris := [[0,0,1,0,2,0],[0,0,2,0,3,0]]
	var wall_tris := [[4,0,6,0,7,0],[4,0,7,0,5,0]]
	var groups := {"floor":floor_tris, "clif2b":wall_tris}
	check(map._stone_contacts(groups, verts).size() == 1, "Stone floor meets cliff")
	check(map._stone_contacts({"fdeck":floor_tris, "clif2b":wall_tris}, verts).is_empty(), "Metal excluded")
	check(map._stone_contacts({"floor":[[0,0,2,0,1,0]], "clif2b":wall_tris}, verts).is_empty(), "Ceiling excluded")
	var uvs: Array[Vector2] = [Vector2(0.25,0.75)]
	var mesh := map._build_solid_mesh_organic(groups, {}, verts, uvs, [], [])
	var faces := mesh.get_faces()
	check(faces.size() == 102 and faces[0] == verts[0] and faces[2] == verts[2], "Collision topology")
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var count := 0
		for j in points.size():
			var distance := minf(uv2[j].x, uv2[j].y) - 1.0
			if points[j].y == 0 and points[j].z == 0:
				check(is_zero_approx(distance), "Seam on both materials")
				count += 1
			if points[j].z > 3 or points[j].y > 2:
				check(distance < 0 or distance > 0.8, "Dust stays local")
		check(count >= 2, "At least two shared edge vertices")
	var rounded := map._build_solid_mesh_organic({"frock":floor_tris, "clif2b":wall_tris}, {}, verts, uvs, [], [])
	for surface in rounded.get_surface_count():
		var data := rounded.surface_get_arrays(surface)
		var contact_points := {}
		for j in data[Mesh.ARRAY_VERTEX].size():
			var uv_pair: Vector2 = data[Mesh.ARRAY_TEX_UV2][j]
			if is_equal_approx(minf(uv_pair.x, uv_pair.y), 1.0):
				contact_points[data[Mesh.ARRAY_VERTEX][j]] = true
		check(contact_points.size() >= 5, "Subdivided seam follows rounded rock")
	for idx in [6,7]:
		verts[idx].y = -3
	check(map._stone_contacts(groups, verts).is_empty(), "Open ledge above drop")
	for idx in [6,7]:
		verts[idx].y = 3
	for idx in [1,2,5,7]:
		verts[idx].y += 1
	check(map._stone_contacts(groups, verts).size() == 1, "Sloped ramp")
	# Two contacts touching all three floor vertices must leave the center clear.
	var lines := [[verts[0],verts[1]], [verts[1],verts[2]]]
	var field := map._index_contacts(lines, 1, {}, {})
	var uv := map._contact_uv(field, field.keys(), verts[0], verts[1], verts[2])
	var center: Vector2 = (uv[0]+uv[1]+uv[2])/3.0
	check(minf(center.x,center.y) > 1.8, "Corner does not flood floor")
	map.free()
	if failures == 0:
		print("PASS: wall contacts, slopes, material boundaries, open edges and corner interpolation")
	quit(1 if failures else 0)
