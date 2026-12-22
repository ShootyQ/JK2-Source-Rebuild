# Run with godot --script tools/benchmark_oasis.gd (or --headless for CPU checks).
extends SceneTree

const Oasis := preload("res://scripts/maps/oasis_environment.gd")
const Lights := preload("res://scripts/maps/star_wars_lights.gd")

class Fixture extends "res://scripts/maps/auto_collision_map.gd":
	func _ready() -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := Fixture.new()
	var mesh := MeshInstance3D.new()
	mesh.name = "MapMesh"
	scene.add_child(mesh)
	root.add_child(scene)
	var start := Time.get_ticks_usec()
	Oasis.dress_shoreline(scene, Vector2(-16, -24), Vector2(16, 24), 0, preload("res://shaders/canyon_rock.gdshader"))
	Oasis._spawn_oasis_palms(scene, Vector3.ZERO, 30, 2)
	var shared := Lights.create_shared_resources()
	for i in 24:
		scene.add_child(Lights.build_wall_sconce(Vector3((i % 12) * 3 - 16, 2, -24 if i < 12 else 24), Vector3.BACK, shared))
	print("Decoration build us=", Time.get_ticks_usec() - start, " geometry nodes=", scene.find_children("*", "GeometryInstance3D", true, false).size())
	var tris := []
	var uvs: Array[Vector2] = []
	var verts: Array[Vector3] = []
	var faces := []
	for x in range(-16, 16, 2):
		for z in range(-24, 24, 2):
			var n := verts.size()
			verts.append_array([Vector3(x, 0, z), Vector3(x + 2, 0, z), Vector3(x + 2, 0, z + 2), Vector3(x, 0, z + 2)])
			faces.append([n, -1, n + 1, -1, n + 2, -1])
			faces.append([n, -1, n + 2, -1, n + 3, -1])
	mesh.mesh = scene._build_mesh_from_groups({"water": faces}, verts, uvs, [], tris)
	mesh.material_override = ShaderMaterial.new()
	mesh.material_override.shader = preload("res://shaders/flowing_water.gdshader")
	scene._spawn_water_volumes(tris, AABB(Vector3(-40, -8, -40), Vector3(80, 16, 80)), null, 0, null, 6)
	var player := preload("res://scenes/player/jk_player.tscn").instantiate()
	player.name = "1"
	root.add_child(player)
	player.set_physics_process(false)
	player.enter_water(scene.get_node("WaterVolume_0"))
	start = Time.get_ticks_usec()
	var hits := 0
	for i in 2000:
		player.position = Vector3((i * 13) % 34 - 16.5, -1, (i * 7) % 48 - 23.25)
		if player._swim_surface() == 0:
			hits += 1
	print("2000 swim queries us=", Time.get_ticks_usec() - start, " hits=", hits)
	# Verify the indexed lookup at grid boundaries, shared edges and padded corners.
	var pool := scene.get_node("WaterVolume_0")
	for x in range(-17, 18):
		for z in range(-25, 26):
			var inside := absi(x) <= 16 and absi(z) <= 24
			if pool.contains_surface(Vector2(x, z)) != inside:
				push_error("Pool membership mismatch at %d, %d" % [x, z])
				quit(1)
				return
	if hits != 1882:
		push_error("Unexpected swim hit count")
		quit(1)
		return
	player.free()
	if DisplayServer.get_name() != "headless":
		const Settings := preload("res://scripts/settings/user_settings.gd")
		Settings.render_percent = 70 if "--low" in OS.get_cmdline_user_args() else 100
		Settings.apply_graphics()
		var cam := Camera3D.new()
		scene.add_child(cam)
		for pos in [Vector3(0, 54, 47), Vector3(14, 2, 23)]:
			cam.position = pos
			cam.look_at(Vector3.ZERO)
			for frame in 8:
				await RenderingServer.frame_post_draw
			var times: Array[float] = []
			var last := Time.get_ticks_usec()
			for frame in 21:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
			times.sort()
			print("Viewport ", root.size, " scale=", root.scaling_3d_scale, " median ms=", times[10], " p95 ms=", times[19])
			print("View ", pos, " draws=", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " primitives=", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	quit()
