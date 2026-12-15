extends CharacterBody3D

# JK: DF2-inspired fast, snappy movement + Force Jump, Force Speed, and 3D Swimming!
@export var base_speed: float = 8.5
@export var force_speed_multiplier: float = 1.75
@export var ground_accel: float = 14.0
@export var air_accel: float = 5.0
@export var jump_velocity: float = 6.2
@export var force_jump_velocity: float = 11.5
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0022

@export var swim_speed: float = 6.5
@export var swim_accel: float = 8.0
@export var water_drag: float = 3.2

@export var max_mana: float = 100.0
@export var mana_regen_rate: float = 14.0
@export var force_speed_cost: float = 22.0
@export var force_jump_cost: float = 18.0

var health: float = 100.0
var shields: float = 100.0
var force_mana: float = 100.0
var is_third_person: bool = false
var saber_active: bool = true

# Swimming state (driven by Area3D water volumes calling enter_water / exit_water)
var _water_zones: int = 0
var _water_surface_y: float = -9999.0
var is_in_water: bool = false
var is_submerged: bool = false

@onready var head: Node3D = $Head
@onready var spring_arm: SpringArm3D = $Head/SpringArm3D
@onready var camera: Camera3D = $Head/SpringArm3D/Camera3D
@onready var saber_blade: MeshInstance3D = $Head/SaberPivot/Blade
@onready var saber_light: OmniLight3D = $Head/SaberPivot/BladeLight
@onready var jk_hud: CanvasLayer = $JKHUD


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())


func _ready() -> void:
	if is_multiplayer_authority():
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.current = false
		jk_hud.visible = false
	_apply_camera_mode()
	_apply_saber_state()


func enter_water(surface_y: float) -> void:
	var was_in := is_in_water
	_water_zones += 1
	_water_surface_y = maxf(_water_surface_y, surface_y) if _water_zones > 1 else surface_y
	is_in_water = true
	if not was_in and velocity.y < -2.0:
		_spawn_water_splash(Vector3(global_position.x, surface_y + 0.05, global_position.z), clampf(-velocity.y * 0.12, 0.6, 1.8))
	# Soften splash-down vertical velocity
	velocity.y *= 0.35


func exit_water() -> void:
	var prev_y := _water_surface_y
	_water_zones = maxi(0, _water_zones - 1)
	if _water_zones == 0:
		if velocity.y > 2.5 and prev_y > -9000.0:
			_spawn_water_splash(Vector3(global_position.x, prev_y + 0.05, global_position.z), 0.9)
		is_in_water = false
		is_submerged = false
		_water_surface_y = -9999.0


func _spawn_water_splash(pos: Vector3, intensity: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = int(18 * intensity)
	p.lifetime = 0.65
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 48.0
	p.initial_velocity_min = 2.4 * intensity
	p.initial_velocity_max = 5.2 * intensity
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.18

	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.95, 0.99, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	sphere.material = mat
	p.mesh = sphere

	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-82.0), deg_to_rad(82.0))

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("toggle_camera"):
		is_third_person = not is_third_person
		_apply_camera_mode()

	if event.is_action_pressed("primary_attack") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		saber_active = not saber_active
		_sync_saber.rpc(saber_active)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	# Force Speed (hold Shift)
	var speed_boost := false
	if Input.is_action_pressed("force_speed") and force_mana > 2.0:
		speed_boost = true
		force_mana = max(0.0, force_mana - force_speed_cost * delta)
	else:
		force_mana = min(max_mana, force_mana + mana_regen_rate * delta)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if is_in_water:
		# Check if camera eye is actually underwater for screen tint
		is_submerged = camera.global_position.y < (_water_surface_y - 0.05)

		# 3D swimming along the direction you are looking
		var cam_basis := camera.global_transform.basis
		var forward := -cam_basis.z
		var right := cam_basis.x
		var swim_dir := (right * input_dir.x - forward * input_dir.y)

		var swim_up := Input.is_action_pressed("jump")
		var swim_down := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)
		if swim_up:
			swim_dir.y += 1.0
		if swim_down:
			swim_dir.y -= 1.0

		if swim_dir.length_squared() > 0.001:
			swim_dir = swim_dir.normalized()

		var target_swim := swim_speed * (1.45 if speed_boost else 1.0)
		velocity = velocity.lerp(swim_dir * target_swim, clampf(swim_accel * delta, 0.0, 1.0))

		# Gentle buoyancy near the surface when not actively diving
		if not swim_down and not swim_up:
			velocity.y = lerpf(velocity.y, -0.35, delta * water_drag)

		# Crisp surface breach hop (or Force Jump!) when near the top of the water
		var near_surface := (global_position.y + 1.25) >= (_water_surface_y - 0.45)
		if near_surface and Input.is_action_just_pressed("jump"):
			if speed_boost and force_mana >= force_jump_cost:
				force_mana -= force_jump_cost
				velocity.y = force_jump_velocity
			else:
				velocity.y = jump_velocity * 1.08
	else:
		is_submerged = false

		# Gravity
		if not is_on_floor():
			velocity.y -= gravity * delta

		# Jump / Force Jump (hold Shift + Space)
		if Input.is_action_just_pressed("jump") and is_on_floor():
			if speed_boost and force_mana >= force_jump_cost:
				force_mana -= force_jump_cost
				velocity.y = force_jump_velocity
			else:
				velocity.y = jump_velocity

		# Directional WASD movement
		var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		var target_speed := base_speed * (force_speed_multiplier if speed_boost else 1.0)
		var accel := ground_accel if is_on_floor() else air_accel

		velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel * target_speed * delta * 0.25)
		velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel * target_speed * delta * 0.25)

	# Smooth FOV kick during Force Speed (and slight underwater zoom feel)
	var target_fov := 96.0 if speed_boost else (78.0 if is_submerged else 84.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 8.0)

	move_and_slide()
	_update_hud(speed_boost)


func _apply_camera_mode() -> void:
	spring_arm.spring_length = 3.2 if is_third_person else 0.0


func _apply_saber_state() -> void:
	saber_blade.visible = saber_active
	saber_light.visible = saber_active


@rpc("any_peer", "call_local", "reliable")
func _sync_saber(active: bool) -> void:
	saber_active = active
	_apply_saber_state()


func _update_hud(speed_boost: bool) -> void:
	if jk_hud and jk_hud.has_method("update_stats"):
		jk_hud.update_stats(
			health, shields, force_mana, max_mana,
			saber_active, speed_boost, is_third_person,
			"", is_in_water, is_submerged
		)
