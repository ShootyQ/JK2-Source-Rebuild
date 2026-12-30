extends MeshInstance3D

# One additive mesh for the whole bank, with a hot filament, corona and
# branching streamers. No per-segment nodes, textures or shadow passes.
const Settings := preload("res://scripts/settings/user_settings.gd")
var mat := ShaderMaterial.new()
var ribbon := ImmediateMesh.new()
var rng := RandomNumberGenerator.new()
var eye := Vector3.ZERO
var ends: PackedVector3Array
var route: PackedVector3Array
var lights: Array[OmniLight3D] = []
var frame := -1


# Keep the ends inside the recesses and the middle at chest height.
# The damage test samples this same curve before visual jitter.
func crossing(i: int, t: float) -> Vector3:
	var blend := smoothstep(0.0,0.12,minf(t,1.0-t))
	return ends[i].lerp(ends[i+1],t).lerp(route[i].lerp(route[i+1],t),blend)


func setup(points: PackedVector3Array, path: PackedVector3Array) -> void:
	route = path
	ends = points
	mesh = ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.shader = preload("res://shaders/ramp_arc.gdshader")
	material_override = mat
	for i in range(0,6,2):
		var lamp := OmniLight3D.new()
		lamp.position = crossing(i,0.5)
		lamp.light_color = Color(0.15,0.55,1.0)
		lamp.omni_range = ends[i].distance_to(ends[i+1]) * 0.7 + 1.2
		add_child(lamp)
		lights.append(lamp)
	hide()


func _stroke(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var axis := a.direction_to(b)
	var side := axis.cross(eye-a).normalized() * width
	var half_length := a.distance_to(b)/(2.0*width)
	ribbon.surface_set_color(color)
	ribbon.surface_set_uv2(Vector2(half_length,0))
	for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		ribbon.surface_set_uv(Vector2(corner.x*(half_length+1.0),corner.y))
		ribbon.surface_add_vertex((a if corner.x < 0 else b) + side*corner.y + axis*(width*corner.x))


func _strand(a: Vector3, b: Vector3, spread: float, count: int, main: bool, index := -1) -> void:
	var across := (b-a).cross(Vector3.UP).normalized()
	var prev := a
	var bend := rng.randf_range(-spread,spread)
	for j in range(1,count+1):
		var t := float(j)/count
		var center := crossing(index,t) if index >= 0 else a.lerp(b,t)
		var next := center + sin(t*PI) * (Vector3.UP * (bend + rng.randf_range(-spread,spread)) + across * rng.randf_range(-spread,spread))
		if main:
			_stroke(prev,next,0.32,Color(0.23,0.27,1,0.14))
			_stroke(prev,next,0.105,Color(0.08,0.65,1,0.65))
			if j % 5 == 2:
				_strand(next,next + (b-a).normalized()*0.43 + Vector3.UP*rng.randf_range(-0.52,0.52),0.075,5,false)
		_stroke(prev,next,0.039 if main else 0.016,Color(0.91,1,1) if main else Color(0.36,0.78,1,0.89))
		prev = next


func display(remaining: float) -> void:
	if remaining <= 0:
		hide()
		frame = -1
		return
	show()
	var step := int(remaining * (10 if Settings.reduced_flashes else 30))
	if step == frame:
		return
	frame = step
	var camera := get_viewport().get_camera_3d()
	eye = to_local(camera.global_position) if camera else Vector3.BACK * 5
	var strength := minf(1,remaining * 14) * (0.62 if step == 5 else 1.0)
	mat.set_shader_parameter("energy",strength * (0.57 if Settings.reduced_flashes else 1.0))
	ribbon.clear_surfaces()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,6,2):
		var a := ends[i]
		var b := ends[i+1]
		lights[i/2].light_energy = 0.0 if Settings.reduced_flashes else 4.5 * strength
		_strand(a,b,0.14,24,true,i)
		_strand(a,b,0.24,20,false,i)
		for port in [a,b]:
			for j in 7:
				var spark := Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))
				_stroke(port,port + spark * 0.25,0.012,Color(0.6,0.88,1))
	ribbon.surface_end()
