extends SubViewportContainer

const Profiles := preload("res://scripts/player/character_profiles.gd")
const Models := preload("res://scripts/maps/pickup_models.gd")
const Visual := preload("res://scripts/weapons/lightsaber_visual.gd")
var _view := SubViewport.new()
var _turntable := Node3D.new()
var _speed := 0.0


func setup(is_saber: bool, id: String, pack := false) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.size = Vector2i(size)
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.43 if is_saber else 2.12
	camera.position = Vector3(0, 0.52 if is_saber else 0.94, 4)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6e4ff")
	env.ambient_light_energy = 0.65
	camera.environment = env
	_view.add_child(camera)
	for angle in [-35, 145]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-25, angle, 0)
		lamp.light_color = Color("ffe3c1") if angle < 0 else Color("7cbaff")
		lamp.light_energy = 1.5
		_view.add_child(lamp)
	_view.add_child(_turntable)
	if pack:
		camera.size = 0.94
		camera.position.y = 0
		change_pack(id)
	else:
		change(is_saber, id)


func change_pack(id: String) -> void:
	for child in _turntable.get_children():
		child.free()
	var model := Models.build(id)
	_turntable.add_child(model)
	_turntable.rotation.y = 0
	_speed = 0.0 if model is Sprite3D else 0.55


func change(is_saber: bool, id: String) -> void:
	for child in _turntable.get_children():
		_turntable.remove_child(child)
		child.queue_free()
	if is_saber:
		var preset: Dictionary = Profiles.SABERS[id]
		var parts := Visual.build_saber(preset.color, false, "", Vector3.ZERO, preset.hilt)
		_turntable.add_child(parts.root)
		_speed = 0.65
	else:
		var model: Dictionary = Profiles.MODELS[id]
		var scene := load(model.model) as PackedScene
		var actor := scene.instantiate()
		_turntable.add_child(actor)
		var animations := actor.find_children("*", "AnimationPlayer", true, false)
		if not animations.is_empty():
			var player := animations[0] as AnimationPlayer
			player.play(model.idle)
		_turntable.rotation.y = -0.35
		_speed = 0.31


func _process(delta: float) -> void:
	_turntable.rotate_y(_speed * delta)
