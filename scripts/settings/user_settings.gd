extends RefCounted
class_name JKUserSettings

const FILE := "user://settings.json"

# Ordered list of rebindable actions shown in the Settings screen.
# Each entry: {id, label, group, type ("key"|"mouse"), code}
const BIND_DEFS: Array[Dictionary] = [
	# Movement
	{"id": "move_forward", "label": "Move Forward", "group": "Movement", "type": "key", "code": KEY_W},
	{"id": "move_back", "label": "Move Backward", "group": "Movement", "type": "key", "code": KEY_S},
	{"id": "move_left", "label": "Strafe Left", "group": "Movement", "type": "key", "code": KEY_A},
	{"id": "move_right", "label": "Strafe Right", "group": "Movement", "type": "key", "code": KEY_D},
	{"id": "jump", "label": "Jump / Swim Up", "group": "Movement", "type": "key", "code": KEY_SPACE},
	{"id": "run", "label": "Run (hold)", "group": "Movement", "type": "key", "code": KEY_SHIFT},
	{"id": "use_grid", "label": "Toggle Ramp Grid", "group": "Combat", "type": "key", "code": KEY_E},
	# Combat & Weapons
	{"id": "primary_attack", "label": "Primary Attack / Fire", "group": "Combat", "type": "mouse", "code": MOUSE_BUTTON_LEFT},
	{"id": "secondary_attack", "label": "Secondary Fire", "group": "Combat", "type": "mouse", "code": MOUSE_BUTTON_MIDDLE},
	{"id": "aim_ads", "label": "Aim Down Sights (ADS)", "group": "Combat", "type": "mouse", "code": MOUSE_BUTTON_RIGHT},
	{"id": "use_bacta", "label": "Use Bacta Tank", "group": "Combat", "type": "key", "code": KEY_B},
	{"id": "throw_detonator", "label": "Thermal Detonator (Hold)", "group": "Combat", "type": "key", "code": KEY_G},
	{"id": "weapon_saber", "label": "Slot 1 — Lightsaber", "group": "Combat", "type": "key", "code": KEY_1},
	{"id": "weapon_pistol", "label": "Slot 2 — Bryar Pistol", "group": "Combat", "type": "key", "code": KEY_2},
	{"id": "weapon_rifle", "label": "Slot 3 — E-11 Rifle", "group": "Combat", "type": "key", "code": KEY_3},
	{"id": "weapon_crossbow", "label": "Slot 4 — Crossbow", "group": "Combat", "type": "key", "code": KEY_4},
	{"id": "weapon_rail", "label": "Slot 5 — Rail Detonator", "group": "Combat", "type": "key", "code": KEY_5},
	{"id": "slot_thermal", "label": "Slot 6 — Thermal (hold)", "group": "Combat", "type": "key", "code": KEY_6},
	{"id": "slot_bacta", "label": "Slot 7 — Bacta", "group": "Combat", "type": "key", "code": KEY_7},
	{"id": "weapon_sequencer", "label": "Slot 9 — Sequencer", "group": "Combat", "type": "key", "code": KEY_9},
	{"id": "weapon_repeater", "label": "Slot 0 — Imperial Repeater", "group": "Combat", "type": "key", "code": KEY_0},
	{"id": "weapon_concussion", "label": "Slot 8 — Concussion Rifle", "group": "Combat", "type": "key", "code": KEY_8},
	{"id": "toggle_saber", "label": "Ignite / Retract Saber", "group": "Combat", "type": "key", "code": KEY_Q},
	{"id": "toggle_camera", "label": "Toggle 1st / 3rd Person", "group": "Combat", "type": "key", "code": KEY_V},
	{"id": "scoreboard", "label": "Scoreboard (Hold)", "group": "Combat", "type": "key", "code": KEY_TAB},
	# Force Powers
	{"id": "force_cast", "label": "Cast Equipped Force Power", "group": "Force", "type": "key", "code": KEY_F},
	{"id": "force_prev", "label": "Previous Force Power", "group": "Force", "type": "key", "code": KEY_Z},
	{"id": "force_next", "label": "Next Force Power", "group": "Force", "type": "key", "code": KEY_X},
	{"id": "force_jump_key", "label": "Direct: Jump", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_1},
	{"id": "force_speed_key", "label": "Direct: Speed", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_2},
	{"id": "force_seeing_key", "label": "Direct: Seeing", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_3},
	{"id": "force_pull_key", "label": "Direct: Pull", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_4},
	{"id": "force_healing_key", "label": "Direct: Healing", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_5},
	{"id": "force_persuasion_key", "label": "Direct: Persuasion", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_6},
	{"id": "force_blinding_key", "label": "Direct: Blinding", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_7},
	{"id": "force_absorb_key", "label": "Direct: Absorb", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_8},
	{"id": "force_protection_key", "label": "Direct: Protection", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_9},
	{"id": "force_throw_key", "label": "Direct: Throw", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_5},
	{"id": "force_grip_key", "label": "Direct: Grip", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_6},
	{"id": "force_lightning_key", "label": "Direct: Lightning", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_7},
	{"id": "force_destruction_key", "label": "Direct: Destruction", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_8},
	{"id": "force_deadly_sight_key", "label": "Direct: Deadly Sight", "group": "Force", "type": "key", "code": KEY_MASK_ALT | KEY_9},
]

const RENDER_SCALES := [100, 85, 70]
const QUALITY_PRESETS: PackedStringArray = ["laptop", "balanced", "ultra"]
const QUALITY_LABELS: Dictionary = {
	"laptop": "Laptop",
	"balanced": "Balanced",
	"ultra": "Ultra",
}
static var render_percent := 100
static var graphics_quality: String = ""
static var reduced_flashes := false
static var mouse_sensitivity_mult: float = 1.0
const DEFAULT_VOLUMES := {"Master": 1.0, "Music": 0.35, "SFX": 1.0}
static var volumes := DEFAULT_VOLUMES.duplicate()
static var binding_revision := 0
static var bindings: Dictionary = {} # action_id -> {"type": "key"|"mouse", "code": int}
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	reset_defaults(false)
	load_from_disk()
	apply_all()


static func reset_defaults(save_after: bool = true) -> void:
	render_percent = 100
	graphics_quality = _detect_default_quality()
	reduced_flashes = false
	mouse_sensitivity_mult = 1.0
	volumes = DEFAULT_VOLUMES.duplicate()
	bindings.clear()
	for def in BIND_DEFS:
		bindings[String(def["id"])] = {"type": String(def["type"]), "code": int(def["code"])}
	apply_all()
	if save_after:
		save_to_disk()


const Profiles := preload("res://scripts/player/character_profiles.gd")
const LEGACY := {"force_jump_key": KEY_F5, "force_speed_key": KEY_F6, "force_seeing_key": KEY_F7, "force_pull_key": KEY_F8}


static func is_force_chord(code: Key) -> bool:
	# Even an unlearned slot must not fall through to weapon selection.
	if code >= KEY_0 and code <= KEY_9:
		return true
	for action: String in bindings:
		if action.begins_with("force_") and bindings[action].code == (KEY_MASK_ALT | code):
			return true
	return false


static func conflict(action: String, kind: String, code: int) -> String:
	if kind == "key" and code in [KEY_F11, KEY_MASK_ALT | KEY_ENTER]:
		return "Fullscreen"
	if kind == "key" and code in [KEY_MASK_ALT | KEY_TAB, KEY_MASK_ALT | KEY_F4]:
		return "system shortcut"
	if kind == "key" and code == KEY_ALT:
		return "Force shortcuts"
	if kind == "key" and code == KEY_F1 and action != "toggle_camera":
		return "Toggle Camera"
	for def in BIND_DEFS:
		var other := String(def.id)
		var binding: Dictionary = bindings.get(other, {})
		if other == action or binding.get("type") != kind or binding.get("code") != code:
			continue
		# Opposite alignments never share a loadout.
		var first: Dictionary = Profiles.POWERS.get(action.trim_prefix("force_").trim_suffix("_key"), {})
		var second: Dictionary = Profiles.POWERS.get(other.trim_prefix("force_").trim_suffix("_key"), {})
		if first.get("side") in ["light", "dark"] and second.get("side") in ["light", "dark"] and first.side != second.side:
			continue
		return def.label
	return ""


static func set_binding(action_id: String, ev_type: String, code: int) -> void:
	bindings[action_id] = {"type": ev_type, "code": code}
	apply_action(action_id)
	save_to_disk()


static func set_sensitivity(mult: float) -> void:
	mouse_sensitivity_mult = clampf(mult, 0.25, 3.0)
	save_to_disk()


static func set_volume(channel: String, vol: float) -> void:
	volumes[channel] = clampf(vol, 0.0, 1.0)
	apply_audio()
	save_to_disk()


static func apply_all() -> void:
	for def in BIND_DEFS:
		apply_action(String(def["id"]))
	apply_audio()
	apply_graphics()


static func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


static func _detect_default_quality() -> String:
	if not is_forward_plus():
		return "laptop"
	var adapter: String = RenderingServer.get_video_adapter_name().to_lower()
	if adapter.is_empty():
		return "balanced"
	for integrated: String in ["intel", "uhd", "iris", "hd graphics", "vega", "llvmpipe", "swiftshader", "microsoft basic"]:
		if adapter.contains(integrated) and not adapter.contains("arc"):
			return "laptop"
	for dedicated: String in ["nvidia", "rtx", "gtx", "geforce", "radeon rx", "arc"]:
		if adapter.contains(dedicated):
			return "ultra"
	return "balanced"


static func effective_quality() -> String:
	if graphics_quality.is_empty() or not (graphics_quality in QUALITY_PRESETS):
		graphics_quality = _detect_default_quality()
	if not is_forward_plus():
		return "laptop"
	return graphics_quality


static func quality_label() -> String:
	var q: String = effective_quality()
	return String(QUALITY_LABELS.get(q, "Balanced"))


static func set_graphics_quality(preset: String) -> void:
	if preset in QUALITY_PRESETS:
		graphics_quality = preset
		apply_graphics()
		save_to_disk()


static func apply_graphics() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var vp: Window = tree.root
	vp.scaling_3d_scale = render_percent / 100.0
	var q: String = effective_quality()
	if is_forward_plus() and q == "ultra":
		vp.msaa_3d = Viewport.MSAA_4X
		vp.use_taa = true
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	elif is_forward_plus() and q == "balanced":
		vp.msaa_3d = Viewport.MSAA_2X
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	else:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	tree.call_group("graphics_listeners", "apply_graphics_quality")


static func apply_environment(env: Environment, sun: DirectionalLight3D = null, bounce: DirectionalLight3D = null) -> void:
	if env == null:
		return
	var q: String = effective_quality()
	var fp: bool = is_forward_plus()

	if fp and q == "ultra":
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		# Real sky-radiance ambient + strong SDFGI canyon bounce (kills flat 2005 shadows!)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.85
		env.ambient_light_energy = 0.48
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

		# Disable legacy distance fog so distant sky warships stay razor-sharp (volumetric fog handles canyon depth)
		env.fog_enabled = false

		# Real-time canyon bounce lighting (SDFGI)
		env.sdfgi_enabled = true
		env.sdfgi_use_occlusion = true
		env.sdfgi_bounce_feedback = 0.62
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.4
		env.sdfgi_energy = 1.15
		env.sdfgi_normal_bias = 1.1
		env.sdfgi_probe_bias = 1.1
		env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT

		# Contact shadows (SSAO) & indirect color bounce (SSIL)
		env.ssao_enabled = true
		env.ssao_radius = 1.25
		env.ssao_intensity = 1.75
		env.ssao_power = 1.6
		env.ssao_detail = 0.6
		env.ssil_enabled = true
		env.ssil_radius = 5.0
		env.ssil_intensity = 0.95

		# Screen-space reflections on water, armor, and saber hilts
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 1.8
		env.ssr_depth_tolerance = 0.2

		# Subtle sunlit desert canyon air (0 sky_affect so sky & distant warships stay crystal clear!)
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0020
		env.volumetric_fog_albedo = Color(0.98, 0.86, 0.68)
		env.volumetric_fog_emission = Color(0.14, 0.10, 0.07)
		env.volumetric_fog_emission_energy = 0.10
		env.volumetric_fog_anisotropy = 0.68
		env.volumetric_fog_length = 85.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_sky_affect = 0.0

		# Soft multi-level HDR bloom for sabers, blasters, and sun glare
		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.18
		env.glow_hdr_scale = 2.0
		env.glow_intensity = 0.52
		env.glow_strength = 1.0
		env.glow_bloom = 0.07
		env.set_glow_level(0, 0.0)
		env.set_glow_level(1, 0.50)
		env.set_glow_level(2, 0.90)
		env.set_glow_level(3, 0.65)
		env.set_glow_level(4, 0.35)
		env.set_glow_level(5, 0.15)
		env.set_glow_level(6, 0.0)

		# Subtle cinematic contrast & desert warmth
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.07
		env.adjustment_saturation = 1.08

		if sun != null:
			sun.light_energy = 2.05
			sun.light_color = Color(1.0, 0.87, 0.68)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_split_1 = 0.08
			sun.directional_shadow_split_2 = 0.22
			sun.directional_shadow_split_3 = 0.50
			sun.directional_shadow_max_distance = 135.0
			sun.directional_shadow_blend_splits = true
			sun.light_volumetric_fog_energy = 2.2
			sun.shadow_blur = 1.35
		if bounce != null:
			bounce.light_energy = 0.08

	elif fp and q == "balanced":
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.80
		env.ambient_light_energy = 0.55
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.fog_enabled = false

		env.sdfgi_enabled = false
		env.ssao_enabled = true
		env.ssao_radius = 1.1
		env.ssao_intensity = 1.35
		env.ssao_power = 1.5
		env.ssao_detail = 0.45
		env.ssil_enabled = false
		env.ssr_enabled = false

		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.0014
		env.volumetric_fog_albedo = Color(0.98, 0.86, 0.68)
		env.volumetric_fog_emission = Color(0.12, 0.09, 0.06)
		env.volumetric_fog_emission_energy = 0.08
		env.volumetric_fog_anisotropy = 0.62
		env.volumetric_fog_length = 72.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_sky_affect = 0.0

		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.28
		env.glow_hdr_scale = 2.0
		env.glow_intensity = 0.40
		env.glow_strength = 0.90
		env.glow_bloom = 0.05

		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 1.05

		if sun != null:
			sun.light_energy = 1.75
			sun.light_color = Color(1.0, 0.86, 0.66)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_split_1 = 0.10
			sun.directional_shadow_split_2 = 0.25
			sun.directional_shadow_split_3 = 0.55
			sun.directional_shadow_max_distance = 110.0
			sun.directional_shadow_blend_splits = true
			sun.light_volumetric_fog_energy = 1.6
			sun.shadow_blur = 1.15
		if bounce != null:
			bounce.light_energy = 0.22

	else:
		# Laptop / Compatibility mode: fast, crisp, zero heavy post-passes
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_energy = 0.42
		env.fog_enabled = false
		env.sdfgi_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.adjustment_enabled = false

		env.glow_enabled = true
		env.glow_hdr_threshold = 1.45
		env.glow_intensity = 0.25
		env.glow_bloom = 0.02

		if sun != null:
			sun.light_energy = 0.94
			sun.light_color = Color(1.0, 0.83, 0.63)
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 85.0
			sun.directional_shadow_blend_splits = true
			sun.light_volumetric_fog_energy = 0.0
			sun.shadow_blur = 1.0
		if bounce != null:
			bounce.light_energy = 0.24


static func apply_audio() -> void:
	for channel: String in volumes:
		var bus := AudioServer.get_bus_index(channel)
		if bus < 0:
			continue
		var volume: float = volumes[channel]
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, volume)))


static func apply_action(action_id: String) -> void:
	binding_revision += 1
	if not InputMap.has_action(action_id):
		InputMap.add_action(action_id)
	InputMap.action_erase_events(action_id)
	var b: Dictionary = bindings.get(action_id, {})
	if b.is_empty() or b.code == 0:
		return
	var ev := _make_event(String(b["type"]), int(b["code"]))
	if ev != null:
		InputMap.action_add_event(action_id, ev)
	# Keep F1 as secondary camera toggle convenience if toggle_camera isn't already F1
	if action_id == "toggle_camera" and not (String(b["type"]) == "key" and int(b["code"]) == KEY_F1):
		var f1 := InputEventKey.new()
		f1.physical_keycode = KEY_F1
		f1.keycode = KEY_F1
		InputMap.action_add_event(action_id, f1)


static func _make_event(ev_type: String, code: int) -> InputEvent:
	if ev_type == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = code as MouseButton
		return mb
	var k := InputEventKey.new()
	k.alt_pressed = (code & KEY_MASK_ALT) != 0
	k.keycode = (code & KEY_CODE_MASK) as Key
	k.physical_keycode = k.keycode
	return k


static func binding_label(action_id: String) -> String:
	var b: Dictionary = bindings.get(action_id, {})
	if b.is_empty() or b.code == 0:
		return "Unbound"
	if String(b["type"]) == "mouse":
		match int(b["code"]):
			MOUSE_BUTTON_LEFT: return "Left Click"
			MOUSE_BUTTON_RIGHT: return "Right Click"
			MOUSE_BUTTON_MIDDLE: return "Middle Click"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
			_: return "Mouse %d" % int(b["code"])
	return OS.get_keycode_string(int(b["code"]) as Key)


static func save_to_disk(path: String = FILE) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"render_percent": render_percent,
		"graphics_quality": graphics_quality,
		"reduced_flashes": reduced_flashes,
		"mouse_sensitivity_mult": mouse_sensitivity_mult,
		"master_volume": volumes.Master,
		"music_volume": volumes.Music,
		"sfx_volume": volumes.SFX,
		"bindings": bindings,
		"action_bars": true,
	}))
	f.flush()


static func load_from_disk(path: String = FILE) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var scale = parsed.get("render_percent", 100)
	render_percent = 100
	if scale is float or scale is int:
		for percent in RENDER_SCALES:
			if scale == percent:
				render_percent = percent
	var saved_q: String = String(parsed.get("graphics_quality", ""))
	if saved_q in QUALITY_PRESETS:
		graphics_quality = saved_q
	else:
		graphics_quality = _detect_default_quality()
	reduced_flashes = parsed.get("reduced_flashes", false) == true
	if parsed.has("mouse_sensitivity_mult"):
		mouse_sensitivity_mult = clampf(float(parsed["mouse_sensitivity_mult"]), 0.25, 3.0)
	for channel: String in DEFAULT_VOLUMES:
		var key := channel.to_lower() + "_volume"
		volumes[channel] = clampf(float(parsed.get(key, DEFAULT_VOLUMES[channel])), 0.0, 1.0)
	var raw_binds = parsed.get("bindings", {})
	if raw_binds is Dictionary:
		# Preserve custom bindings from the old combined sprint action.
		if not raw_binds.has("run") and raw_binds.has("force_speed"):
			raw_binds["run"] = raw_binds["force_speed"]
		for def in BIND_DEFS:
			var aid := String(def["id"])
			if raw_binds.has(aid) and raw_binds[aid] is Dictionary:
				var rb: Dictionary = raw_binds[aid]
				var t := String(rb.get("type", ""))
				var c := int(rb.get("code", 0))
				if not parsed.has("action_bars") and t == "key" and LEGACY.get(aid) == c:
					continue
				if (t == "key" or t == "mouse") and c > 0:
					bindings[aid] = {"type": t, "code": c}
		# A pre-existing custom bind takes priority over a new utility alias.
		for alias in ["slot_thermal", "slot_bacta", "weapon_sequencer", "weapon_repeater"]:
			if not conflict(alias, "key", bindings[alias].code).is_empty() and bindings[alias].type == "key":
				bindings[alias].code = 0
