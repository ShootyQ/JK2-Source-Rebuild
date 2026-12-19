# godot --headless --script tools/test_oasis_vista.gd
extends SceneTree

const Vista := preload("res://scripts/maps/oasis_environment.gd")
const Map := preload("res://scripts/maps/auto_collision_map.gd")
var failures := 0


func check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1


func _initialize() -> void:
	var map := Map.new()
	for family in ["ind_metal", "ind_ceiling", "catwalk_grate", "blast_door"]:
		var mat := map._industrial(family, Color.WHITE, 0.5, 0.28, 0.5, 0.25)
		for slot in ["paint", "relief", "finish"]:
			check(mat.get_shader_parameter(slot) is Texture2D, family + " " + slot)
		check(mat.get_shader_parameter("panel_joints") == (family != "blast_door"), "Door panel layout")
	var bounds := AABB(Vector3(-60, -10, -80), Vector3(120, 45, 160))
	Vista.build(map, bounds, 0.0, load("res://shaders/canyon_rock.gdshader"))
	for label in ["InnerCanyonMesas", "OuterDesertPeaks"]:
		var ring: MeshInstance3D = map.get_node("OasisVista/" + label)
		var arrays := ring.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		check(indices.size() > vertices.size() * 4, "Shared vertices for smooth shading")
		check(indices.size() <= 65000, "Triangle budget")
		var open := {}
		for i in range(0, indices.size(), 3):
			for j in 3:
				var a := indices[i+j]
				var b := indices[i+(j+1)%3]
				var pair := Vector2i(mini(a,b), maxi(a,b))
				if not open.erase(pair):
					open[pair] = true
		for pair: Vector2i in open:
			if absf(vertices[pair.x].y) > 0.001 or absf(vertices[pair.y].y) > 0.001:
				check(false, "Open skyline seam")
				break
		for i in vertices.size():
			var p := vertices[i]
			if not p.is_finite() or Vector2(p.x, p.z).length() < 110.0 or normals[i].y <= 0.0:
				check(false, "Inverted or intrusive vista geometry")
				break
		print(label, " vertices ", vertices.size(), " triangles ", indices.size()/3)
	map.free()
	if failures == 0:
		print("PASS: industrial maps, doors, skyline seams, normals and bounds")
	quit(1 if failures else 0)
