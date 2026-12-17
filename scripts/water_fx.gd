extends RefCounted

# Keep material variants alive after the loading viewport is released.
# Only immutable geometry/materials are shared. Each ripple has its own clock.
const RIPPLE_SHADER := preload("res://shaders/water_ripple_ring.gdshader")
const SMOKE_SHADER := preload("res://shaders/soft_smoke_puff.gdshader")
const Audio := preload("res://scripts/audio/jk_audio.gd")

static var _spray: SphereMesh
static var _drops: BoxMesh
static var _mist: QuadMesh
static var _ring: QuadMesh


static func spray() -> SphereMesh:
	if _spray != null:
		return _spray
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.84, 0.95, 0.99, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	sphere.material = mat
	_spray = sphere
	return _spray


static func drops() -> BoxMesh:
	if _drops != null:
		return _drops
	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.022, 0.18, 0.022)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.vertex_color_use_as_albedo = true
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mesh.material = dmat
	_drops = drop_mesh
	return _drops


static func mist() -> QuadMesh:
	if _mist != null:
		return _mist
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	quad.material = mat
	_mist = quad
	return _mist


static func ring() -> QuadMesh:
	if _ring != null:
		return _ring
	var quad := QuadMesh.new()
	quad.size = Vector2(2.3, 2.3)
	_ring = quad
	return _ring


# Preload alone leaves GL compilation until the first visible draw. Render
# the same particle and mesh formats in an isolated world, without gameplay.
static func prepare(parent: Node) -> void:
	Audio.load_wav("water_splash.wav")
	if DisplayServer.get_name() == "headless":
		return
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(view)
	var camera := Camera3D.new()
	camera.position.z = 2.0
	view.add_child(camera)
	var ripple := MeshInstance3D.new()
	ripple.mesh = ring()
	var material := ShaderMaterial.new()
	material.shader = RIPPLE_SHADER
	material.set_shader_parameter("progress", 0.3)
	ripple.material_override = material
	view.add_child(ripple)
	for mesh in [spray(), drops(), mist()]:
		var particles := CPUParticles3D.new()
		particles.mesh = mesh
		particles.amount = 4
		particles.gravity = Vector3.ZERO
		particles.preprocess = 0.5
		view.add_child(particles)
	# Allow particle transforms to reach the renderer before releasing the world.
	for frame in 3:
		await RenderingServer.frame_post_draw
	view.queue_free()
