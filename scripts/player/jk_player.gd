extends CharacterBody3D

const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const CHARACTER_MODEL_PATH := "res://assets/models/characters/carlson_model.glb"

# JK: DF2-inspired fast, snappy movement + Force Jump, Force Speed, 3D Swimming & OG Audio!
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

# Character model & animation state
var _char_rig: Node3D
var _anim_player: AnimationPlayer
var _skeleton: Skeleton3D
var _char_meshes: Array[MeshInstance3D] = []
var _tp_saber_root: Node3D
var _tp_saber_blade: MeshInstance3D
var _tp_saber_light: OmniLight3D
var _current_anim: String = ""
var _attack_timer: float = 0.0
var _swing_combo: int = 0
var _fp_saber_base_transform: Transform3D

# Audio players (loaded automatically from assets/audio/jk/ if extracted!)
var _sfx_player: AudioStreamPlayer
var _step_player: AudioStreamPlayer
var _saber_hum_player: AudioStreamPlayer
var _underwater_player: AudioStreamPlayer
var _step_timer: float = 0.0
var _was_speed_boost: bool = false

@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var head: Node3D = $Head
@onready var spring_arm: SpringArm3D = $Head/SpringArm3D
@onready var camera: Camera3D = $Head/SpringArm3D/Camera3D
@onready var saber_pivot: Node3D = $Head/SaberPivot
@onready var saber_blade: MeshInstance3D = $Head/SaberPivot/Blade
@onready var saber_light: OmniLight3D = $Head/SaberPivot/BladeLight
@onready var jk_hud: CanvasLayer = $JKHUD


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())


func _ready() -> void:
	_fp_saber_base_transform = saber_pivot.transform
	spring_arm.add_excluded_object(get_rid())
	_setup_audio()
	_setup_character_model()
	if is_multiplayer_authority():
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.current = false
		jk_hud.visible = false
	_apply_camera_mode()
	_apply_saber_state(false)


func _setup_character_model() -> void:
	if not ResourceLoader.exists(CHARACTER_MODEL_PATH):
		print("Carlson: model not found at ", CHARACTER_MODEL_PATH)
		return
	var packed := load(CHARACTER_MODEL_PATH) as PackedScene
	if packed == null:
		print("Carlson: failed to load PackedScene")
		return

	_char_rig = Node3D.new()
	_char_rig.name = "CharacterRig"
	# GLB faces +Z; Godot forward is -Z
	_char_rig.rotation.y = PI
	add_child(_char_rig)

	var model := packed.instantiate()
	_char_rig.add_child(model)

	# Hide fallback capsule now that Carlson is loaded
	if body_mesh != null:
		body_mesh.visible = false

	_collect_character_nodes(model)
	_configure_animations()
	_attach_third_person_saber()
	_play_anim("Idle_6", 1.0, 0.0)
	print("Carlson: ready (meshes=%d, anims=%d)" % [_char_meshes.size(), _anim_player.get_animation_list().size() if _anim_player else 0])


func _collect_character_nodes(node: Node) -> void:
	if node is AnimationPlayer and _anim_player == null:
		_anim_player = node as AnimationPlayer
	elif node is Skeleton3D and _skeleton == null:
		_skeleton = node as Skeleton3D
	elif node is MeshInstance3D:
		_char_meshes.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_character_nodes(child)


func _configure_animations() -> void:
	if _anim_player == null:
		return
	var loop_names := [
		"Running", "Walking", "Idle_6", "Alert",
		"Swim_Forward", "Swim_Idle", "Jump_Run",
		"Walk_Left_with_Gun_inplace", "Run_and_Shoot"
	]
	var pin_root_names := [
		"Swim_Forward", "Thrust_Slash", "Rifle_Charge",
		"Run_and_Shoot", "Jump_Over_Obstacle_2", "Walk_Left_with_Gun"
	]

	for anim_name in _anim_player.get_animation_list():
		var anim := _anim_player.get_animation(anim_name)
		if anim == null:
			continue
		if anim_name in loop_names:
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE

		# Pin horizontal root drift on Hips so visual model stays inside collision capsule
		if anim_name in pin_root_names:
			for t in range(anim.get_track_count()):
				if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
					continue
				var tpath := String(anim.track_get_path(t))
				if "Hips" in tpath:
					var kcount := anim.track_get_key_count(t)
					if kcount > 0:
						var v0: Variant = anim.track_get_key_value(t, 0)
						if not (v0 is Vector3):
							continue
						var base_pos: Vector3 = v0
						for k in range(kcount):
							var vk: Variant = anim.track_get_key_value(t, k)
							if vk is Vector3:
								var p: Vector3 = vk
								anim.track_set_key_value(t, k, Vector3(base_pos.x, p.y, base_pos.z))


func _attach_third_person_saber() -> void:
	if _skeleton == null:
		return
	var hand_idx := _skeleton.find_bone("mixamorig:RightHand")
	if hand_idx < 0:
		for i in range(_skeleton.get_bone_count()):
			if "RightHand" in _skeleton.get_bone_name(i) and "Thumb" not in _skeleton.get_bone_name(i) and "Middle" not in _skeleton.get_bone_name(i):
				hand_idx = i
				break
	if hand_idx < 0:
		return

	var attach := BoneAttachment3D.new()
	attach.name = "RightHandAttach"
	attach.bone_name = _skeleton.get_bone_name(hand_idx)
	_skeleton.add_child(attach)

	_tp_saber_root = Node3D.new()
	_tp_saber_root.name = "ThirdPersonSaber"
	_tp_saber_root.position = Vector3(0.0, 0.09, 0.03)
	_tp_saber_root.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	attach.add_child(_tp_saber_root)

	var hilt := MeshInstance3D.new()
	var hilt_mesh := CylinderMesh.new()
	hilt_mesh.top_radius = 0.020
	hilt_mesh.bottom_radius = 0.022
	hilt_mesh.height = 0.28
	var hilt_mat := StandardMaterial3D.new()
	hilt_mat.albedo_color = Color(0.45, 0.48, 0.52, 1.0)
	hilt_mat.metallic = 0.85
	hilt_mat.roughness = 0.28
	hilt.mesh = hilt_mesh
	hilt.material_override = hilt_mat
	_tp_saber_root.add_child(hilt)

	_tp_saber_blade = MeshInstance3D.new()
	var blade_mesh := CylinderMesh.new()
	blade_mesh.top_radius = 0.014
	blade_mesh.bottom_radius = 0.018
	blade_mesh.height = 1.05
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.65, 1.0, 0.72, 1.0)
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.18, 1.0, 0.35, 1.0)
	blade_mat.emission_energy_multiplier = 4.5
	_tp_saber_blade.mesh = blade_mesh
	_tp_saber_blade.material_override = blade_mat
	_tp_saber_blade.position = Vector3(0.0, 0.65, 0.0)
	_tp_saber_root.add_child(_tp_saber_blade)

	_tp_saber_light = OmniLight3D.new()
	_tp_saber_light.position = Vector3(0.0, 0.6, 0.0)
	_tp_saber_light.light_color = Color(0.25, 1.0, 0.42, 1.0)
	_tp_saber_light.light_energy = 1.5
	_tp_saber_light.omni_range = 7.0
	_tp_saber_root.add_child(_tp_saber_light)


func _play_anim(anim_name: String, speed: float = 1.0, blend: float = 0.16, force_restart: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and not force_restart:
		_anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed
	_anim_player.play(anim_name, blend)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -9.0
	add_child(_step_player)

	_saber_hum_player = AudioStreamPlayer.new()
	_saber_hum_player.volume_db = -10.0
	var hum := JKAudio.load_wav("saber_hum.wav", true)
	if hum != null:
		_saber_hum_player.stream = hum
	add_child(_saber_hum_player)

	_underwater_player = AudioStreamPlayer.new()
	_underwater_player.volume_db = -8.0
	var uw := JKAudio.load_wav("water_under.wav", true)
	if uw != null:
		_underwater_player.stream = uw
	add_child(_underwater_player)


func _play_sfx(wav_name: String, vol_db: float = -3.0, pitch: float = 1.0) -> void:
	if not is_multiplayer_authority() or _sfx_player == null:
		return
	var wav := JKAudio.load_wav(wav_name, false)
	if wav == null:
		return
	_sfx_player.stream = wav
	_sfx_player.volume_db = vol_db
	_sfx_player.pitch_scale = pitch
	_sfx_player.play()


func enter_water(surface_y: float) -> void:
	var was_in := is_in_water
	_water_zones += 1
	_water_surface_y = maxf(_water_surface_y, surface_y) if _water_zones > 1 else surface_y
	is_in_water = true
	if not was_in and velocity.y < -2.0:
		_spawn_water_splash(Vector3(global_position.x, surface_y + 0.05, global_position.z), clampf(-velocity.y * 0.12, 0.6, 1.8))
		_play_sfx("water_splash.wav", -2.0, randf_range(0.92, 1.08))
	velocity.y *= 0.35


func exit_water() -> void:
	var prev_y := _water_surface_y
	_water_zones = maxi(0, _water_zones - 1)
	if _water_zones == 0:
		if velocity.y > 2.5 and prev_y > -9000.0:
			_spawn_water_splash(Vector3(global_position.x, prev_y + 0.05, global_position.z), 0.9)
			_play_sfx("water_splash.wav", -5.0, randf_range(1.02, 1.15))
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

	# F1 or V toggles 1st / 3rd person camera
	var cam_pressed := event.is_action_pressed("toggle_camera")
	if not cam_pressed and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_V:
			cam_pressed = true
	if cam_pressed:
		is_third_person = not is_third_person
		_apply_camera_mode()

	# Left-Click: swing saber (or ignite if retracted)
	if event.is_action_pressed("primary_attack") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not saber_active:
			saber_active = true
			_sync_saber.rpc(saber_active)
		elif _attack_timer <= 0.0:
			_swing_combo = (_swing_combo + 1) % 2
			_sync_saber_swing.rpc(_swing_combo)

	# Right-Click or Q: toggle lightsaber ignition on/off
	var toggle_saber := false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			toggle_saber = true
		elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_Q:
			toggle_saber = true
	if toggle_saber:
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

	if speed_boost and not _was_speed_boost:
		_play_sfx("force_speed.wav", -5.0, 1.0)
	_was_speed_boost = speed_boost

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if is_in_water:
		is_submerged = camera.global_position.y < (_water_surface_y - 0.05)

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

		if not swim_down and not swim_up:
			velocity.y = lerpf(velocity.y, -0.35, delta * water_drag)

		var near_surface := (global_position.y + 1.25) >= (_water_surface_y - 0.45)
		if near_surface and Input.is_action_just_pressed("jump"):
			if speed_boost and force_mana >= force_jump_cost:
				force_mana -= force_jump_cost
				velocity.y = force_jump_velocity
				_play_sfx("force_jump.wav", -3.0, 1.0)
			else:
				velocity.y = jump_velocity * 1.08
	else:
		is_submerged = false

		if not is_on_floor():
			velocity.y -= gravity * delta

		if Input.is_action_just_pressed("jump") and is_on_floor():
			if speed_boost and force_mana >= force_jump_cost:
				force_mana -= force_jump_cost
				velocity.y = force_jump_velocity
				_play_sfx("force_jump.wav", -3.0, 1.0)
			else:
				velocity.y = jump_velocity

		var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		var target_speed := base_speed * (force_speed_multiplier if speed_boost else 1.0)
		var accel := ground_accel if is_on_floor() else air_accel

		velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel * target_speed * delta * 0.25)
		velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel * target_speed * delta * 0.25)

		# Synced footsteps when running on solid ground!
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		if is_on_floor() and horiz_speed > 1.8:
			_step_timer -= delta * (1.45 if speed_boost else 1.0)
			if _step_timer <= 0.0:
				_step_timer = 0.34
				var step_wav := JKAudio.load_wav("step_rock.wav", false)
				if step_wav != null and _step_player != null:
					_step_player.stream = step_wav
					_step_player.pitch_scale = randf_range(0.90, 1.12)
					_step_player.play()
		else:
			_step_timer = 0.08

	# Toggle underwater ambient loop smoothly
	if _underwater_player != null and _underwater_player.stream != null:
		if is_submerged and not _underwater_player.playing:
			_underwater_player.play()
		elif not is_submerged and _underwater_player.playing:
			_underwater_player.stop()

	var target_fov := 96.0 if speed_boost else (78.0 if is_submerged else 84.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 8.0)

	move_and_slide()
	_update_character_animation(delta, speed_boost)
	_update_fp_saber_swing(delta)
	_update_hud(speed_boost)


func _update_character_animation(delta: float, speed_boost: bool) -> void:
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		return

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var desired := "Alert" if saber_active else "Idle_6"
	var anim_speed := 1.0

	if is_in_water:
		if velocity.length() > 1.2:
			desired = "Swim_Forward"
			anim_speed = 1.45 if speed_boost else 1.15
		else:
			desired = "Swim_Idle"
	elif not is_on_floor():
		desired = "Jump_Run"
		anim_speed = 1.05
	elif horiz_speed > 4.2:
		desired = "Running"
		anim_speed = 1.45 if speed_boost else 1.05
	elif horiz_speed > 0.45:
		desired = "Walking"
		anim_speed = 1.1

	if desired != _current_anim:
		_sync_anim.rpc(desired, anim_speed)
	elif _anim_player != null:
		_anim_player.speed_scale = anim_speed


func _update_fp_saber_swing(delta: float) -> void:
	if saber_pivot == null:
		return
	if _attack_timer > 0.0:
		var t := clampf(1.0 - (_attack_timer / 0.55), 0.0, 1.0)
		var swing_arc := sin(t * PI)
		var dir := -1.0 if _swing_combo == 0 else 1.0
		var target := _fp_saber_base_transform
		target = target.translated_local(Vector3(-0.32 * swing_arc * dir, -0.08 * swing_arc, -0.22 * swing_arc))
		target.basis = target.basis.rotated(Vector3(0.35, 1.0, 0.2).normalized(), deg_to_rad(78.0 * swing_arc * dir))
		saber_pivot.transform = saber_pivot.transform.interpolate_with(target, clampf(delta * 22.0, 0.0, 1.0))
	else:
		saber_pivot.transform = saber_pivot.transform.interpolate_with(_fp_saber_base_transform, clampf(delta * 12.0, 0.0, 1.0))


func _apply_camera_mode() -> void:
	var show_body := is_third_person or not is_multiplayer_authority()
	if is_multiplayer_authority():
		spring_arm.spring_length = 3.4 if is_third_person else 0.0
		spring_arm.position = Vector3(0.35, 0.25, 0.0) if is_third_person else Vector3.ZERO

	# Hide local Carlson model in 1st person so it never clips inside the camera (OpenGL Compatibility safe)
	if _char_rig != null:
		_char_rig.visible = show_body

	if body_mesh != null and _char_rig == null:
		body_mesh.visible = show_body

	# Show 1st-person viewmodel saber only in 1st person; 3rd-person hand saber only in 3rd person / remote
	if saber_pivot != null:
		saber_pivot.visible = not show_body
	if _tp_saber_root != null:
		_tp_saber_root.visible = show_body
	_apply_saber_state(false)


func _apply_saber_state(play_sound: bool = true) -> void:
	var show_body := is_third_person or not is_multiplayer_authority()
	saber_blade.visible = saber_active and not show_body
	saber_light.visible = saber_active and not show_body
	if _tp_saber_blade != null:
		_tp_saber_blade.visible = saber_active and show_body
	if _tp_saber_light != null:
		_tp_saber_light.visible = saber_active and show_body
	if is_multiplayer_authority():
		if play_sound:
			_play_sfx("saber_on.wav" if saber_active else "saber_off.wav", -3.0, 1.0)
		if _saber_hum_player != null and _saber_hum_player.stream != null:
			if saber_active and not _saber_hum_player.playing:
				_saber_hum_player.play()
			elif not saber_active and _saber_hum_player.playing:
				_saber_hum_player.stop()


@rpc("any_peer", "call_local", "reliable")
func _sync_saber(active: bool) -> void:
	saber_active = active
	_apply_saber_state(true)


@rpc("any_peer", "call_local", "reliable")
func _sync_saber_swing(combo: int) -> void:
	_swing_combo = combo
	_attack_timer = 0.55
	var slash_anim := "Right_Hand_Sword_Slash" if combo == 0 else "Thrust_Slash"
	_play_anim(slash_anim, 1.65, 0.08, true)
	if is_multiplayer_authority():
		_play_sfx("saber_swing.wav", -3.5, randf_range(0.92, 1.12))


@rpc("any_peer", "call_local", "unreliable")
func _sync_anim(anim_name: String, speed: float) -> void:
	_play_anim(anim_name, speed, 0.16, false)


func _update_hud(speed_boost: bool) -> void:
	if jk_hud and jk_hud.has_method("update_stats"):
		jk_hud.update_stats(
			health, shields, force_mana, max_mana,
			saber_active, speed_boost, is_third_person,
			"", is_in_water, is_submerged
		)

