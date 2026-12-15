extends CharacterBody3D

# JK: DF2-inspired fast, snappy movement + Force Jump & Force Speed
@export var base_speed: float = 8.5
@export var force_speed_multiplier: float = 1.75
@export var ground_accel: float = 14.0
@export var air_accel: float = 5.0
@export var jump_velocity: float = 6.2
@export var force_jump_velocity: float = 11.5
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0022

@export var max_mana: float = 100.0
@export var mana_regen_rate: float = 14.0
@export var force_speed_cost: float = 22.0
@export var force_jump_cost: float = 18.0

var force_mana: float = 100.0
var is_third_person: bool = false
var saber_active: bool = true

@onready var head: Node3D = $Head
@onready var spring_arm: SpringArm3D = $Head/SpringArm3D
@onready var camera: Camera3D = $Head/SpringArm3D/Camera3D
@onready var saber_blade: MeshInstance3D = $Head/SaberPivot/Blade
@onready var saber_light: OmniLight3D = $Head/SaberPivot/BladeLight
@onready var hud_label: Label = $HUD/InfoLabel


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())


func _ready() -> void:
	if is_multiplayer_authority():
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.current = false
		$HUD.visible = false
	_apply_camera_mode()
	_apply_saber_state()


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

	# Gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Force Speed (hold Shift)
	var speed_boost := false
	if Input.is_action_pressed("force_speed") and force_mana > 2.0:
		speed_boost = true
		force_mana = max(0.0, force_mana - force_speed_cost * delta)
	else:
		force_mana = min(max_mana, force_mana + mana_regen_rate * delta)

	# Jump / Force Jump (hold Shift + Space or tap Space with mana)
	if Input.is_action_just_pressed("jump") and is_on_floor():
		if speed_boost and force_mana >= force_jump_cost:
			force_mana -= force_jump_cost
			velocity.y = force_jump_velocity
		else:
			velocity.y = jump_velocity

	# Directional WASD movement
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var target_speed := base_speed * (force_speed_multiplier if speed_boost else 1.0)
	var accel := ground_accel if is_on_floor() else air_accel

	velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel * target_speed * delta * 0.25)
	velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel * target_speed * delta * 0.25)

	# Smooth FOV kick during Force Speed
	var target_fov := 96.0 if speed_boost else 84.0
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
	var cam_str := "3RD" if is_third_person else "1ST"
	var speed_str := " [FORCE SPEED]" if speed_boost else ""
	hud_label.text = (
		"FORCE MANA: %d / %d%s\n" % [int(force_mana), int(max_mana), speed_str]
		+ "CAM [F1]: %s  |  SABER [LMB]: %s  |  SHIFT+SPACE: Force Jump  |  ESC: Cursor"
		% [cam_str, "ON" if saber_active else "OFF"]
	)
