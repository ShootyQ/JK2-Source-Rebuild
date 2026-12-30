extends Node
class_name WaterWaveSim

# Real-time GPU 2D shallow-water wave simulation (ping-pong RGBA16F SubViewports).
# Waves physically propagate, interfere, and bounce off canyon walls & islands!
# Auto-scales resolution on Ultra (256x256) / Balanced (192x192) and disables cleanly on Laptop/GL (0% GPU cost).

const SIM_SHADER := preload("res://shaders/water_wave_sim.gdshader")
const MAX_IMPULSES := 8

var _vp_a: SubViewport
var _vp_b: SubViewport
var _mat_a: ShaderMaterial
var _mat_b: ShaderMaterial
var _water_mat: ShaderMaterial
var _mask_tex: ImageTexture

var _min_xz := Vector2.ZERO
var _size_xz := Vector2(1.0, 1.0)
var _grid_size: int = 256
var _flip: bool = false
var _active: bool = false
var _clear_frames: int = 4
var _awake_timer: float = 0.0
var _pending: Array[Vector4] = []


func setup(water_mat: ShaderMaterial, water_tris: Array) -> void:
	_water_mat = water_mat
	name = "WaterWaveSim"
	if water_tris.is_empty():
		return

	# Compute padded XZ bounds covering all water pools
	var min_x: float = 1e9
	var max_x: float = -1e9
	var min_z: float = 1e9
	var max_z: float = -1e9
	for wt in water_tris:
		var mn: Vector2 = wt["min_xz"]
		var mx: Vector2 = wt["max_xz"]
		min_x = minf(min_x, mn.x)
		max_x = maxf(max_x, mx.x)
		min_z = minf(min_z, mn.y)
		max_z = maxf(max_z, mx.y)
	var pad: float = 2.0
	_min_xz = Vector2(min_x - pad, min_z - pad)
	var span: float = maxf(max_x - min_x + pad * 2.0, max_z - min_z + pad * 2.0)
	_size_xz = Vector2(maxf(span, 4.0), maxf(span, 4.0))

	# Bake static 256x256 water mask from water triangles (white = water, black = canyon wall/shore)
	_mask_tex = _bake_water_mask(water_tris, 256)

	_vp_a = _make_sim_vp("WaveSimA")
	_vp_b = _make_sim_vp("WaveSimB")
	_mat_a = _vp_a.get_meta("sim_mat") as ShaderMaterial
	_mat_b = _vp_b.get_meta("sim_mat") as ShaderMaterial
	_mat_a.set_shader_parameter("water_mask", _mask_tex)
	_mat_b.set_shader_parameter("water_mask", _mask_tex)

	if _water_mat != null:
		_water_mat.set_shader_parameter(
			"wave_sim_bounds",
			Vector4(_min_xz.x, _min_xz.y, 1.0 / _size_xz.x, 1.0 / _size_xz.y)
		)
	if not is_in_group("graphics_listeners"):
		add_to_group("graphics_listeners")
	apply_graphics_quality()


func _make_sim_vp(vp_name: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = vp_name
	vp.disable_3d = true
	vp.use_hdr_2d = true
	vp.transparent_bg = false
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(_grid_size, _grid_size)
	add_child(vp)

	var rect := ColorRect.new()
	rect.color = Color(0.0, 0.0, 0.0, 0.0)
	rect.position = Vector2.ZERO
	rect.size = Vector2(_grid_size, _grid_size)
	var mat := ShaderMaterial.new()
	mat.shader = SIM_SHADER
	mat.set_shader_parameter("texel_size", Vector2(1.0 / float(_grid_size), 1.0 / float(_grid_size)))
	mat.set_shader_parameter("reset_sim", 1.0)
	rect.material = mat
	vp.add_child(rect)
	vp.set_meta("sim_mat", mat)
	vp.set_meta("sim_rect", rect)
	return vp


func apply_graphics_quality() -> void:
	var fp: bool = JKUserSettings.is_forward_plus()
	var q: String = JKUserSettings.effective_quality()
	_active = fp and q != "laptop"
	var target_res: int = 256 if q == "ultra" else 192
	if _active and target_res != _grid_size and _vp_a != null and _vp_b != null:
		_grid_size = target_res
		var sz := Vector2i(_grid_size, _grid_size)
		_vp_a.size = sz
		_vp_b.size = sz
		(_vp_a.get_meta("sim_rect") as ColorRect).size = Vector2(_grid_size, _grid_size)
		(_vp_b.get_meta("sim_rect") as ColorRect).size = Vector2(_grid_size, _grid_size)
		var ts := Vector2(1.0 / float(_grid_size), 1.0 / float(_grid_size))
		_mat_a.set_shader_parameter("texel_size", ts)
		_mat_b.set_shader_parameter("texel_size", ts)
		_clear_frames = 4
	if not _active:
		if _vp_a != null:
			_vp_a.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _vp_b != null:
			_vp_b.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		_clear_frames = 4
	if _water_mat != null:
		_water_mat.set_shader_parameter("use_wave_sim", 1.0 if _active else 0.0)


func is_active() -> bool:
	return _active


func add_impulse(world_pos: Vector3, strength: float, radius_m: float = 0.85) -> void:
	if not _active or _size_xz.x <= 0.01:
		return
	var u: float = (world_pos.x - _min_xz.x) / _size_xz.x
	var v: float = (world_pos.z - _min_xz.y) / _size_xz.y
	if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0:
		return
	var rad_uv: float = clampf(radius_m / _size_xz.x, 0.008, 0.14)
	# Negative impulse creates a physical downward impact cavity that rebounds into a rolling crest!
	var amp: float = clampf(-strength, -1.45, 1.45)
	if _pending.size() < MAX_IMPULSES:
		_pending.append(Vector4(u, v, rad_uv, amp))
	_awake_timer = 14.0


func _physics_process(delta: float) -> void:
	if not _active or _vp_a == null or _vp_b == null or _water_mat == null:
		return
	if _clear_frames > 0:
		_clear_frames -= 1
		_mat_a.set_shader_parameter("reset_sim", 1.0)
		_mat_b.set_shader_parameter("reset_sim", 1.0)
		_vp_a.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vp_b.render_target_update_mode = SubViewport.UPDATE_ONCE
		_water_mat.set_shader_parameter("wave_sim_tex", _vp_a.get_texture())
		return
	if _awake_timer <= 0.0 and _pending.is_empty():
		return
	_awake_timer = maxf(0.0, _awake_timer - delta)

	var src_vp: SubViewport = _vp_a if not _flip else _vp_b
	var dst_vp: SubViewport = _vp_b if not _flip else _vp_a
	var dst_mat: ShaderMaterial = _mat_b if not _flip else _mat_a
	_flip = not _flip

	dst_mat.set_shader_parameter("reset_sim", 0.0)
	dst_mat.set_shader_parameter("prev_state", src_vp.get_texture())
	var count: int = mini(_pending.size(), MAX_IMPULSES)
	dst_mat.set_shader_parameter("impulse_count", count)
	if count > 0:
		var packed: Array[Vector4] = []
		packed.resize(MAX_IMPULSES)
		for i in range(MAX_IMPULSES):
			packed[i] = _pending[i] if i < count else Vector4.ZERO
		dst_mat.set_shader_parameter("impulses", packed)
		_pending.clear()

	dst_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_water_mat.set_shader_parameter("wave_sim_tex", dst_vp.get_texture())


func _bake_water_mask(water_tris: Array, res: int) -> ImageTexture:
	var img := Image.create(res, res, false, Image.FORMAT_R8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	var inv_sx: float = float(res) / _size_xz.x
	var inv_sz: float = float(res) / _size_xz.y

	for wt in water_tris:
		var fp: PackedVector2Array = wt["footprint"]
		if fp.size() < 3:
			continue
		var a := Vector2((fp[0].x - _min_xz.x) * inv_sx, (fp[0].y - _min_xz.y) * inv_sz)
		var b := Vector2((fp[1].x - _min_xz.x) * inv_sx, (fp[1].y - _min_xz.y) * inv_sz)
		var c := Vector2((fp[2].x - _min_xz.x) * inv_sx, (fp[2].y - _min_xz.y) * inv_sz)
		var x0: int = clampi(int(floorf(minf(a.x, minf(b.x, c.x)))), 0, res - 1)
		var x1: int = clampi(int(ceilf(maxf(a.x, maxf(b.x, c.x)))), 0, res - 1)
		var y0: int = clampi(int(floorf(minf(a.y, minf(b.y, c.y)))), 0, res - 1)
		var y1: int = clampi(int(ceilf(maxf(a.y, maxf(b.y, c.y)))), 0, res - 1)
		var denom: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(denom) < 0.0001:
			continue
		var inv_d: float = 1.0 / denom
		for py in range(y0, y1 + 1):
			var fy: float = float(py) + 0.5
			for px in range(x0, x1 + 1):
				var fx: float = float(px) + 0.5
				var w1: float = ((b.y - c.y) * (fx - c.x) + (c.x - b.x) * (fy - c.y)) * inv_d
				if w1 < -0.02:
					continue
				var w2: float = ((c.y - a.y) * (fx - c.x) + (a.x - c.x) * (fy - c.y)) * inv_d
				if w2 < -0.02 or (w1 + w2) > 1.02:
					continue
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)
