extends Node
class_name WaterPlanarReflection

# Ultra-only half-resolution planar reflection viewport for realistic oasis water.
# Automatically disables itself (0% GPU cost) on Balanced, Laptop, and OpenGL Compatibility!

var _viewport: SubViewport
var _refl_cam: Camera3D
var _water_mat: ShaderMaterial
var _water_heights: PackedFloat32Array = PackedFloat32Array()
var _active: bool = false
var _last_size: Vector2i = Vector2i.ZERO


func setup(water_mat: ShaderMaterial, water_heights: PackedFloat32Array) -> void:
	_water_mat = water_mat
	_water_heights = water_heights
	name = "WaterPlanarReflection"

	_viewport = SubViewport.new()
	_viewport.name = "PlanarReflViewport"
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.use_taa = false
	_viewport.scaling_3d_scale = 1.0
	_viewport.size = Vector2i(640, 360)
	add_child(_viewport)

	_refl_cam = Camera3D.new()
	_refl_cam.name = "PlanarReflCamera"
	# Exclude visual layer 2 (water surfaces) so water never reflects itself.
	_refl_cam.cull_mask = 0xFFFFD
	_refl_cam.current = true
	_viewport.add_child(_refl_cam)

	if _water_mat != null:
		_water_mat.set_shader_parameter("planar_refl_tex", _viewport.get_texture())
	if not is_in_group("graphics_listeners"):
		add_to_group("graphics_listeners")
	apply_graphics_quality()


func apply_graphics_quality() -> void:
	var want_active: bool = JKUserSettings.is_forward_plus() and JKUserSettings.effective_quality() == "ultra"
	_active = want_active
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _active else SubViewport.UPDATE_DISABLED
	if _water_mat != null:
		_water_mat.set_shader_parameter("use_planar_refl", 1.0 if _active else 0.0)


func _process(_delta: float) -> void:
	if not _active or _viewport == null or _refl_cam == null or _water_mat == null:
		return
	var main_vp: Viewport = get_viewport()
	if main_vp == null:
		return
	var main_cam: Camera3D = main_vp.get_camera_3d()
	if main_cam == null:
		return

	# Match main viewport aspect at half resolution (fast on RTX 4060, crisp on rippled water).
	var main_sz: Vector2i = main_vp.get_visible_rect().size
	var target_sz := Vector2i(maxi(320, int(main_sz.x * 0.5)), maxi(180, int(main_sz.y * 0.5)))
	if target_sz != _last_size:
		_last_size = target_sz
		_viewport.size = target_sz

	# Pick the closest water surface below the camera so reflections match both upper and lower pools.
	var cam_pos: Vector3 = main_cam.global_position
	var plane_y: float = _pick_plane_y(cam_pos.y)
	if cam_pos.y <= plane_y + 0.08:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_water_mat.set_shader_parameter("use_planar_refl", 0.0)
		return
	if _viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_water_mat.set_shader_parameter("use_planar_refl", 1.0)
	_water_mat.set_shader_parameter("planar_plane_y", plane_y)

	_refl_cam.fov = main_cam.fov
	_refl_cam.near = main_cam.near
	_refl_cam.far = main_cam.far

	# Mirror camera position & right-handed basis across horizontal plane y = plane_y.
	var b: Basis = main_cam.global_transform.basis
	var rx := Vector3(-b.x.x, b.x.y, -b.x.z)
	var ry := Vector3(b.y.x, -b.y.y, b.y.z)
	var rz := Vector3(b.z.x, -b.z.y, b.z.z)
	var refl_pos := Vector3(cam_pos.x, 2.0 * plane_y - cam_pos.y, cam_pos.z)
	_refl_cam.global_transform = Transform3D(Basis(rx, ry, rz).orthonormalized(), refl_pos)


func _pick_plane_y(cam_y: float) -> float:
	if _water_heights.is_empty():
		return -10.0
	var best_y: float = _water_heights[0]
	var best_dist: float = 1e9
	for h in _water_heights:
		if h < cam_y - 0.05:
			var d: float = cam_y - h
			if d < best_dist:
				best_dist = d
				best_y = h
	return best_y
