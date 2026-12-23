extends CharacterBody3D

const WaterFX := preload("res://scripts/water_fx.gd")
const ArenaAudio := preload("res://scripts/audio/arena_audio.gd")
var _arena_audio := ArenaAudio.new()
const MovementAudio := preload("res://scripts/audio/movement_audio.gd")
const JKAudio := preload("res://scripts/audio/jk_audio.gd")
const LightsaberVisual := preload("res://scripts/weapons/lightsaber_visual.gd")
const BlasterVisual := preload("res://scripts/weapons/blaster_visual.gd")
const Crossbow := preload("res://scripts/weapons/crossbow.gd")
var _bow: Crossbow
const Rail := preload("res://scripts/weapons/rail_launcher.gd")
var _rail: Rail
const Arsenal := preload("res://scripts/weapons/field_weapons.gd")
var _arsenal := Arsenal.new()
const MAX_SEQUENCERS := 30
var sequencers := 3
const Concussion := preload("res://scripts/weapons/concussion.gd")
var _conc: Concussion
const BlasterBolt := preload("res://scripts/weapons/blaster_bolt.gd")
const ThermalDetonator := preload("res://scripts/weapons/thermal_detonator.gd")
const SHARED_ANIM_SOURCE_PATH := "res://assets/models/characters/carlson_model.glb"
const DETONATOR_GLB_PATH := "res://assets/models/weapons/thermal_D_playerhand.glb"

# Heavier weapons reduce movement speed (future heavy guns plug right in here!)
const WEAPON_SPEED_MULT := {
	1: 1.00, # Lightsaber — full agile Jedi speed
	2: 0.94, # Bryar Pistol — light sidearm
	4: 0.85,
	5: 0.85,
	8: 0.85,
	9: 0.94,
	10: 0.85,
	3: 0.85, # Stormtrooper E-11 Rifle — heavier carbine
}

const Profiles := preload("res://scripts/player/character_profiles.gd")
const ForceSystem := preload("res://scripts/player/force_system.gd")
const UserSettings := preload("res://scripts/settings/user_settings.gd")
var saber_id := ""
const PickupModels := preload("res://scripts/maps/pickup_models.gd")
var pack_id := "outlander"
# Hold the selected resource in Godot's cache until the player leaves.
var _pack_resource: Resource
const MAX_BACTA := 5
var bacta := 0
const MAX_GRENADES := 10
var force_rank := 2
var force_stars := 0
var force_powers: Dictionary = {}
var _force: ForceSystem


# Authentic 1997 JK: DF2 physics tuned to 1:1 Canyon Oasis scale (1 JKU = 10m):
# - Fast athletic run (11.2 m/s), crisp non-floaty gravity (32 m/s^2)
# - Normal Jump clears ~2.2m ledges; Force Jump (Alt+1) clears full 10m Canyon Oasis tiers!
@export var character_id: String = "bear"
@export var base_speed: float = 11.2
@export var force_speed_multiplier: float = 1.65
@export var ground_accel: float = 18.0
@export var air_accel: float = 7.5
@export var jump_velocity: float = 11.8
@export var force_jump_velocity: float = 25.8
@export var gravity: float = 32.0
@export var mouse_sensitivity: float = 0.0022
@export var saber_color: Color = Color(0.18, 1.0, 0.36)

@export var swim_speed: float = 8.2
@export var swim_accel: float = 9.0
@export var water_drag: float = 3.2

var max_mana: float = 100.0
var mana_regen_rate: float = 1.0
@export var force_speed_cost: float = 22.0
@export var force_jump_cost: float = 18.0

var health: float = 100.0
var shields: float = 100.0
var force_mana: float = 100.0
var ammo: int = 150  # Energy cells shared by the Bryar and E-11
const START_POWER := 24
var power_cells := START_POWER
var rail_charges := 3
var _pickup_label := ""
var _pickup_time := 0.0
var grenades: int = 5
var player_name: String = "Jedi"
var is_dead: bool = false
var _respawn_timer: float = 0.0
var _killed_by_text: String = ""
var _hip_bloom: float = 0.0
var _damage_flash: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
# Weapon slots: 1 = Lightsaber (3rd-person), 2 = Bryar Pistol (1st-person), 3 = E-11 Rifle, 4 = Crossbow, 5 = Rail Detonator, 8 = Concussion Rifle, 9 = Sequencer, 10 (0) = Repeater
var current_weapon: int = 1
var missing_weapons := 0
# Classic Jedi Outcast / Academy feel: 3rd-person for lightsaber, 1st-person for guns (F1/V still overrides!)
var is_third_person: bool = true
var saber_active: bool = true
var is_ads: bool = false

# The player origin is at the feet. Separate thresholds avoid toggling at the bank.
const SWIM_ENTER_DEPTH := 0.65
const SWIM_EXIT_DEPTH := 0.32
var _water_areas: Array[Area3D] = []
var _surface_area: Area3D
var _last_wave_pos := Vector3.INF
var _wake_delay := 0.0
var _speed_view := 0.0
var _water_surface_y: float = -9999.0
var is_in_water: bool = false
var is_submerged: bool = false

# Character model, weapons & animation state
var _char_rig: Node3D
var _anim_player: AnimationPlayer
var _skeleton: Skeleton3D
var _char_meshes: Array[MeshInstance3D] = []
var _fp_blade_pivot: Node3D
var _fp_aura: MeshInstance3D
var _fp_light: OmniLight3D
var _tp_saber_root: Node3D
var _tp_blade_pivot: Node3D
var _tp_aura: MeshInstance3D
var _tp_light: OmniLight3D
var _fp_blasters: Dictionary = {}
var _tp_blasters: Dictionary = {}
var _fp_blaster_base: Dictionary = {} # (hip-fire)
var _fp_blaster_ads: Dictionary = {} # (aim down sights)
var _blade_extend: float = 1.0
var _current_anim: String = ""
var _attack_timer: float = 0.0
var _swing_combo: int = 0
var _fire_cooldown: float = 0.0
var _grenade_cooldown: float = 0.0
var _recoil_kick: float = 0.0
var _flash_timer: float = 0.0
var _ads_blend: float = 0.0
var _fp_saber_base_transform: Transform3D
var _sway_offset: Vector2 = Vector2.ZERO
var _bob_time: float = 0.0
var _flicker_time: float = 0.0
var _idle_timer: float = 0.0
var _orbit_yaw: float = 0.0

# Weapon swap animation state (0 = ready, 1 = lowering/holstering, 2 = raising/drawing)
var _swap_state: int = 0
var _swap_progress: float = 0.0
var _pending_weapon: int = 1

# Thermal Detonator in-hand model & OG Hold-G charge-throw state
var _fp_detonator: Node3D
var _fp_det_led_mat: StandardMaterial3D
var _fp_det_light: OmniLight3D
var _fp_det_base_xf: Transform3D
var _grenade_charging: bool = false
var _grenade_action := "throw_detonator"
var _grenade_charge: float = 0.0
var _grenade_cook_time: float = 0.0
var _grenade_impact_mode: bool = false
var _grenade_raise: float = 0.0
var _grenade_throw_anim: float = 0.0
var _grenade_beep_t: float = 0.0
var _camera_shake: float = 0.0

# Fall / landing audio & subtle camera impact dip
var _was_on_floor: bool = true
var _max_fall_speed: float = 0.0
var _land_dip: float = 0.0
var _base_head_y: float = 1.63

# Audio players (loaded automatically from assets/audio/jk/ if extracted, with synth fallbacks!)
var _sfx_player: AudioStreamPlayer
var _step_player: AudioStreamPlayer
var _land_player: AudioStreamPlayer
var _saber_hum_player: AudioStreamPlayer
var _underwater_player: AudioStreamPlayer
var _foot := 0
var _stroke_timer := 0.0
var _last_swing := 0
var _check_wall := false
var _contact_player: AudioStreamPlayer
var _step_timer: float = 0.0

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
	UserSettings.ensure_loaded()
	_pack_resource = PickupModels.resource_for(pack_id)
	max_mana = 50.0 * force_rank
	force_mana = max_mana
	mana_regen_rate = 0.5 * force_rank
	force_stars = 3 * force_rank
	force_powers = Profiles.sanitize_powers(force_rank, force_powers)
	_force = ForceSystem.new()
	_force.name = "ForceSystem"
	add_child(_force)
	_force.setup(self)
	if not Profiles.MODELS.has(character_id):
		character_id = "bear"
	if not Profiles.SABERS.has(saber_id):
		saber_id = character_id
	add_to_group("players")
	spring_arm.add_excluded_object(get_rid())
	_setup_audio()
	_bow = Crossbow.new()
	_bow.name = "Crossbow"
	add_child(_bow)
	_rail = Rail.new()
	_rail.name = "RailLauncher"
	add_child(_rail)
	_arsenal.name = "FieldWeapons"
	add_child(_arsenal)
	_conc = Concussion.new()
	_conc.name = "Concussion"
	add_child(_conc)
	_setup_first_person_saber()
	_setup_first_person_blasters()
	_setup_character_model()
	if is_multiplayer_authority():
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.current = false
		jk_hud.visible = false
	_blade_extend = 1.0 if saber_active else 0.0
	_apply_camera_mode()
	_apply_saber_state(false)


func _setup_first_person_saber() -> void:
	if saber_pivot == null:
		return
	# Clear placeholder cylinder meshes so our custom Meshy hilt + plasma blade takes over
	for child in saber_pivot.get_children():
		child.visible = false

	# Classic Jedi Knight 1st-person hero stance: hilt clearly visible bottom-right, blade angled diagonally
	var stance_basis := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(14.0), deg_to_rad(24.0)))
	saber_pivot.transform = Transform3D(stance_basis, Vector3(0.30, -0.30, -0.48))
	_fp_saber_base_transform = saber_pivot.transform

	var prof: Dictionary = Profiles.SABERS[saber_id]
	saber_color = prof["color"] as Color
	var parts := LightsaberVisual.build_saber(
		saber_color,
		false,
		"",
		Vector3.ZERO,
		String(prof["hilt"])
	)
	var assembly: Node3D = parts["root"]
	saber_pivot.add_child(assembly)
	_fp_blade_pivot = parts["blade_pivot"]
	_fp_aura = parts["aura"]
	_fp_light = parts["light"]


func _setup_first_person_blasters() -> void:
	# Slot 2: Bryar Pistol (hip-fire bottom-right + centered ADS sight line!)
	var bryar := BlasterVisual.build_blaster("bryar")
	var b_root: Node3D = bryar["root"]
	b_root.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(2.0), deg_to_rad(2.0), 0.0)), Vector3(0.24, -0.20, -0.44))
	b_root.visible = false
	head.add_child(b_root)
	_fp_blasters[2] = bryar
	_fp_blaster_base[2] = b_root.transform
	_fp_blaster_ads[2] = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.105, -0.33))

	# Slot 3: Stormtrooper E-11 Rifle (hip-fire bottom-right + centered 2x scope eye alignment!)
	var rifle := BlasterVisual.build_blaster("rifle")
	var r_root: Node3D = rifle["root"]
	r_root.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(1.5), deg_to_rad(2.5), 0.0)), Vector3(0.26, -0.22, -0.48))
	r_root.visible = false
	head.add_child(r_root)
	_fp_blasters[3] = rifle
	_fp_blaster_base[3] = r_root.transform
	_fp_blaster_ads[3] = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.088, -0.24))

	var bow := BlasterVisual.build_blaster("crossbow")
	var bow_root: Node3D = bow.root
	bow_root.position = Vector3(0.205, -0.185, -0.48)
	bow_root.visible = false
	head.add_child(bow_root)
	_fp_blasters[4] = bow
	_fp_blaster_base[4] = bow_root.transform
	_fp_blaster_ads[4] = Transform3D(Basis.IDENTITY, Vector3(0, -0.112, -0.38))

	var rail := BlasterVisual.build_blaster("detonator")
	var launcher: Node3D = rail.root
	launcher.position = Vector3(0.21, -0.20, -0.32)
	launcher.visible = false
	head.add_child(launcher)
	_fp_blasters[5] = rail
	_fp_blaster_base[5] = launcher.transform
	_fp_blaster_ads[5] = Transform3D(Basis.IDENTITY, Vector3(0, -0.135, -0.29))

	var conc := BlasterVisual.build_blaster("concussion")
	var heavy: Node3D = conc.root
	heavy.position = Vector3(0.23, -0.21, -0.46)
	heavy.visible = false
	head.add_child(heavy)
	_fp_blasters[8] = conc
	_fp_blaster_base[8] = heavy.transform
	_fp_blaster_ads[8] = Transform3D(Basis.IDENTITY, Vector3(0, -0.16, -0.43))

	for slot in [9, 10]:
		var parts := BlasterVisual.build_blaster("sequencer" if slot == 9 else "repeater")
		var model: Node3D = parts.root
		model.position = Vector3(0.31, -0.20, -0.51) if slot == 9 else Vector3(0.245, -0.29, -0.42)
		if slot == 10:
			model.rotation.y = 0.13
		model.visible = false
		head.add_child(model)
		_fp_blasters[slot] = parts
		_fp_blaster_base[slot] = model.transform
	_fp_blaster_ads[10] = Transform3D(Basis.IDENTITY, Vector3(0, -0.22, -0.48))

	# Hot-button Thermal Detonator (Hold G to prime & charge throw, RMB while charging for Impact mode!)
	_fp_detonator = Node3D.new()
	_fp_detonator.name = "FirstPersonThermalDetonator"
	_fp_det_base_xf = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-12.0), deg_to_rad(-22.0), deg_to_rad(8.0))), Vector3(0.22, -0.18, -0.38))
	_fp_detonator.transform = _fp_det_base_xf
	_fp_detonator.visible = false
	head.add_child(_fp_detonator)

	var det_loaded := false
	if ResourceLoader.exists(DETONATOR_GLB_PATH):
		var det_packed := load(DETONATOR_GLB_PATH) as PackedScene
		if det_packed != null:
			var det_inst := det_packed.instantiate()
			det_inst.scale = Vector3.ONE * 1.30
			_disable_shadows_recursive(det_inst)
			_fp_detonator.add_child(det_inst)
			det_loaded = true
	if not det_loaded:
		var fb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		fb.mesh = sm
		fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fp_detonator.add_child(fb)

	var det_led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.014
	lm.height = 0.028
	_fp_det_led_mat = StandardMaterial3D.new()
	_fp_det_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fp_det_led_mat.albedo_color = Color(1.0, 0.18, 0.08, 1.0)
	_fp_det_led_mat.emission_enabled = true
	_fp_det_led_mat.emission = Color(1.0, 0.18, 0.08, 1.0)
	_fp_det_led_mat.emission_energy_multiplier = 4.0
	det_led.mesh = lm
	det_led.material_override = _fp_det_led_mat
	det_led.position = Vector3(0.0, 0.062, 0.0)
	det_led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fp_detonator.add_child(det_led)

	_fp_det_light = OmniLight3D.new()
	_fp_det_light.light_color = Color(1.0, 0.22, 0.08, 1.0)
	_fp_det_light.light_energy = 1.1
	_fp_det_light.omni_range = 2.0
	_fp_det_light.shadow_enabled = false
	_fp_detonator.add_child(_fp_det_light)


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _setup_character_model() -> void:
	var prof: Dictionary = Profiles.MODELS[character_id]
	var model_path: String = String(prof["model"])
	if not ResourceLoader.exists(model_path):
		print("Character: model not found at ", model_path)
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		print("Character: failed to load PackedScene: ", model_path)
		return

	_char_rig = Node3D.new()
	_char_rig.name = "CharacterRig"
	# GLB faces +Z; Godot forward is -Z; scale 1.052x matches exact 2.0m OG Kyle Katarn height
	_char_rig.rotation.y = PI
	_char_rig.scale = Vector3.ONE * 1.052
	add_child(_char_rig)
	if head != null:
		head.position.y = 1.63

	var model := packed.instantiate()
	_char_rig.add_child(model)

	# Hide fallback capsule now that character model is loaded
	if body_mesh != null:
		body_mesh.visible = false

	_collect_character_nodes(model)
	_merge_shared_animations(model, model_path)
	_configure_animations()
	_attach_third_person_saber()
	_play_anim("Idle_6", 1.0, 0.0)
	print("Character '%s' ready (meshes=%d, anims=%d)" % [character_id, _char_meshes.size(), _anim_player.get_animation_list().size() if _anim_player else 0])


func _merge_shared_animations(model: Node, model_path: String) -> void:
	# Any Mixamo-rigged character automatically inherits all 15 of Carlson's animations!
	if model_path == SHARED_ANIM_SOURCE_PATH or not ResourceLoader.exists(SHARED_ANIM_SOURCE_PATH):
		return
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		model.add_child(_anim_player)

	var src_packed := load(SHARED_ANIM_SOURCE_PATH) as PackedScene
	if src_packed == null:
		return
	var src_inst := src_packed.instantiate()
	var src_ap := _find_anim_player(src_inst)
	if src_ap != null and src_ap.has_animation_library(""):
		var src_lib := src_ap.get_animation_library("")
		var shared_lib := AnimationLibrary.new()
		for anim_name in src_lib.get_animation_list():
			if not _anim_player.has_animation(anim_name):
				var anim := src_lib.get_animation(anim_name)
				if anim != null:
					shared_lib.add_animation(anim_name, anim)
		if shared_lib.get_animation_list().size() > 0:
			_anim_player.add_animation_library("shared", shared_lib)
	src_inst.free()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found != null:
			return found
	return null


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
		"Running", "Walking", "Idle_6", "Idle_03", "Alert",
		"Swim_Forward", "Swim_Idle", "Jump_Run",
		"Walk_Left_with_Gun_inplace", "Run_and_Shoot", "Rifle_Charge_inplace"
	]
	var pin_root_names := [
		"Swim_Forward", "Thrust_Slash", "Rifle_Charge",
		"Run_and_Shoot", "Jump_Over_Obstacle_2", "Walk_Left_with_Gun"
	]

	for full_name in _anim_player.get_animation_list():
		var anim := _anim_player.get_animation(full_name)
		if anim == null:
			continue
		var short_name := String(full_name).get_file()
		if short_name in loop_names:
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE

		# Pin horizontal root drift on Hips so visual model stays inside collision capsule
		if short_name in pin_root_names:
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
	_tp_saber_root.position = Vector3(0.0, 0.09, -0.02)
	_tp_saber_root.rotation_degrees = Vector3(-75.0, 0.0, -18.0)
	attach.add_child(_tp_saber_root)

	var prof: Dictionary = Profiles.SABERS[saber_id]
	var parts := LightsaberVisual.build_saber(
		prof["color"] as Color,
		false,
		"",
		Vector3.ZERO,
		String(prof["hilt"])
	)
	var assembly: Node3D = parts["root"]
	_tp_saber_root.add_child(assembly)
	_tp_blade_pivot = parts["blade_pivot"]
	_tp_aura = parts["aura"]
	_tp_light = parts["light"]

	# Attach all ranged weapons to RightHand for multiplayer & 3rd-person
	for slot in [2, 3, 4, 5, 8, 9, 10]:
		var wid: String = {2:"bryar", 3:"rifle", 4:"crossbow", 5:"detonator", 8:"concussion", 9:"sequencer", 10:"repeater"}[slot]
		var b_parts := BlasterVisual.build_blaster(wid)
		var b_root: Node3D = b_parts["root"]
		b_root.position = Vector3(0.0, 0.11, -0.04)
		b_root.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		b_root.visible = false
		attach.add_child(b_root)
		_tp_blasters[slot] = b_parts


func _resolve_anim_name(anim_name: String) -> String:
	if _anim_player == null:
		return ""
	if _anim_player.has_animation(anim_name):
		return anim_name
	var shared_name := "shared/" + anim_name
	if _anim_player.has_animation(shared_name):
		return shared_name
	if anim_name == "Idle_6" and _anim_player.has_animation("Idle_03"):
		return "Idle_03"
	return ""


func _play_anim(anim_name: String, speed: float = 1.0, blend: float = 0.16, force_restart: bool = false) -> void:
	var resolved := _resolve_anim_name(anim_name)
	if resolved.is_empty():
		return
	if _current_anim == anim_name and not force_restart:
		_anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed
	_anim_player.play(resolved, blend)


func _setup_audio() -> void:
	add_child(_arena_audio)
	_contact_player = AudioStreamPlayer.new()
	_contact_player.bus = &"SFX"
	_contact_player.volume_db = -5.0
	add_child(_contact_player)
	if is_multiplayer_authority():
		# Decode the short combat and movement cues while loading the arena.
		for pair in MovementAudio.STEPS.values():
			for sound in pair:
				JKAudio.load_wav(sound)
		for sound in MovementAudio.JUMPS.values() + MovementAudio.LANDINGS.values() + JKAudio.ORIGINALS.keys():
			if sound != "saber_hum.wav":
				JKAudio.load_wav(sound)
		for i in range(1, 9):
			JKAudio.load_wav("ltsaberswing%02d.wav" % i)
		for sound in ["ltsaberbodyhit01.wav", "shothit02.wav", "ricochet01.wav", "ricochet03.wav", "trprsht2.wav", "trprout.wav", "pistout1.wav", "land_hard.wav"]:
			JKAudio.load_wav(sound)
		for i in [1, 2, 5, 6, 7]:
			JKAudio.load_wav("ltsaberhit%02d.wav" % i)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = &"SFX"
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_step_player = AudioStreamPlayer.new()
	_step_player.bus = &"SFX"
	_step_player.volume_db = -5.5
	add_child(_step_player)

	_land_player = AudioStreamPlayer.new()
	_land_player.bus = &"SFX"
	_land_player.volume_db = -2.5
	add_child(_land_player)

	_saber_hum_player = AudioStreamPlayer.new()
	_saber_hum_player.bus = &"SFX"
	_saber_hum_player.volume_db = -10.0
	var hum := JKAudio.load_wav("saber_hum.wav", true)
	if hum != null:
		_saber_hum_player.stream = hum
	add_child(_saber_hum_player)

	_underwater_player = AudioStreamPlayer.new()
	_underwater_player.bus = &"SFX"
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


func _play_land_sfx(wav_name: String, vol_db: float = -2.5, pitch: float = 1.0) -> void:
	if not is_multiplayer_authority() or _land_player == null:
		return
	var wav := JKAudio.load_wav(wav_name, false)
	if wav == null:
		return
	_land_player.stream = wav
	_land_player.volume_db = vol_db
	_land_player.pitch_scale = pitch
	_land_player.play()


func _ground_sound() -> String:
	return MovementAudio.floor_kind(self, is_instance_valid(_surface_area))


func _stride(kind: String, running: bool) -> void:
	var pair: Array = MovementAudio.STEPS[kind]
	var index := _foot + (2 if running and kind != "swim" else 0)
	_foot = 1 - _foot
	var sound := JKAudio.load_wav(pair[index])
	if sound == null and kind != "swim":
		sound = JKAudio.load_wav("step_rock.wav")
	if sound:
		_step_player.stream = sound
		_step_player.pitch_scale = randf_range(0.97, 1.03)
		_step_player.play()


func _blade_contact(sound: String) -> void:
	var clip := JKAudio.load_wav(sound)
	if clip and _contact_player:
		_contact_player.stream = clip
		_contact_player.play()


func enter_water(area: Area3D) -> void:
	if not _water_areas.has(area):
		_water_areas.append(area)


func exit_water(area: Area3D) -> void:
	_water_areas.erase(area)


func _swim_surface() -> float:
	_surface_area = null
	var point := Vector2(global_position.x, global_position.z)
	var threshold := SWIM_EXIT_DEPTH if is_in_water else SWIM_ENTER_DEPTH
	var best := -9999.0
	var basin := -9999.0
	for area in _water_areas:
		if not is_instance_valid(area):
			continue
		var surface: float = area.get_meta("surface_y")
		if surface <= best or surface - global_position.y < 0.04:
			continue
		if area.has_meta("tunnel_fallback"):
			basin = surface
			continue
		if area.contains_surface(point):
			# An upper pool can sit above a dry passage or another pool.
			if not area.has_meta("raised_pool") or not _roof_below_surface(surface):
				best = surface
				_surface_area = area

	# Only use the map-wide fallback below head height under a solid roof.
	if best < -9000.0 and basin > -9000.0 and _roof_below_surface(basin):
		return basin
	return best if best - global_position.y >= threshold else -9999.0


func _roof_below_surface(surface: float) -> bool:
	if surface - global_position.y <= 1.55:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5,
			Vector3(global_position.x, surface, global_position.z), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") is StaticBody3D


func _surface_wave(delta: float, impact: float) -> void:
	if not is_instance_valid(_surface_area):
		_last_wave_pos = Vector3.INF
		return
	var surface: float = _surface_area.get_meta("surface_y")
	var depth := surface - global_position.y
	var pos := Vector3(global_position.x, surface, global_position.z)
	var travel := pos - _last_wave_pos
	_wake_delay -= delta
	if depth > 1.75 or not travel.is_finite() or travel.length() > 3.0:
		_last_wave_pos = pos if depth <= 1.75 else Vector3.INF
		if depth > 1.75 or impact == 0.0:
			return
	var map := _surface_area.get_parent()
	if not map.has_method("add_water_wave"):
		return
	if impact > 0.0:
		map.add_water_wave(pos, Vector2.ZERO, impact)
	elif _wake_delay <= 0.0 and travel.length() >= 0.48:
		var strength := smoothstep(0.0, 0.65, depth) * (1.0 - smoothstep(1.25, 1.75, depth))
		var boost := _force != null and _force.is_speed_active() and depth < 1.35
		var gain := 0.66 if boost else 0.0
		map.add_water_wave(pos, Vector2(travel.x, travel.z).normalized(), 0.24 + 0.52 * strength + gain)
	else:
		return
	_last_wave_pos = pos
	_wake_delay = 0.13


func _refresh_swimming(delta := 0.0) -> void:
	if _water_areas.is_empty() and not is_in_water:
		_surface_area = null
		_last_wave_pos = Vector3.INF
		return
	var previous := _water_surface_y
	var was_in := is_in_water
	_water_surface_y = _swim_surface()
	is_in_water = _water_surface_y > -9000.0
	var landing := is_in_water and not was_in and velocity.y < -2.0
	var breach := was_in and not is_in_water and velocity.y > 2.5
	var impact := clampf(-velocity.y * 0.12, 0.6, 1.8) if landing else (0.9 if breach else 0.0)
	_surface_wave(delta, impact)
	if is_in_water == was_in:
		return
	if landing or breach:
		_arena_audio.play("splash", "water_splash.wav", -3.0)
	else:
		_arena_audio.play("splash", "fsout1.wav", -7.0)
	if is_in_water:
		if landing and _water_surface_y - global_position.y <= 1.75:
			_spawn_water_splash(Vector3(global_position.x, _water_surface_y + 0.05, global_position.z), impact)
		velocity.y *= 0.35
	else:
		is_submerged = false
		if breach and is_instance_valid(_surface_area):
			_spawn_water_splash(Vector3(global_position.x, previous + 0.05, global_position.z), 0.9)


func _spawn_water_splash(pos: Vector3, intensity: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = int(18 * intensity)
	p.lifetime = 0.65
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 48.0
	p.initial_velocity_min = 2.4 * intensity
	p.initial_velocity_max = 5.2 * intensity
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.scale_amount_min = 0.025
	p.scale_amount_max = 0.095
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade

	p.mesh = WaterFX.spray()

	get_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	# Escape (ui_cancel) is handled by main.gd Pause Menu; cancel grenade prime if menu opens
	if event.is_action_pressed("ui_cancel"):
		_bow.cancel()
		_force.cancel_aim()
		_grenade_charging = false
		_grenade_charge = 0.0
		is_ads = false
		return

	if is_dead:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.relative.length_squared() > 0.25:
			_idle_timer = 0.0
		var sens := mouse_sensitivity * UserSettings.mouse_sensitivity_mult * (0.58 if is_ads else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-82.0), deg_to_rad(82.0))
		var sway_mult := 0.22 if is_ads else 1.0
		_sway_offset.x = clampf(_sway_offset.x - event.relative.x * 0.00045 * sway_mult, -0.045, 0.045)
		_sway_offset.y = clampf(_sway_offset.y + event.relative.y * 0.00045 * sway_mult, -0.035, 0.035)

	# Resolve direct Force chords before Godot matches their unmodified numbers.
	if _force != null and _force.handle_input(event):
		return
	if event is InputEventKey and event.pressed and event.alt_pressed and UserSettings.is_force_chord(event.keycode):
		return

	# Toggle 1st / 3rd person camera (default V / F1)
	if event.is_action_pressed("toggle_camera"):
		is_third_person = not is_third_person
		_apply_camera_mode()

	# Weapon slots & Thermal Detonator (all rebindable via Settings -> Keybindings!)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not _grenade_charging:
			if event.is_action_pressed("weapon_saber"):
				_select_weapon(1)
			elif event.is_action_pressed("weapon_pistol"):
				_select_weapon(2)
			elif event.is_action_pressed("weapon_rifle"):
				_select_weapon(3)
			elif event.is_action_pressed("weapon_crossbow"):
				_select_weapon(4)
			elif event.is_action_pressed("weapon_rail"):
				_select_weapon(5)
			elif event.is_action_pressed("weapon_concussion"):
				_select_weapon(8)
			elif event.is_action_pressed("weapon_sequencer"):
				_select_weapon(9)
			elif event.is_action_pressed("weapon_repeater"):
				_select_weapon(10)
		if event.is_action_pressed("use_bacta") or event.is_action_pressed("slot_bacta"):
			_request_bacta.rpc_id(1, _force._life)
		if _grenade_charging:
			if event.is_action_released(_grenade_action):
				_release_grenade()
		elif event.is_action_pressed("throw_detonator") or event.is_action_pressed("slot_thermal"):
			_grenade_action = "slot_thermal" if event.is_action_pressed("slot_thermal") else "throw_detonator"
			_start_grenade_charge()

		if event.is_action_pressed("aim_ads") and _grenade_charging:
			_grenade_impact_mode = not _grenade_impact_mode
			_play_sfx("td_beep.wav", -4.0, 1.38 if _grenade_impact_mode else 0.92)
			return

	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var base_slot := _pending_weapon if _swap_state != 0 else current_weapon
		if not _grenade_charging and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			for offset in range(1, 11):
				var slot := 1 + posmod(base_slot - 1 + offset * step, 10)
				if has_weapon(slot):
					_select_weapon(slot)
					break

	var can_attack := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _swap_state == 0 and not _grenade_charging
	if event.is_action_released("primary_attack") and _bow.started >= 0:
		if can_attack:
			_bow.release(false)
		else:
			_bow.cancel()
	var secondary := event.is_action_pressed("secondary_attack")
	if can_attack and (secondary or event.is_action_pressed("primary_attack")):
		if current_weapon == 5:
			_rail.fire(secondary)
		elif current_weapon == 8:
			_conc.fire(secondary)
		elif current_weapon in [9, 10]:
			_arsenal.fire(secondary)
		elif current_weapon == 4:
			if secondary:
				_bow.release(true)
			else:
				_bow.begin()
		elif current_weapon == 1:
			if not saber_active:
				saber_active = true
				_sync_saber.rpc(saber_active)
			elif _attack_timer <= 0.0:
				_sync_saber_swing.rpc(2 if secondary else (_swing_combo + 1) % 2)
		elif not secondary:
			_try_fire_blaster()

	# Toggle lightsaber ignition on/off (toggle_saber key or ADS button when holding saber)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and current_weapon == 1 and _swap_state == 0 and not _grenade_charging:
		if event.is_action_pressed("toggle_saber") or event.is_action_pressed("aim_ads"):
			saber_active = not saber_active
			_sync_saber.rpc(saber_active)



func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_all_muzzle_flashes(false)
	if not is_dead:
		_refresh_swimming(delta)
	if _force != null:
		_force.tick(delta)
		if _force.blinded_timer > 0.0 and _grenade_charging:
			_grenade_charging = false
			_grenade_charge = 0.0
			_grenade_cook_time = 0.0
	if _bow.started >= 0 and (not _bow.usable() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		_bow.cancel()
	if not is_multiplayer_authority():
		_attack_timer = maxf(0, _attack_timer - delta)

	# Authoritative server ticks respawn timers for all dead players (host + remote peers!)
	if multiplayer.is_server() and is_dead:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			var main_node := get_tree().current_scene
			var sp_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 0.0))
			if main_node != null and main_node.has_method("get_next_spawn_transform"):
				sp_xf = main_node.call("get_next_spawn_transform")
			_rpc_respawn.rpc(sp_xf.origin, sp_xf.basis.get_euler())

	if not is_multiplayer_authority():
		return

	if is_dead:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		_damage_flash = move_toward(_damage_flash, 0.0, delta * 1.4)
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
		if _camera_shake > 0.001 and camera != null:
			camera.h_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.24
			camera.v_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.24
			_camera_shake = move_toward(_camera_shake, 0.0, delta * 1.45)
		_update_hud(false)
		return

	if _check_wall and _attack_timer <= 0.36:
		_check_wall = false
		if saber_active and current_weapon == 1 and _attack_timer > 0.0:
			var start := global_position + Vector3.UP * 1.15
			var ray := PhysicsRayQueryParameters3D.create(start, start - global_basis.z * 1.9, collision_mask, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.get("collider") is StaticBody3D:
				_blade_contact("ltsaberhit%02d.wav" % randi_range(5, 7))
	var running := Input.is_action_pressed("run")
	var speed_boost: bool = (_force != null and _force.is_speed_active())
	var speed_mult: float = (_force.get_speed_multiplier() if _force != null else 1.0)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _force != null and _force.is_gripped():
		input_dir = Vector2.ZERO

	if is_in_water:
		is_submerged = camera.global_position.y < (_water_surface_y - 0.05)

		var cam_basis := camera.global_transform.basis
		var forward := -cam_basis.z
		var right := cam_basis.x
		var swim_dir := (right * input_dir.x - forward * input_dir.y)

		var swim_up := Input.is_action_pressed("jump")
		var swim_down := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)
		if swim_up and not _force.is_gripped():
			swim_dir.y += 1.0
		if swim_down and not _force.is_gripped():
			swim_dir.y -= 1.0

		if swim_dir.length_squared() > 0.001:
			swim_dir = swim_dir.normalized()

		if swim_dir.length_squared() > 0.01:
			_stroke_timer -= delta
			if _stroke_timer <= 0.0:
				_stride("swim", false)
				_stroke_timer = 0.58
		else:
			_stroke_timer = 0.12
		var target_swim := swim_speed * speed_mult
		velocity = velocity.lerp(swim_dir * target_swim, clampf(swim_accel * delta, 0.0, 1.0))

		if not swim_down and not swim_up:
			velocity.y = lerpf(velocity.y, -0.35, delta * water_drag)

		var near_surface := (global_position.y + 1.25) >= (_water_surface_y - 0.45)
		if near_surface and Input.is_action_just_pressed("jump") and not _force.charging_jump() and not _force.is_gripped():
			velocity.y = jump_velocity * 1.08
		if _force.charging_jump():
			velocity.y = 0.0
	else:
		is_submerged = false

		if not is_on_floor():
			velocity.y -= gravity * delta
			_max_fall_speed = maxf(_max_fall_speed, -velocity.y)

		if Input.is_action_just_pressed("jump") and is_on_floor() and not _force.charging_jump() and not _force.is_gripped():
			velocity.y = jump_velocity
			_play_land_sfx(MovementAudio.JUMPS[_ground_sound()], -5.0)

		is_ads = (current_weapon > 1 and current_weapon != 9) and (_swap_state == 0) and (not _grenade_charging) and not is_third_person and Input.is_action_pressed("aim_ads") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		var weight_mult: float = float(WEAPON_SPEED_MULT.get(current_weapon, 1.0))
		if is_ads:
			weight_mult *= 0.65

		var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		var target_speed := base_speed * (1.0 if running else 0.65) * weight_mult * speed_mult
		var accel := ground_accel if is_on_floor() else air_accel

		if _force.is_gripped():
			velocity.x = 0.0
			velocity.z = 0.0
		elif is_on_floor() or not input_dir.is_zero_approx():
			velocity.x = move_toward(velocity.x, wish_dir.x * target_speed, accel * target_speed * delta * 0.25)
			velocity.z = move_toward(velocity.z, wish_dir.z * target_speed, accel * target_speed * delta * 0.25)

		_stroke_timer = 0.18

	# Toggle underwater ambient loop smoothly
	if _underwater_player != null and _underwater_player.stream != null:
		if is_submerged and not _underwater_player.playing:
			_underwater_player.play()
		elif not is_submerged and _underwater_player.playing:
			_underwater_player.stop()

	var ads_fov := 42.0 if current_weapon == 3 else 62.0
	var motion := Vector2(velocity.x, velocity.z).length()
	var rush := smoothstep(2.0, base_speed * 1.35, motion) if speed_boost and not is_ads else 0.0
	_speed_view = move_toward(_speed_view, rush, delta * 4.0)
	var target_fov := ads_fov if is_ads else (78.0 if is_submerged else 84.0) + _speed_view * 6.0
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 11.0))

	_force.advance_jump(delta)
	var before_slide := velocity
	move_and_slide()
	_force.check_impact(before_slide)
	if is_dead:
		return

	# Fall / landing thud sound + subtle camera weight dip on touchdown
	if not is_in_water:
		var on_floor_now := is_on_floor()
		var travel := get_position_delta()
		var speed := Vector2(travel.x, travel.z).length() / maxf(delta, 0.001)
		if on_floor_now and _was_on_floor and speed > 1.8 and not input_dir.is_zero_approx():
			_step_timer -= delta * minf(speed / base_speed, 1.8)
			if _step_timer <= 0.0:
				_step_timer = 0.34
				_stride(_ground_sound(), running or speed_boost)
		else:
			_step_timer = 0.12
		if on_floor_now and not _was_on_floor:
			if _max_fall_speed > 17.0:
				_play_land_sfx("land_hard.wav", -1.5, randf_range(0.92, 1.04))
				_land_dip = clampf(_max_fall_speed * 0.008, 0.10, 0.22)
			elif _max_fall_speed > 5.5:
				var landing: String = MovementAudio.LANDINGS[_ground_sound()]
				_play_land_sfx(landing if JKAudio.load_wav(landing) else "land_soft.wav", -4.5, randf_range(0.95, 1.05))
				_land_dip = clampf(_max_fall_speed * 0.004, 0.03, 0.08)
			_max_fall_speed = 0.0
		elif not on_floor_now:
			_max_fall_speed = maxf(_max_fall_speed, -velocity.y)
		_was_on_floor = on_floor_now
	else:
		_max_fall_speed = 0.0
		_was_on_floor = false

	_land_dip = move_toward(_land_dip, 0.0, delta * 0.95)
	if head != null:
		head.position.y = _base_head_y - _land_dip

	_update_third_person_idle_orbit(delta, input_dir)
	_update_character_animation(delta, speed_boost)
	_update_fp_saber_swing(delta)
	_update_hud(speed_boost)


func _update_third_person_idle_orbit(delta: float, input_dir: Vector2) -> void:
	var active_input := _force.is_aiming() or input_dir.length_squared() > 0.01 or _attack_timer > 0.0 or Input.is_action_pressed("jump")
	if not is_third_person or active_input:
		_idle_timer = 0.0
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		spring_arm.rotation.y = _orbit_yaw
		if is_third_person:
			spring_arm.position = spring_arm.position.lerp(Vector3(0.35, 0.25, 0.0), clampf(delta * 6.0, 0.0, 1.0))
		else:
			spring_arm.rotation.y = 0.0
			_orbit_yaw = 0.0
		return

	_idle_timer += delta
	if _idle_timer >= 10.0:
		# Slowly orbit 360 degrees around Carlson and center him in frame!
		_orbit_yaw = wrapf(_orbit_yaw + delta * 0.42, -PI, PI)
		spring_arm.rotation.y = _orbit_yaw
		spring_arm.position = spring_arm.position.lerp(Vector3(0.0, 0.12, 0.0), clampf(delta * 2.5, 0.0, 1.0))
		head.rotation.x = lerpf(head.rotation.x, deg_to_rad(-10.0), clampf(delta * 2.0, 0.0, 1.0))
	else:
		_orbit_yaw = lerp_angle(_orbit_yaw, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		spring_arm.rotation.y = _orbit_yaw
		spring_arm.position = spring_arm.position.lerp(Vector3(0.35, 0.25, 0.0), clampf(delta * 6.0, 0.0, 1.0))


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
	elif horiz_speed > 4.2 and (Input.is_action_pressed("run") or speed_boost):
		desired = "Running"
		anim_speed = 1.45 if speed_boost else 1.05
	elif horiz_speed > 0.45:
		desired = "Walking"
		anim_speed = 1.1

	if desired != _current_anim:
		_sync_anim.rpc(desired, anim_speed)
	elif _anim_player != null:
		_anim_player.speed_scale = anim_speed


func _apply_swap_offset(xf: Transform3D, amount: float) -> Transform3D:
	if amount <= 0.001:
		return xf
	var eased := amount * amount * (3.0 - 2.0 * amount)
	var out := xf
	out.origin += Vector3(0.0, -0.36 * eased, 0.10 * eased)
	out.basis = out.basis * Basis.from_euler(Vector3(deg_to_rad(-38.0 * eased), 0.0, deg_to_rad(-12.0 * eased)))
	return out


func _update_fp_saber_swing(delta: float) -> void:
	# 0a. Advance 2-phase weapon swap animation (0.16s holster down -> swap -> 0.18s draw up)
	if is_multiplayer_authority() and _swap_state != 0:
		if _swap_state == 1:
			_swap_progress = move_toward(_swap_progress, 1.0, delta * 6.2)
			if _swap_progress >= 1.0:
				is_third_person = (_pending_weapon == 1)
				_sync_weapon.rpc(_pending_weapon)
				# Snap newly equipped 1st-person weapon to lowered pose so it rises smoothly from off-screen
				if current_weapon == 1:
					if saber_pivot != null:
						saber_pivot.transform = _apply_swap_offset(_fp_saber_base_transform, 1.0)
					_blade_extend = 0.0
					if saber_active:
						_play_sfx("saber_on.wav", -3.5, 1.0)
					else:
						_play_sfx("weapon_swap.wav", -5.0, 1.05)
				else:
					if _fp_blasters.has(current_weapon) and _fp_blaster_base.has(current_weapon):
						(_fp_blasters[current_weapon]["root"] as Node3D).transform = _apply_swap_offset(_fp_blaster_base[current_weapon], 1.0)
					var draw: String = {2:"pistout1.wav", 3:"trprout.wav", 4:"weapon_swap.wav", 5:"weapon_swap.wav", 8:"weapon_swap.wav"}.get(current_weapon, "weapon_swap.wav")
					_play_sfx(draw if JKAudio.load_wav(draw) else "weapon_swap.wav", -4.5)
				_swap_state = 2
		elif _swap_state == 2:
			_swap_progress = move_toward(_swap_progress, 0.0, delta * 5.4)
			if _swap_progress <= 0.0:
				_swap_progress = 0.0
				_swap_state = 0

	# 0b. Blaster fire cooldown, grenade cooldown & OG Hold-G charge/over-cook state, camera shake, ADS & recoil
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	if _grenade_cooldown > 0.0:
		_grenade_cooldown = maxf(0.0, _grenade_cooldown - delta)
	if _camera_shake > 0.001 and camera != null:
		camera.h_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.24
		camera.v_offset = randf_range(-1.0, 1.0) * _camera_shake * 0.24
		_camera_shake = move_toward(_camera_shake, 0.0, delta * 1.45)
	elif camera != null:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	if _grenade_charging:
		_grenade_cook_time += delta
		_grenade_charge = clampf(_grenade_charge + delta * 0.92, 0.0, 1.0)
		_grenade_raise = move_toward(_grenade_raise, 1.0, delta * 9.5)
		_grenade_beep_t -= delta
		if _grenade_beep_t <= 0.0:
			var urgent := _grenade_cook_time > 1.85
			_grenade_beep_t = 0.11 if urgent else lerpf(0.36, 0.18, _grenade_charge)
			_play_sfx("td_beep.wav", -4.5 if urgent else -7.0, 1.48 if urgent else lerpf(0.95, 1.32, _grenade_charge))
		if _grenade_cook_time >= 3.0:
			_overcook_grenade()
	elif _grenade_throw_anim > 0.0:
		_grenade_throw_anim = maxf(0.0, _grenade_throw_anim - delta * 4.2)
		if _grenade_throw_anim <= 0.0:
			_grenade_raise = 0.0
	else:
		_grenade_raise = move_toward(_grenade_raise, 0.0, delta * 7.5)

	_ads_blend = move_toward(_ads_blend, 1.0 if is_ads else 0.0, delta * 9.5)
	_hip_bloom = move_toward(_hip_bloom, 0.0, delta * (3.4 if is_ads else 1.55))
	_damage_flash = move_toward(_damage_flash, 0.0, delta * 2.2)
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
	_recoil_kick = move_toward(_recoil_kick, 0.0, delta * 7.5)
	if is_multiplayer_authority() and current_weapon in [3, 10] and _swap_state == 0 and not _grenade_charging and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if current_weapon == 10:
			var alt := Input.is_action_pressed("secondary_attack")
			if alt or Input.is_action_pressed("primary_attack"):
				_arsenal.fire(alt)
		elif Input.is_action_pressed("primary_attack") and _fire_cooldown <= 0.0:
			_try_fire_blaster()

	# 1. Smooth plasma blade ignition / retraction + live hum flicker (retract while holstering saber!)
	var holding_saber := (current_weapon == 1)
	var holstering_saber := (holding_saber and _swap_state == 1)
	var target_ext := 1.0 if (holding_saber and saber_active and not holstering_saber) else 0.0
	_blade_extend = move_toward(_blade_extend, target_ext, delta * 7.5)
	_flicker_time += delta
	var flicker := 1.0 + sin(_flicker_time * 47.0) * 0.04 + sin(_flicker_time * 83.0) * 0.025
	var show_body := is_third_person or not is_multiplayer_authority()
	var blade_vis := _blade_extend > 0.01 and holding_saber

	if _fp_blade_pivot != null:
		_fp_blade_pivot.visible = blade_vis and not show_body
		_fp_blade_pivot.scale = Vector3(1.0, maxf(0.001, _blade_extend), 1.0)
	if _fp_aura != null:
		_fp_aura.scale = Vector3(flicker, 1.0, flicker)
	if _fp_light != null:
		_fp_light.visible = blade_vis and not show_body
		_fp_light.light_energy = 1.15 * _blade_extend * flicker

	if _tp_blade_pivot != null:
		_tp_blade_pivot.visible = blade_vis and show_body
		_tp_blade_pivot.scale = Vector3(1.0, maxf(0.001, _blade_extend), 1.0)
	if _tp_aura != null:
		_tp_aura.scale = Vector3(flicker, 1.0, flicker)
	if _tp_light != null:
		_tp_light.visible = blade_vis and show_body
		_tp_light.light_energy = 1.10 * _blade_extend * flicker

	# 2. Shared 1st-person weapon sway, idle breathing, walk/run figure-8 bob, and strafe tilt
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var bob_offset := Vector3.ZERO
	var sway_rot := Vector3.ZERO
	var ads_damp := lerpf(1.0, 0.18, _ads_blend)

	if is_on_floor() and horiz_speed > 0.6 and not is_in_water:
		var bob_freq := clampf(horiz_speed * 1.15, 6.0, 15.0)
		_bob_time += delta * bob_freq
		var bob_amp := clampf(horiz_speed / 12.0, 0.25, 1.0) * ads_damp
		bob_offset.x = cos(_bob_time * 0.5) * 0.014 * bob_amp
		bob_offset.y = absf(sin(_bob_time * 0.5)) * -0.018 * bob_amp
		sway_rot.z = cos(_bob_time * 0.5) * deg_to_rad(1.8) * bob_amp
	else:
		_bob_time += delta * 1.8
		bob_offset.y = sin(_bob_time) * 0.0045 * ads_damp
		bob_offset.x = cos(_bob_time * 0.5) * 0.003 * ads_damp

	var local_vel := transform.basis.inverse() * velocity
	sway_rot.z += clampf(-local_vel.x * 0.008, -0.07, 0.07) * ads_damp
	sway_rot.y += _sway_offset.x * 1.8
	sway_rot.x += _sway_offset.y * 1.5

	# Combine weapon swap dip + grenade prime/throw dip so gun smoothly drops out of view when holding G!
	var weapon_dip := maxf(_swap_progress, maxf(_grenade_raise, _grenade_throw_anim))
	if current_weapon == 9:
		weapon_dip = maxf(weapon_dip, _arsenal.placement_dip())

	# Animate active 1st-person weapon (Saber vs. Hip-Fire / ADS Bryar & E-11 Blaster + holster/draw dip!)
	if current_weapon == 1 and saber_pivot != null:
		var rest := _fp_saber_base_transform
		rest.origin += Vector3(_sway_offset.x + bob_offset.x, _sway_offset.y + bob_offset.y, 0.0)
		rest.basis = rest.basis * Basis.from_euler(sway_rot)
		rest = _apply_swap_offset(rest, weapon_dip)

		if _attack_timer > 0.0 and _swap_state == 0 and not _grenade_charging:
			var t := clampf(1.0 - (_attack_timer / (0.9 if _swing_combo == 2 else 0.55)), 0.0, 1.0)
			var swing_arc := sin(pow(t, 0.72) * PI)
			var elbow := Vector3(0.58, -0.38, -0.24)
			var slash_rot: Basis
			if _swing_combo == 2:
				slash_rot = Basis(Vector3(0.1, 1.0, 0.16).normalized(), deg_to_rad(108.0 * sin(PI * t)))
			elif _swing_combo == 0:
				slash_rot = Basis(Vector3(0.25, 1.0, 0.30).normalized(), deg_to_rad(68.0 * swing_arc))
			else:
				slash_rot = Basis(Vector3(-0.35, 1.0, -0.25).normalized(), deg_to_rad(56.0 * swing_arc))
			var target := Transform3D(slash_rot * rest.basis, elbow + slash_rot * (rest.origin - elbow))
			saber_pivot.transform = saber_pivot.transform.interpolate_with(target, clampf(delta * 24.0, 0.0, 1.0))
		else:
			var follow_spd := 26.0 if weapon_dip > 0.01 else 14.0
			saber_pivot.transform = saber_pivot.transform.interpolate_with(rest, clampf(delta * follow_spd, 0.0, 1.0))
	elif _fp_blasters.has(current_weapon) and _fp_blaster_base.has(current_weapon):
		var b_root: Node3D = _fp_blasters[current_weapon]["root"]
		# On E-11 Rifle (slot 3), seamlessly hide solid scope cap once zoomed into the 2x optic!
		var scope_engaged := (current_weapon == 3) and (_ads_blend > 0.72) and not show_body
		b_root.visible = (not show_body) and (not scope_engaged)
		var hip_xf: Transform3D = _fp_blaster_base[current_weapon]
		var ads_xf: Transform3D = _fp_blaster_ads.get(current_weapon, hip_xf)
		var base_xf := hip_xf.interpolate_with(ads_xf, _ads_blend)
		var target_xf := base_xf
		var rec_scale := lerpf(1.0, 0.52, _ads_blend)
		target_xf.origin += Vector3(
			_sway_offset.x * 0.7 + bob_offset.x,
			_sway_offset.y * 0.7 + bob_offset.y + _recoil_kick * 0.010 * rec_scale,
			_recoil_kick * 0.060 * rec_scale
		)
		var kick_rot := Vector3(deg_to_rad(_recoil_kick * 8.5 * rec_scale), 0.0, 0.0)
		target_xf.basis = target_xf.basis * Basis.from_euler(sway_rot + kick_rot)
		target_xf = _apply_swap_offset(target_xf, weapon_dip)
		var follow_spd := 28.0 if weapon_dip > 0.01 else 20.0
		b_root.transform = b_root.transform.interpolate_with(target_xf, clampf(delta * follow_spd, 0.0, 1.0))

	# 3. Animate in-hand Thermal Detonator (rises when holding G, pulls back as power charges, flings forward on release!)
	if _fp_detonator != null:
		var show_det := is_multiplayer_authority() and (not is_third_person) and (_grenade_charging or _grenade_throw_anim > 0.55)
		_fp_detonator.visible = show_det
		if show_det:
			var d_xf := _fp_det_base_xf
			var drop_in := (1.0 - _grenade_raise) * 0.30
			# Pull back & slightly up as throw charge builds + subtle arm tremor at high power
			var jitter := sin(_flicker_time * 38.0) * 0.004 * _grenade_charge if _grenade_charging else 0.0
			var windup := Vector3(0.04 * _grenade_charge + jitter, 0.065 * _grenade_charge - drop_in, 0.095 * _grenade_charge)
			var throw_push := Vector3.ZERO
			var throw_pitch := 0.0
			if _grenade_throw_anim > 0.0:
				var swing := clampf((1.0 - _grenade_throw_anim) * 2.5, 0.0, 1.0)
				throw_push = Vector3(-0.08 * swing, 0.05 * swing, -0.32 * swing)
				throw_pitch = deg_to_rad(-42.0 * swing)
			d_xf.origin += windup + throw_push + Vector3(_sway_offset.x * 0.6 + bob_offset.x, _sway_offset.y * 0.6 + bob_offset.y, 0.0)
			d_xf.basis = d_xf.basis * Basis.from_euler(sway_rot + Vector3(deg_to_rad(18.0 * _grenade_charge) + throw_pitch, 0.0, 0.0))
			_fp_detonator.transform = _fp_detonator.transform.interpolate_with(d_xf, clampf(delta * 22.0, 0.0, 1.0))

			# Pulsing activation LED on in-hand detonator (red = Timed, amber = Impact)
			var pulse_hz := lerpf(10.0, 26.0, _grenade_charge)
			var led_on := sin(_flicker_time * pulse_hz) > 0.0
			var lcol := Color(1.0, 0.55, 0.10, 1.0) if _grenade_impact_mode else Color(1.0, 0.16, 0.08, 1.0)
			if _fp_det_led_mat != null:
				_fp_det_led_mat.albedo_color = lcol if led_on else Color(0.22, 0.04, 0.02, 1.0)
				_fp_det_led_mat.emission = lcol if led_on else Color(0.10, 0.02, 0.01, 1.0)
			if _fp_det_light != null:
				_fp_det_light.light_color = lcol
				_fp_det_light.light_energy = 1.6 if led_on else 0.15


@rpc("authority", "call_local", "reliable")
func _request_bacta(life: int) -> void:
	if not multiplayer.is_server() or life != _force._life or is_dead or health >= 100 or bacta <= 0:
		return
	bacta -= 1
	_rpc_sync_vitals.rpc(minf(100, health + 30), shields, false)
	if is_multiplayer_authority():
		_arena_audio.play("pickup", "bactause01.wav", -4.0, "saber_on.wav")
	else:
		_bacta_used.rpc_id(get_multiplayer_authority(), bacta)


@rpc("any_peer", "call_remote", "reliable")
func _bacta_used(remaining: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not is_multiplayer_authority():
		return
	bacta = remaining
	_arena_audio.play("pickup", "bactause01.wav", -4.0, "saber_on.wav")


func collect_supply(kind: String, energy: int) -> void:
	if not multiplayer.is_server() or is_dead:
		return
	var label := kind.to_upper()
	var amount := 0
	match kind:
		"bacta":
			if bacta >= MAX_BACTA:
				return
			label = "BACTA TANK"
			amount = 1
		"health", "shield", "fullshield":
			if kind == "fullshield":
				label = "FULL SHIELD"
			amount = ceili(minf(100 if kind == "fullshield" else 25, 100 - (health if kind == "health" else shields)))
			_rpc_sync_vitals.rpc(minf(100, health + amount) if kind == "health" else health,
				minf(100, shields + amount) if kind != "health" else shields, false)
		"bryar", "rifle", "energy":
			if kind != "energy":
				var slot := 2 if kind == "bryar" else 3
				if not has_weapon(slot):
					_sync_inventory.rpc(missing_weapons & ~(1 << slot), current_weapon)
			amount = mini(energy, 300 - ammo)
			label = {"energy":"ENERGY CELLS", "bryar":"BRYAR", "rifle":"E-11"}[kind]
		"sequencer":
			amount = mini(3, MAX_SEQUENCERS - sequencers)
			label = "SEQUENCER CHARGES"
		"thermal":
			label = "THERMAL DETONATORS"
			amount = mini(3, MAX_GRENADES - grenades)
		"rail", "detonator":
			if kind == "detonator" and not has_weapon(5):
				_sync_inventory.rpc(missing_weapons & ~(1 << 5), current_weapon)
			label = "RAIL CHARGES" if kind == "rail" else "RAIL DETONATOR"
			amount = mini(3, 30 - rail_charges)
		"power", "crossbow", "concussion", "repeater":
			if kind == "crossbow" and not has_weapon(4):
				_sync_inventory.rpc(missing_weapons & ~(1 << 4), current_weapon)
			if kind == "repeater" and not has_weapon(10):
				_sync_inventory.rpc(missing_weapons & ~(1 << 10), current_weapon)
			if kind == "concussion" and not has_weapon(8):
				_sync_inventory.rpc(missing_weapons & ~(1 << 8), current_weapon)
			label = {"power":"POWER CELLS", "crossbow":"CROSSBOW", "concussion":"CONCUSSION RIFLE", "repeater":"IMPERIAL REPEATER"}[kind]
			amount = mini(24, 300 - power_cells)
		_:
			return
	_supply_received(kind, amount, label)
	if not is_multiplayer_authority():
		_supply_received.rpc_id(get_multiplayer_authority(), kind, amount, label)


@rpc("any_peer", "call_remote", "reliable")
func _supply_received(kind: String, amount: int, label: String) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	match kind:
		"bacta": bacta = mini(MAX_BACTA, bacta + amount)
		"energy", "bryar", "rifle": ammo = mini(300, ammo + amount)
		"power", "crossbow", "concussion", "repeater": power_cells = mini(300, power_cells + amount)
		"sequencer": sequencers = mini(MAX_SEQUENCERS, sequencers + amount)
		"thermal": grenades = mini(MAX_GRENADES, grenades + amount)
		"rail", "detonator": rail_charges = mini(30, rail_charges + amount)
	_pickup_label = label + (" +%d" % amount if amount > 0 else "")
	_pickup_time = 2.0
	if is_multiplayer_authority() and ArenaAudio.SUPPLY.has(kind):
		_arena_audio.play("pickup", ArenaAudio.SUPPLY[kind], -4.0, "weapon_swap.wav")


# Only the host snapshots inventory. Sabers are personal and cannot be lost.
func pack_contents() -> Dictionary:
	return {"skin": pack_id, "guns": ((1 << 2) | (1 << 3) | (1 << 4) | (1 << 5) | (1 << 8) | (1 << 10)) & ~missing_weapons,
		"energy": ammo, "power": power_cells, "rail": rail_charges, "thermal": grenades, "sequencer": sequencers}


func needs_pack(loot: Dictionary) -> bool:
	return not loot.is_empty() and ((missing_weapons & loot.guns) != 0 or
		(ammo < 300 and loot.energy > 0) or (power_cells < 300 and loot.power > 0) or
		(sequencers < MAX_SEQUENCERS and loot.get("sequencer", 0) > 0) or
		(rail_charges < 30 and loot.rail > 0) or (grenades < MAX_GRENADES and loot.thermal > 0))


func collect_pack(loot: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	if missing_weapons & loot.guns:
		_sync_inventory.rpc(missing_weapons & ~loot.guns, current_weapon)
	_receive_pack(loot)
	if not is_multiplayer_authority():
		_receive_pack.rpc_id(get_multiplayer_authority(), loot)


@rpc("any_peer", "call_remote", "reliable")
func _receive_pack(loot: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	ammo = mini(300, ammo + loot.energy)
	power_cells = mini(300, power_cells + loot.power)
	sequencers = mini(MAX_SEQUENCERS, sequencers + int(loot.get("sequencer", 0)))
	rail_charges = mini(30, rail_charges + loot.rail)
	grenades = mini(MAX_GRENADES, grenades + loot.thermal)
	_pickup_label = Profiles.PACKS[loot.skin].to_upper() + " BACKPACK"
	_pickup_time = 2.0
	if is_multiplayer_authority():
		_arena_audio.play("pickup", "powerpu1.wav", -4.0, "weapon_swap.wav")


func has_weapon(slot: int) -> bool:
	return slot in [1, 2, 3, 4, 5, 8, 9, 10] and (missing_weapons & (1 << slot)) == 0


@rpc("any_peer", "call_local", "reliable")
func _sync_inventory(missing: int, equipped: int) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	missing_weapons = missing
	_swap_state = 0
	_swap_progress = 0.0
	is_ads = false
	_ads_blend = 0.0
	_pending_weapon = equipped
	_sync_weapon(equipped)


func disarm_to(caster: CharacterBody3D) -> void:
	if not multiplayer.is_server() or current_weapon not in [2, 3, 4, 5, 8, 10]:
		return
	var bit := 1 << current_weapon
	_sync_inventory.rpc(missing_weapons | bit, 1)
	# If the caster was disarmed earlier, pulling that slot back restores it.
	if (int(caster.get("missing_weapons")) & bit) != 0:
		caster.rpc("_sync_inventory", int(caster.get("missing_weapons")) & ~bit, caster.get("current_weapon"))


func _select_weapon(slot: int) -> void:
	if not has_weapon(slot):
		return
	if _swap_state == 0 and slot == current_weapon:
		return
	if _swap_state != 0 and slot == _pending_weapon:
		return
	_bow.cancel()
	is_ads = false
	_pending_weapon = slot
	_idle_timer = 0.0
	if _swap_state != 1:
		if current_weapon == 1 and saber_active:
			_play_sfx("saber_off.wav", -4.5, 1.0)
		else:
			_play_sfx("weapon_swap.wav", -5.5, 0.90)
	_swap_state = 1


@rpc("authority", "call_local", "reliable")
func _sync_weapon(slot: int) -> void:
	if not has_weapon(slot):
		return
	if slot != current_weapon:
		_bow.cancel()
	current_weapon = slot
	_apply_camera_mode()
	_apply_saber_state(false)


func _start_grenade_charge() -> void:
	if _force.blinded_timer > 0.0 or _grenade_cooldown > 0.0 or grenades <= 0 or _grenade_charging:
		return
	is_ads = false
	_bow.cancel()
	_grenade_charging = true
	_grenade_charge = 0.0
	_grenade_cook_time = 0.0
	_grenade_impact_mode = false
	_grenade_beep_t = 0.30
	_idle_timer = 0.0
	if _fp_detonator != null:
		_fp_detonator.transform = _apply_swap_offset(_fp_det_base_xf, 0.9)
	_play_sfx("td_arm.wav", -3.0, 1.0)


func _overcook_grenade() -> void:
	_grenade_charging = false
	_grenade_charge = 0.0
	_grenade_cook_time = 0.0
	_grenade_raise = 0.0
	_grenade_throw_anim = 0.0
	if grenades <= 0:
		return
	grenades -= 1
	_grenade_cooldown = 0.90
	var cam_fwd := -camera.global_transform.basis.z
	var blast_pos := camera.global_position + cam_fwd * 0.55 + Vector3(0.0, -0.10, 0.0)
	_sync_throw_grenade.rpc(blast_pos, Vector3.ZERO, false, 0.0)


func _release_grenade() -> void:
	if not _grenade_charging or _force.blinded_timer > 0.0:
		return
	_grenade_charging = false
	var cooked := _grenade_cook_time
	_grenade_cook_time = 0.0
	if grenades <= 0:
		_grenade_charge = 0.0
		return
	grenades -= 1
	_grenade_cooldown = 0.55
	_grenade_throw_anim = 1.0
	_idle_timer = 0.0

	var cam_fwd := -camera.global_transform.basis.z
	var start_pos := camera.global_position + cam_fwd * 0.65 + Vector3(0.0, -0.08, 0.0)
	if _fp_detonator != null and _fp_detonator.visible:
		start_pos = _fp_detonator.global_position + cam_fwd * 0.25
	var throw_spd := lerpf(13.5, 29.0, _grenade_charge)
	var up_arc := lerpf(3.4, 5.8, _grenade_charge)
	var throw_vel := cam_fwd * throw_spd + Vector3(0.0, up_arc, 0.0) + velocity * 0.30
	var is_impact := _grenade_impact_mode
	var rem_fuse := -1.0 if is_impact else clampf(3.0 - cooked, 0.35, 2.65)
	_grenade_charge = 0.0
	_sync_throw_grenade.rpc(start_pos, throw_vel, is_impact, rem_fuse)


@rpc("authority", "call_local", "reliable")
func _sync_throw_grenade(start_pos: Vector3, throw_vel: Vector3, impact_mode: bool = false, fuse_override: float = -1.0) -> void:
	if is_dead or _force.blinded_timer > 0.0:
		return
	if multiplayer.is_server() and not is_multiplayer_authority():
		if grenades <= 0:
			return
		grenades -= 1
	var det := ThermalDetonator.new()
	det.visible = not _force.concealed_from_viewer()
	get_tree().current_scene.add_child(det)
	det.setup(start_pos, throw_vel, get_rid(), impact_mode, fuse_override, get_multiplayer_authority())
	if not is_multiplayer_authority() and fuse_override != 0.0:
		_arena_audio.play("weapon", "td_throw.wav")
	if is_multiplayer_authority() and fuse_override != 0.0:
		_play_sfx("td_throw.wav", -4.0, randf_range(0.95, 1.08))


func add_camera_shake(amount: float) -> void:
	if is_multiplayer_authority():
		_camera_shake = clampf(maxf(_camera_shake, amount), 0.0, 1.0)


func _get_hip_spread(is_rifle: bool) -> float:
	# Faster-firing guns have wider base hip-fire spread AND steeper sustained-fire bloom!
	# Aiming Down Sights (RMB) collapses bloom to pinpoint accuracy.
	if is_ads:
		return 0.0025 if is_rifle else 0.0012
	var base_hip := 0.032 if is_rifle else 0.015
	var max_bloom_add := 0.068 if is_rifle else 0.028
	var horiz_spd := Vector2(velocity.x, velocity.z).length()
	var move_pen := clampf(horiz_spd / 12.0, 0.0, 1.0) * 0.018 + (0.016 if (not is_on_floor() and not is_in_water) else 0.0)
	return base_hip + _hip_bloom * max_bloom_add + move_pen


func _try_fire_blaster() -> void:
	if current_weapon not in [2, 3] or is_dead or _force.blinded_timer > 0.0 or _fire_cooldown > 0.0 or ammo <= 0:
		return
	var is_rifle := (current_weapon == 3)
	var cost := 2 if is_rifle else 1
	if ammo < cost:
		return
	ammo = maxi(0, ammo - cost)
	_fire_cooldown = 0.13 if is_rifle else 0.26
	_recoil_kick = 0.85 if is_rifle else 1.15
	_idle_timer = 0.0

	# Raycast from center crosshair so blaster bolts converge dead-on your reticle!
	var cam_origin := camera.global_position
	var cam_fwd := -camera.global_transform.basis.z
	var aim_target := cam_origin + cam_fwd * 180.0
	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(cam_origin, aim_target)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			aim_target = hit["position"]

	# Spawn bolt from active muzzle (1st-person or 3rd-person)
	var muzzle_pos := cam_origin + cam_fwd * 0.6
	var dict: Dictionary = _tp_blasters.get(current_weapon, {}) if is_third_person else _fp_blasters.get(current_weapon, {})
	if dict.has("muzzle"):
		muzzle_pos = (dict["muzzle"] as Node3D).global_position

	var dir := (aim_target - muzzle_pos).normalized()
	var spread := _get_hip_spread(is_rifle)
	if spread > 0.0:
		# Circular cone dispersion (more natural than square box spread!)
		var ang := randf() * TAU
		var rad := sqrt(randf()) * spread
		var right := camera.global_transform.basis.x
		var up := camera.global_transform.basis.y
		dir = (dir + right * (cos(ang) * rad) + up * (sin(ang) * rad)).normalized()

	# Faster guns kick bloom up much faster on sustained hip-fire!
	var bloom_step := 0.24 if is_rifle else 0.14
	_hip_bloom = clampf(_hip_bloom + (bloom_step * 0.22 if is_ads else bloom_step), 0.0, 1.0)

	var bolt_col := Color(1.0, 0.14, 0.08) if is_rifle else Color(1.0, 0.28, 0.10)
	var dmg := 16.0 if is_rifle else 24.0
	_sync_fire_bolt.rpc(muzzle_pos, dir, 72.0, bolt_col, dmg, current_weapon)


@rpc("authority", "call_local", "reliable")
func _sync_fire_bolt(origin: Vector3, dir: Vector3, speed: float, col: Color, dmg: float, weapon_slot: int) -> void:
	if is_dead or _force.blinded_timer > 0.0 or weapon_slot not in [2, 3] or not has_weapon(weapon_slot) or weapon_slot != current_weapon:
		return
	# The owner already spent these cells when firing. Mirror the cost on the host.
	if multiplayer.is_server() and not is_multiplayer_authority():
		var cost := 2 if weapon_slot == 3 else 1
		if ammo < cost:
			return
		ammo -= cost
	var bolt := BlasterBolt.new()
	bolt.visible = not _force.concealed_from_viewer()
	get_tree().current_scene.add_child(bolt)
	var wname := "E-11 Rifle" if weapon_slot == 3 else "Bryar Pistol"
	bolt.setup(origin, dir, speed, col, dmg, get_rid(), get_multiplayer_authority(), wname)

	_flash(weapon_slot)
	if not is_multiplayer_authority():
		_arena_audio.play("weapon", "rifle_fire.wav" if weapon_slot == 3 else "bryar_fire.wav", -3.0)
	else:
		if weapon_slot == 3:
			var rifle := "trprsht2.wav" if JKAudio.load_wav("trprsht2.wav") and randi() % 2 == 1 else "rifle_fire.wav"
			if JKAudio.load_wav(rifle):
				_play_sfx(rifle, -3.5, randf_range(0.97, 1.03))
			else:
				_play_sfx("bryar_fire.wav", -3.0, randf_range(0.76, 0.84))
		else:
			_play_sfx("bryar_fire.wav", -3.5, randf_range(0.95, 1.06))


func _flash(weapon_slot: int) -> void:
	var show_body := is_third_person or not is_multiplayer_authority()
	var dict: Dictionary = _tp_blasters.get(weapon_slot, {}) if show_body else _fp_blasters.get(weapon_slot, {})
	if dict.has("flash"):
		(dict["flash"] as Node3D).visible = true
	if dict.has("light"):
		(dict["light"] as Node3D).visible = true
	_flash_timer = 0.055


func _set_all_muzzle_flashes(vis: bool) -> void:
	for d in _fp_blasters.values():
		if d.has("flash"):
			(d["flash"] as Node3D).visible = vis
		if d.has("light"):
			(d["light"] as Node3D).visible = vis
	for d in _tp_blasters.values():
		if d.has("flash"):
			(d["flash"] as Node3D).visible = vis
		if d.has("light"):
			(d["light"] as Node3D).visible = vis


func take_damage(amount: float, attacker_id: int = 0, weapon_name: String = "Blaster") -> void:
	# Server-authoritative health & shields so multiplayer hits never double-count!
	if not multiplayer.is_server() or is_dead or amount <= 0.0:
		return

	if _force != null:
		if weapon_name in ["Bryar Pistol", "E-11 Rifle", "Blaster", "Crossbow"] and _force.deflects_blaster():
			return
		amount = _force.filter_incoming_damage(amount, weapon_name, attacker_id)
		if amount <= 0.0:
			return

		_force.interrupt_grip()

	var old_hp := health
	var old_sh := shields
	var rem := amount
	if shields > 0.0:
		var absorb := minf(shields, rem * 0.75)
		shields = maxf(0.0, shields - absorb)
		rem -= absorb
	health = maxf(0.0, health - rem)
	var actual_dmg := (old_hp - health) + (old_sh - shields)

	var victim_id := get_multiplayer_authority()
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("record_damage"):
		main_node.call("record_damage", attacker_id, victim_id, actual_dmg)

	var attacker_name := ""
	if attacker_id > 0 and attacker_id != victim_id:
		for node in get_tree().get_nodes_in_group("players"):
			if node.get_multiplayer_authority() == attacker_id:
				attacker_name = String(node.get("player_name"))
				if node.has_method("_rpc_hitmarker"):
					var contact := ""
					if weapon_name == "Lightsaber":
						contact = "clash" if current_weapon == 1 and saber_active else "body"
					node.call("_trigger_hitmarker_for_owner", health <= 0.0, contact)
				break

	if health <= 0.0:
		for arena in get_tree().get_nodes_in_group("oasis_interactions"):
			if arena.multiplayer == multiplayer:
				arena.drop_pack(self)
				break
		is_dead = true
		_respawn_timer = 3.0
		if main_node != null and main_node.has_method("record_kill"):
			main_node.call("record_kill", attacker_id, victim_id, weapon_name)
		_rpc_on_killed.rpc(attacker_name, weapon_name)
	else:
		var pain := "impact"
		if weapon_name.begins_with("Force") or weapon_name == "Deadly Sight":
			pain = "magic"
		elif weapon_name in ["Bryar Pistol", "E-11 Rifle", "Blaster", "Lightsaber", "Crossbow"]:
			pain = "energy"
		elif weapon_name.contains("Detonator"):
			pain = "fire"
		_rpc_sync_vitals.rpc(health, shields, true, old_sh > shields, pain if old_hp > health else "")


func _trigger_hitmarker_for_owner(is_kill: bool, contact := "") -> void:
	var owner_id := get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		_rpc_hitmarker(is_kill, contact)
	elif owner_id > 0:
		_rpc_hitmarker.rpc_id(owner_id, is_kill, contact)


@rpc("any_peer", "call_local", "reliable")
func _rpc_hitmarker(is_kill: bool, contact := "") -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	_hitmarker_timer = 0.28 if is_kill else 0.16
	_hitmarker_kill = is_kill
	if is_multiplayer_authority():
		if contact != "":
			_check_wall = false
			_blade_contact("ltsaberhit%02d.wav" % randi_range(1, 2) if contact == "clash" else "ltsaberbodyhit01.wav")
			if _contact_player.playing:
				return
		_play_sfx("td_beep.wav", -6.0 if is_kill else -10.0, 1.55 if is_kill else 1.20)


@rpc("any_peer", "call_local", "reliable")
func _rpc_sync_vitals(p_health: float, p_shields: float, flash: bool, shielded := false, pain := "") -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	health = p_health
	shields = p_shields
	if flash:
		_arena_audio.hurt(shielded, pain)
	if flash and is_multiplayer_authority():
		_damage_flash = clampf(_damage_flash + 0.65, 0.0, 1.0)
		add_camera_shake(0.22)


@rpc("any_peer", "call_local", "reliable")
func _rpc_on_killed(attacker_name: String, weapon_name: String) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	_bow.reset()
	_attack_timer = 0
	_fire_cooldown = 0
	_arena_audio.death()
	_saber_hum_player.stop()
	_underwater_player.stop()
	_step_player.stop()
	health = 0.0
	shields = 0.0
	is_dead = true
	if _force != null:
		_force.reset_life()
	_respawn_timer = 3.0
	is_ads = false
	_grenade_charging = false
	_grenade_charge = 0.0
	_grenade_cook_time = 0.0
	_damage_flash = 1.0
	if attacker_name.is_empty():
		_killed_by_text = "SELF-ELIMINATED (%s)" % weapon_name.to_upper()
	else:
		_killed_by_text = "ELIMINATED BY %s [%s]" % [attacker_name.to_upper(), weapon_name.to_upper()]
	if _char_rig != null:
		_char_rig.visible = false
	if saber_pivot != null:
		saber_pivot.visible = false
	for d in _fp_blasters.values():
		(d["root"] as Node3D).visible = false
	if _fp_detonator != null:
		_fp_detonator.visible = false


@rpc("any_peer", "call_local", "reliable")
func _rpc_respawn(spawn_pos: Vector3, spawn_rot: Vector3) -> void:
	if multiplayer.get_remote_sender_id() > 1:
		return
	is_dead = false
	_respawn_timer = 0.0
	_killed_by_text = ""
	health = 100.0
	shields = 100.0
	force_mana = max_mana
	missing_weapons = 0
	ammo = 150
	power_cells = START_POWER
	rail_charges = 3
	sequencers = 3
	_pickup_time = 0
	bacta = 0
	grenades = 5
	velocity = Vector3.ZERO
	_hip_bloom = 0.0
	_damage_flash = 0.0
	# Keep area membership when respawning within the same broad-phase box.
	_water_surface_y = -9999.0
	is_in_water = false
	is_submerged = false
	global_position = spawn_pos
	global_rotation = spawn_rot
	_arena_audio.respawn()
	if _force != null:
		_force.reset_life()
	_apply_camera_mode()
	_apply_saber_state(false)


func _apply_camera_mode() -> void:
	var show_body := (is_third_person or not is_multiplayer_authority()) and not is_dead
	if is_multiplayer_authority():
		spring_arm.spring_length = 2.9 if is_third_person else 0.0
		spring_arm.position = Vector3(0.32, 0.22, 0.0) if is_third_person else Vector3.ZERO

	# Hide local character model in 1st person so it never clips inside the camera (OpenGL Compatibility safe)
	if _char_rig != null:
		_char_rig.visible = show_body

	if body_mesh != null and _char_rig == null:
		body_mesh.visible = show_body

	# Show only the active weapon in 1st-person or 3rd-person
	if saber_pivot != null:
		saber_pivot.visible = (current_weapon == 1) and not show_body and not is_dead
	if _tp_saber_root != null:
		_tp_saber_root.visible = (current_weapon == 1) and show_body
	for slot in [2, 3, 4, 5, 8, 9, 10]:
		if _fp_blasters.has(slot):
			(_fp_blasters[slot]["root"] as Node3D).visible = (current_weapon == slot) and not show_body and not is_dead
		if _tp_blasters.has(slot):
			(_tp_blasters[slot]["root"] as Node3D).visible = (current_weapon == slot) and show_body
	_apply_saber_state(false)


func _apply_saber_state(play_sound: bool = true) -> void:
	var show_body := is_third_person or not is_multiplayer_authority()
	var holding_saber := (current_weapon == 1) and not is_dead
	if saber_blade != null:
		saber_blade.visible = false
	if saber_light != null:
		saber_light.visible = false
	var blade_vis := holding_saber and (_blade_extend > 0.01 or saber_active)
	if _fp_blade_pivot != null:
		_fp_blade_pivot.visible = blade_vis and not show_body
	if _fp_light != null:
		_fp_light.visible = blade_vis and not show_body
	if _tp_blade_pivot != null:
		_tp_blade_pivot.visible = blade_vis and show_body
	if _tp_light != null:
		_tp_light.visible = blade_vis and show_body
	if not is_multiplayer_authority() and play_sound and holding_saber:
		_arena_audio.play("weapon", "saber_on.wav" if saber_active else "saber_off.wav")
	if is_multiplayer_authority():
		if play_sound and holding_saber:
			_play_sfx("saber_on.wav" if saber_active else "saber_off.wav", -3.0, 1.0)
		if _saber_hum_player != null and _saber_hum_player.stream != null:
			if holding_saber and saber_active and not _saber_hum_player.playing:
				_saber_hum_player.play()
			elif (not holding_saber or not saber_active) and _saber_hum_player.playing:
				_saber_hum_player.stop()


@rpc("any_peer", "call_local", "reliable")
func _sync_saber(active: bool) -> void:
	saber_active = active
	_apply_saber_state(true)


@rpc("authority", "call_local", "reliable")
func _sync_saber_swing(combo: int) -> void:
	if is_dead or current_weapon != 1 or not saber_active or combo not in [0, 1, 2]:
		return
	if not is_multiplayer_authority() and _attack_timer > 0.06:
		return
	var heavy := combo == 2
	_swing_combo = combo
	_attack_timer = 0.9 if heavy else 0.55
	var slash_anim := "Right_Hand_Sword_Slash" if combo != 1 else "Thrust_Slash"
	_play_anim(slash_anim, 1.0 if heavy else 1.65, 0.08, true)
	if not is_multiplayer_authority():
		_arena_audio.play("weapon", "ltsaberswing%02d.wav" % randi_range(1,8), -5.0, "saber_swing.wav")
	else:
		_check_wall = true
		_last_swing = (_last_swing + randi_range(1, 7)) % 8
		var slash := "ltsaberswing%02d.wav" % (_last_swing + 1)
		_play_sfx(slash if JKAudio.load_wav(slash) else "saber_swing.wav", -3.5, randf_range(0.97, 1.03))

	# Server-authoritative Lightsaber melee hit check!
	if multiplayer.is_server() and not is_dead and saber_active:
		var attacker_id := get_multiplayer_authority()
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.001:
			fwd = fwd.normalized()
		for node in get_tree().get_nodes_in_group("players"):
			if node == self or not (node is Node3D):
				continue
			var target_pos := (node as Node3D).global_position
			var to_target := target_pos - global_position
			var dist := to_target.length()
			if dist <= 2.85:
				var flat_dir := Vector3(to_target.x, 0.0, to_target.z).normalized()
				if flat_dir.dot(fwd) > (0.0 if heavy else 0.25) or dist < 1.15:
					if node.has_method("take_damage"):
						node.call("take_damage", 90.0 if heavy else 55.0, attacker_id, "Lightsaber")


@rpc("any_peer", "call_local", "unreliable")
func _sync_anim(anim_name: String, speed: float) -> void:
	if not is_multiplayer_authority() and not is_dead and anim_name != _current_anim:
		if anim_name == "Jump_Run":
			_arena_audio.play("feet", MovementAudio.JUMPS[_ground_sound()])
		elif _current_anim == "Jump_Run" and not anim_name.begins_with("Swim"):
			_arena_audio.play("feet", MovementAudio.LANDINGS[_ground_sound()])
	_play_anim(anim_name, speed, 0.16, false)


func _update_hud(speed_boost: bool) -> void:
	if jk_hud and jk_hud.has_method("update_stats"):
		var weapon_label: String = ["", "LIGHTSABER", "BRYAR PISTOL", "E-11 RIFLE", "CROSSBOW", "RAIL DETONATOR", "", "", "CONCUSSION RIFLE", "SEQUENCER", "IMPERIAL REPEATER"][current_weapon]
		if current_weapon == 4 and _bow.started >= 0:
			weapon_label += " x%d" % _bow.count()
		var scope_alpha := clampf((_ads_blend - 0.65) / 0.35, 0.0, 1.0) if (current_weapon == 3 and not is_third_person) else 0.0
		var xhair_spread := 0.0
		if current_weapon > 1 and not is_ads:
			xhair_spread = clampf(_get_hip_spread(current_weapon == 3) / 0.085, 0.12, 1.35)
		var f_info: Dictionary = _force.get_hud_summary() if _force != null else {}
		f_info["rush"] = _speed_view if not is_ads and not is_dead else 0.0
		f_info["weapon"] = current_weapon
		f_info["missing"] = missing_weapons
		f_info["counts"] = [-1, ammo, ammo, power_cells, rail_charges, grenades, bacta, power_cells, sequencers, power_cells]
		if bacta > 0 and not is_dead:
			f_info["bacta"] = "[%s] BACTA x%d" % [UserSettings.binding_label("use_bacta"), bacta]
		var placement := _arsenal.notice()
		if not placement.is_empty() and not is_dead:
			f_info.active_tags.append(placement)
		if _pickup_time > 0:
			_pickup_time -= get_physics_process_delta_time()
			f_info.active_tags.append(_pickup_label)
		jk_hud.update_stats(
			health, shields, force_mana, max_mana,
			current_weapon == 1 and saber_active, speed_boost, is_third_person,
			"", is_in_water, is_submerged, ammo if current_weapon == 1 else f_info.counts[current_weapon - 1], weapon_label, grenades, is_ads, scope_alpha,
			_grenade_charging, _grenade_charge, _grenade_impact_mode,
			xhair_spread, _damage_flash, _hitmarker_timer > 0.0, _hitmarker_kill,
			is_dead, _respawn_timer, _killed_by_text, f_info
		)
