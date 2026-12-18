extends Node3D

const FX := preload("res://scripts/player/neutral_fx.gd")
const Water := preload("res://scripts/water_fx.gd")
const Settings := preload("res://scripts/settings/user_settings.gd")
const ENERGY := preload("res://shaders/dark_energy.gdshader")
const BLUE := Color("72baff")
const PLASMA := Color("fc51cb")
const RED := Color("ff4221")
const LIGHT_LIMIT := 4

var eyes := Node3D.new()
var collar := Node3D.new()
var struggling := false
var _rest := Vector3.ZERO
var _bones := {}


static func strength() -> float:
	return 0.32 if Settings.reduced_flashes else 1.0


static func material(mode: int, color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ENERGY
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("power", strength())
	return m


static func mesh_node(parent: Node, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _ready() -> void:
	add_child(eyes)
	add_child(collar)
	eyes.hide()
	collar.hide()
	var glow := material(1, RED)
	for sign_x in [-1, 1]:
		var eye := mesh_node(eyes, FX.filament(), glow)
		eye.position.x = sign_x * 0.037
		eye.scale = Vector3(0.058, 0.028, 0.045)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.18
	for i in 2:
		var band := mesh_node(collar, ring, material(1, Color("ba47ff")))
		band.rotation.z = 0.32 if i else -0.32


func bone_point(key: String, fallback: Vector3) -> Vector3:
	var skeleton: Skeleton3D = get_parent()._skeleton
	if not skeleton:
		return fallback
	if not _bones.has(key):
		_bones[key] = -1
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).ends_with(key):
				_bones[key] = i
				break
	var id: int = _bones[key]
	return skeleton.to_global(skeleton.get_bone_global_pose(id).origin) if id >= 0 else fallback


func update_pose(grip: bool, sight: bool, time: float) -> void:
	var rig: Node3D = get_parent()._char_rig
	if not rig:
		return
	if grip and not struggling:
		_rest = rig.position
	elif not grip and struggling:
		rig.position = _rest
	struggling = grip
	collar.visible = grip and rig.visible
	eyes.visible = sight and rig.visible
	if grip:
		# Jolt the model only. Movement, head aim and hitboxes stay authoritative.
		rig.position = _rest + Vector3(sin(time*37.0)*0.034, 0.05+sin(time*19.0)*0.03, 0)
		collar.global_position = bone_point("Neck", to_global(Vector3.UP*1.5))
		collar.rotation.y = time * 6.0
		collar.scale = Vector3.ONE * (1.0 + 0.13*sin(time*15.0))
	if eyes.visible:
		var origin := bone_point("Head", to_global(Vector3.UP * 1.6))
		var frame := global_basis.rotated(Vector3.UP, PI)
		if _bones.get("Head", -1) >= 0:
			var sk: Skeleton3D = get_parent()._skeleton
			frame = (sk.global_basis * sk.get_bone_global_pose(_bones.Head).basis).orthonormalized()
		eyes.global_transform = Transform3D(frame, origin + frame * Vector3(0,0.135,0.135))
		eyes.scale = Vector3.ONE * (1.0 + 0.12*sin(time*12.0))


static func lamp(parent: Node3D, color: Color, radius: float, energy: float, duration := 0.0) -> void:
	if parent.get_tree().get_node_count_in_group("dark_lamp") >= LIGHT_LIMIT:
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = radius
	light.light_energy = energy * strength()
	light.shadow_enabled = false
	parent.add_child(light)
	light.add_to_group("dark_lamp")
	if duration > 0:
		light.create_tween().tween_property(light, "light_energy", 0.0, duration)


static func expire(node: Node, seconds: float) -> void:
	var life := node.create_tween()
	life.tween_interval(seconds)
	life.tween_callback(node.queue_free)


static func pulse(parent: Node, tint: Color, radius: float, duration: float) -> void:
	var mat := material(2, tint)
	var shell := mesh_node(parent, SphereMesh.new(), mat)
	shell.scale = Vector3.ONE * 0.12
	var tween := shell.create_tween()
	tween.tween_property(shell, "scale", Vector3.ONE*radius*2, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(t: float): mat.set_shader_parameter("power", t), strength(), 0.0, duration)
	tween.tween_callback(shell.queue_free)


# A single draw for all the forks, including a soft falloff on each side.
static func segment(mesh: ImmediateMesh, a: Vector3, b: Vector3, view: Vector3, width: float) -> void:
	var side := (b-a).cross(view).normalized() * width
	for i in [0,1,2,2,1,3]:
		mesh.surface_set_uv(Vector2(i % 2, 0))
		mesh.surface_add_vertex((a if i < 2 else b) + (side if i % 2 else -side))


func strike(start: Vector3, end: Vector3, lightning: bool) -> void:
	var first_person: bool = get_parent() is SubViewport or (get_parent().is_multiplayer_authority() and not get_parent().is_third_person)
	var hand := start
	if lightning and not first_person:
		hand = bone_point("LeftHand", start)
	elif lightning:
		hand -= global_basis.x * 0.26
	elif eyes.visible:
		hand = eyes.global_position
	var color := BLUE if lightning else RED
	var root := FX.anchor(self, "Lightning" if lightning else "SightHit", end)
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_position - end if camera else Vector3.BACK
	var mesh := ImmediateMesh.new()
	var mat := material(0, color)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for finger in (3 if lightning else 1):
		var origin := hand
		if lightning and not first_person:
			origin = bone_point(["LeftHandIndex3","LeftHandMiddle3","LeftHandPinky3"][finger], hand)
		var previous := origin - end
		var count := 22 if lightning else 1
		for j in range(1, count+1):
			var t := float(j)/count
			var point := (origin-end)*(1.0-t)
			if j < count:
				point += Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*0.26*sin(PI*t)
			segment(mesh, previous, point, view-previous, 0.072 if lightning else 0.042)
			if lightning and j % 6 == 3:
				var tip := point + Vector3(rng.randf_range(-0.6,0.6),rng.randf_range(-0.6,0.6),0)
				segment(mesh, point, tip, view-point, 0.032)
				segment(mesh, tip, tip+(tip-previous).normalized()*0.28, view-tip, 0.018)
			previous = point
	mesh.surface_end()
	var ribbon := mesh_node(root, mesh, mat)
	var fade := ribbon.create_tween()
	fade.tween_method(func(v: float): mat.set_shader_parameter("power", v), strength(), 0.0, 0.22)
	fade.tween_callback(ribbon.queue_free)
	if lightning:
		lamp(root, BLUE, 5, 2.6, 0.24)
		for map in get_tree().get_nodes_in_group("force_water"):
			if map.get_world_3d() == get_world_3d():
				map.reflect_lightning(hand, end, strength())
	else:
		pulse(root, RED, 0.82, 0.36)
	sparks(root, color)
	expire(root, 0.5)


static func sparks(root: Node3D, color: Color) -> void:
	FX.burst(root, Water.drops(), Color(color, strength()), 18, 4.8, 115, 8, 0.83, 0.42)


static func plasma(orb: MeshInstance3D) -> void:
	orb.material_override = material(1, PLASMA)
	lamp(orb, PLASMA, 5.5, 2.2)


static func impact(parent: Node, point: Vector3) -> void:
	var root := FX.anchor(parent, "PlasmaImpact", point)
	pulse(root, PLASMA, 6, 0.56)
	lamp(root, PLASMA, 12, 5, 0.48)
	sparks(root, PLASMA)
	expire(root, 0.65)
	for pool in parent.get_tree().get_nodes_in_group("force_pool"):
		var y: float = pool.get_meta("surface_y")
		if pool.get_world_3d() == root.get_world_3d() and absf(y-point.y) <= 3.0 and pool.contains_surface(Vector2(point.x,point.z)):
			var surface := Vector3(point.x,y,point.z)
			FX.launch(parent, surface, true)
			pool.get_parent().add_water_wave(surface, Vector2.ZERO, 1.0)
			break


static func debris(parent: Node, pos: Vector3, kind: String, hit: bool) -> void:
	var root := FX.anchor(parent, "PropImpact" if hit else "PropLift", pos)
	var tint := Color("c99463ac") if kind == "rock" else Color("8295a878")
	FX.burst(root, Water.mist(), tint, 12 if hit else 6, 2.6, 87, 2, 0.86, 0.55)
	if hit and kind != "rock":
		sparks(root, Color("ffaf42") if kind == "scrap" else BLUE)
	elif hit:
		FX.burst(root, Water.spray(), Color("b37852"), 14, 4, 75, 12, 0.08, 0.46)
	expire(root, 0.7)
