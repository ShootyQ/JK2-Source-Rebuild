extends Node3D

const Settings := preload("res://scripts/settings/user_settings.gd")
const MOTES := preload("res://shaders/light_motes.gdshader")
const WARD := preload("res://shaders/light_ward.gdshader")
const VEIL := preload("res://shaders/light_veil.gdshader")
enum Mode { HEAL, INTAKE, PROTECT, ABSORB, SPARKS }
const COUNTS := [72, 36, 64, 28, 32]
const INTAKE_TIME := 0.31
const RIPPLE_TIME := 0.48
static var _batches := {}
var motes: Array[MultiMeshInstance3D] = []
var ward := MeshInstance3D.new()
var veil := ShaderMaterial.new()
var _original := {}
var hits := PackedVector4Array()
var _next_hit := 0
var intake_left := 0.0
var _intensity := -1.0


func _ready() -> void:
	position.y = 1.04
	for mode in COUNTS.size():
		if not _batches.has(mode):
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = QuadMesh.new()
			batch.instance_count = COUNTS[mode]
			for i in batch.instance_count:
				batch.set_instance_transform(i, Transform3D.IDENTITY)
			batch.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
			_batches[mode] = batch
		var swarm := MultiMeshInstance3D.new()
		swarm.multimesh = _batches[mode]
		var mat := ShaderMaterial.new()
		mat.shader = MOTES
		mat.set_shader_parameter("mode", mode)
		swarm.material_override = mat
		swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		swarm.hide()
		add_child(swarm)
		motes.append(swarm)
	var surface := SphereMesh.new()
	surface.radius = 1.06
	surface.height = 2.12
	surface.radial_segments = 32
	surface.rings = 16
	ward.mesh = surface
	var shell := ShaderMaterial.new()
	shell.shader = WARD
	ward.material_override = shell
	ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ward.hide()
	add_child(ward)
	veil.shader = VEIL
	reset()


func reset() -> void:
	intake_left = 0
	hits.resize(4)
	hits.fill(Vector4(0, 0, 0, 1))
	ward.material_override.set_shader_parameter("hits", hits)
	ward.hide()
	for swarm in motes:
		swarm.hide()
	_restore()


func _restore() -> void:
	for mesh in _original:
		if is_instance_valid(mesh):
			mesh.material_override = _original[mesh][0]
			mesh.material_overlay = _original[mesh][1]
			mesh.cast_shadow = _original[mesh][2]
	_original.clear()


func _cloak(meshes: Array, revealed: bool) -> void:
	if not _original.is_empty():
		return
	veil.set_shader_parameter("revealed", revealed)
	for mesh in meshes:
		_original[mesh] = [mesh.material_override, mesh.material_overlay, mesh.cast_shadow]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if revealed:
			mesh.material_overlay = veil
		else:
			mesh.material_override = veil


func intercept(point: Vector3) -> void:
	var dir := to_local(point).normalized()
	hits[_next_hit] = Vector4(dir.x, dir.y, dir.z, 0.0)
	_next_hit = (_next_hit + 1) % hits.size()
	ward.material_override.set_shader_parameter("hits", hits)


func absorb(source: Vector3) -> void:
	var dir := to_local(source).normalized()
	if dir.is_zero_approx():
		dir = Vector3.FORWARD
	motes[Mode.INTAKE].material_override.set_shader_parameter("incoming", dir)
	intake_left = INTAKE_TIME


func update_fx(delta: float, heal: float, shield: bool, absorb_active: bool, cloak: bool, revealed: bool, meshes: Array) -> void:
	var brightness := 0.48 if Settings.reduced_flashes else 1.0
	if _intensity != brightness:
		_intensity = brightness
		for swarm in motes:
			swarm.material_override.set_shader_parameter("intensity", brightness)
		ward.material_override.set_shader_parameter("intensity", brightness)
		veil.set_shader_parameter("intensity", brightness)
	if cloak:
		_cloak(meshes, revealed)
	elif not _original.is_empty():
		_restore()
	motes[Mode.SPARKS].visible = cloak
	motes[Mode.HEAL].visible = heal > 0
	if heal > 0:
		motes[Mode.HEAL].material_override.set_shader_parameter("progress", 1.0 - heal)
	motes[Mode.ABSORB].visible = absorb_active
	intake_left = maxf(0.0, intake_left - delta)
	motes[Mode.INTAKE].visible = intake_left > 0
	if intake_left > 0:
		motes[Mode.INTAKE].material_override.set_shader_parameter("progress", 1.0 - intake_left / INTAKE_TIME)
	ward.visible = shield
	motes[Mode.PROTECT].visible = shield
	var dirty := false
	for i in hits.size():
		if hits[i].w < 1.0:
			hits[i].w = minf(1.0, hits[i].w + delta / RIPPLE_TIME)
			dirty = true
	if dirty:
		ward.material_override.set_shader_parameter("hits", hits)


static func warm(view: SubViewport) -> void:
	var fx := new()
	view.add_child(fx)
	var sample := MeshInstance3D.new()
	sample.mesh = SphereMesh.new()
	view.add_child(sample)
	fx.absorb(Vector3.RIGHT)
	fx.intercept(Vector3.BACK)
	fx.update_fx(0.1, 0.55, true, true, true, false, [sample])
