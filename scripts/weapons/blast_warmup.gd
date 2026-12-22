extends RefCounted

const NeutralFX := preload("res://scripts/player/neutral_fx.gd")
const Thermal := preload("res://scripts/weapons/thermal_detonator.gd")
const Audio := preload("res://scripts/audio/jk_audio.gd")


static func prepare(parent: Node) -> void:
	for clip in ["explosion.wav", "expl_07.wav", "water_splash.wav"]:
		Audio.load_wav(clip)
	if DisplayServer.get_name() == "headless":
		return
	# Exercise real materials, mesh formats and particle variants, with no
	# gameplay, sound playback or shared physics in the match world.
	var view := SubViewport.new()
	view.size = Vector2i(96, 96)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(0, 3, 6)
	camera.look_at(Vector3.ZERO)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	floor_mesh.mesh = plane
	view.add_child(floor_mesh)
	floor_mesh.create_trimesh_collision()
	floor_mesh.get_child(0).add_to_group("oasis_terrain")
	floor_mesh.get_child(0).set_meta("oasis_faces", preload("res://scripts/maps/oasis_faces.gd").new(plane, Transform3D.IDENTITY))
	await parent.get_tree().physics_frame
	await parent.get_tree().physics_frame
	var vision := NeutralFX.overlay(view)
	vision.material.set_shader_parameter("launch", 0.65)
	NeutralFX.launch(view, Vector3.ZERO, false)
	NeutralFX.launch(view, Vector3.RIGHT, true)
	var target := Node3D.new()
	view.add_child(target)
	NeutralFX.pull(target, Vector3.LEFT * 2.0, null)
	preload("res://scripts/player/light_fx.gd").warm(view)
	var dark := preload("res://scripts/player/dark_fx.gd").new()
	view.add_child(dark)
	dark.impact(view, Vector3.ZERO)
	dark.strike(Vector3.UP, Vector3.RIGHT, true)
	dark.eyes.show()
	dark.collar.show()
	const Ion = preload("res://scripts/weapons/concussion_fx.gd")
	for focused in [false, true]:
		Ion.fire(view, Vector3(0, 1, 3), Vector3.ZERO, focused, Vector3.ZERO, 4.5)
	var effect := Thermal.new()
	view.add_child(effect)
	effect.set_physics_process(false)
	effect._spawn_water_geyser(view, Vector3.ZERO)
	effect._blast_effects(view, Vector3.UP * 0.1, "")
	Ion._blast(view, Vector3.UP * 0.09, Vector3.UP, 4.5)
	for frame in 4:
		await RenderingServer.frame_post_draw
	view.queue_free()
