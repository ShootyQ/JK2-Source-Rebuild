extends CanvasLayer

const Settings := preload("res://scripts/settings/user_settings.gd")
const NeutralFX := preload("res://scripts/player/neutral_fx.gd")
var _vision: ColorRect
const Bars := preload("res://scripts/ui/action_bars.gd")
var bars := Bars.new()
var _binding_revision := -1

# Modernized homage to the iconic OG JK: DF2 circular dual-dial HUD
# blended with the sleek glowing cyan sci-fi aesthetic from ART_DIRECTION.md.

var health: float = 100.0
var max_health: float = 100.0
var shields: float = 100.0
var max_shields: float = 100.0
var mana: float = 100.0
var max_mana: float = 100.0
var ammo: int = 150
var grenades: int = 5
var is_ads: bool = false
var scope_alpha: float = 0.0
var grenade_charging: bool = false
var grenade_charge: float = 0.0
var grenade_impact_mode: bool = false
var crosshair_spread: float = 0.0
var damage_flash: float = 0.0
var hitmarker_active: bool = false
var hitmarker_kill: bool = false
var is_dead: bool = false
var respawn_timer: float = 0.0
var killed_by_text: String = ""
var force_info: Dictionary = {}
var weapon_label: String = "LIGHTSABER"
var saber_active: bool = true
var force_speed_active: bool = false
var is_third_person: bool = false
var is_in_water: bool = false
var is_submerged: bool = false
var map_title: String = "CANYON OASIS — INDUSTRIAL CHASM"

@onready var draw_layer: Control = $DrawLayer


func _ready() -> void:
	_vision = NeutralFX.overlay(self)
	_vision.hide()
	draw_layer.draw.connect(_on_draw_hud)
	get_viewport().size_changed.connect(func(): draw_layer.queue_redraw())


func update_stats(
	p_health: float,
	p_shields: float,
	p_mana: float,
	p_max_mana: float,
	p_saber_active: bool,
	p_force_speed: bool,
	p_third_person: bool,
	p_map_title: String = "",
	p_in_water: bool = false,
	p_submerged: bool = false,
	p_ammo: int = 150,
	p_weapon_label: String = "LIGHTSABER",
	p_grenades: int = 5,
	p_is_ads: bool = false,
	p_scope_alpha: float = 0.0,
	p_grenade_charging: bool = false,
	p_grenade_charge: float = 0.0,
	p_grenade_impact: bool = false,
	p_xhair_spread: float = 0.0,
	p_damage_flash: float = 0.0,
	p_hitmarker: bool = false,
	p_hitmarker_kill: bool = false,
	p_is_dead: bool = false,
	p_respawn_timer: float = 0.0,
	p_killed_by: String = "",
	p_force_info: Dictionary = {}
) -> void:
	# Godot retains CanvasItem commands until invalidated. Reuse the dials,
	# labels and action bars while idle, except for camera/time based overlays.
	if (not p_grenade_charging and not p_force_info.get("seeing", false)
			and p_force_info.get("rush", 0.0) == 0.0 and p_force_info.get("aim", {}).is_empty()
			and _binding_revision == Settings.binding_revision
			and health == p_health and shields == p_shields and mana == p_mana and max_mana == p_max_mana
			and saber_active == p_saber_active and force_speed_active == p_force_speed
			and is_third_person == p_third_person and (p_map_title.is_empty() or map_title == p_map_title)
			and is_in_water == p_in_water and is_submerged == p_submerged
			and ammo == p_ammo and weapon_label == p_weapon_label and grenades == p_grenades
			and is_ads == p_is_ads and scope_alpha == p_scope_alpha and not grenade_charging
			and grenade_charge == p_grenade_charge and grenade_impact_mode == p_grenade_impact
			and crosshair_spread == p_xhair_spread and damage_flash == p_damage_flash
			and hitmarker_active == p_hitmarker and hitmarker_kill == p_hitmarker_kill
			and is_dead == p_is_dead and respawn_timer == p_respawn_timer
			and killed_by_text == p_killed_by and force_info == p_force_info):
		return
	_binding_revision = Settings.binding_revision
	health = p_health
	shields = p_shields
	mana = p_mana
	max_mana = p_max_mana
	saber_active = p_saber_active
	force_speed_active = p_force_speed
	is_third_person = p_third_person
	is_in_water = p_in_water
	is_submerged = p_submerged
	ammo = p_ammo
	weapon_label = p_weapon_label
	grenades = p_grenades
	is_ads = p_is_ads
	scope_alpha = p_scope_alpha
	grenade_charging = p_grenade_charging
	grenade_charge = p_grenade_charge
	grenade_impact_mode = p_grenade_impact
	crosshair_spread = p_xhair_spread
	damage_flash = p_damage_flash
	hitmarker_active = p_hitmarker
	hitmarker_kill = p_hitmarker_kill
	is_dead = p_is_dead
	respawn_timer = p_respawn_timer
	killed_by_text = p_killed_by
	force_info = p_force_info
	var launch := float(force_info.get("launch", 0.0))
	var seeing := bool(force_info.get("seeing", false))
	_vision.visible = not is_dead and (launch > 0.0 or seeing)
	if _vision.visible:
		_vision.material.set_shader_parameter("launch", launch)
		_vision.material.set_shader_parameter("seeing", 1.0 if seeing else 0.0)
	if not p_map_title.is_empty():
		map_title = p_map_title
	draw_layer.queue_redraw()


func _draw_inward(vp: Vector2, left: float, healing: bool) -> void:
	if left <= 0.0:
		return
	var brightness := 0.45 if Settings.reduced_flashes else 1.0
	for i in 32:
		var t := clampf((1.0 - left) * 1.4 - 0.4 * fmod(i * 0.618, 1.0), 0.0, 1.0)
		var ray := Vector2.from_angle(i * TAU / 32 + t * 0.28)
		var point := vp * (Vector2.ONE * 0.5 + ray * lerpf(0.66, 0.34, t))
		var color := Color("74ec92") if i % 3 else Color("ffd669")
		if not healing:
			color = Color("74ddff")
		color.a = sin(PI * t) * brightness * 0.72
		draw_layer.draw_line(point, point + ray.rotated(-0.4) * vp.y * 0.033, color, 2.0, true)


func _on_draw_hud() -> void:
	var vp := draw_layer.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var cyan := Color(0.20, 0.85, 1.0, 0.92)
	var cyan_dim := Color(0.14, 0.55, 0.78, 0.45)
	var bezel_bg := Color(0.05, 0.08, 0.12, 0.80)
	var bezel_rim := Color(0.32, 0.40, 0.48, 0.92)

	# =========================================================================
	# 0. UNDERWATER VEIL, FORCE OVERLAYS & DAMAGE HIT VIGNETTE
	# =========================================================================
	if is_submerged:
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.28, 0.38, 0.36))
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.14, 0.22, 0.45), false, 28.0)

	if not is_dead:
		NeutralFX.streaks(draw_layer, vp, float(force_info.get("rush", 0.0)))
		if force_info.get("seeing", false) and not force_info.get("blinded", 0.0):
			NeutralFX.markers(draw_layer, get_viewport().get_camera_3d(), force_info.get("markers", []))
		_draw_inward(vp, float(force_info.get("heal_flash", 0.0)), true)
		_draw_inward(vp, float(force_info.get("intake", 0.0)), false)
	if bool(force_info.get("gripped", false)):
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.45, 0.05, 0.48, 0.26), false, 40.0)
	var blind_a := float(force_info.get("blinded", 0.0))
	if blind_a > 0.01:
		var tint := Color("232936") if Settings.reduced_flashes else Color("fff6da")
		tint.a = 0.86 * blind_a
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), tint)

	if damage_flash > 0.01:
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.75, 0.06, 0.04, 0.22 * damage_flash))
		draw_layer.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.95, 0.10, 0.06, 0.55 * damage_flash), false, 36.0)

	# =========================================================================
	# 0b. IMPERIAL E-11 2X OPTICAL SCOPE OVERLAY (when scoped with E-11 Rifle!)
	# =========================================================================
	var c := vp * 0.5
	var charge := float(force_info.get("jump_charge", -1.0))
	if charge >= 0.0:
		draw_layer.draw_rect(Rect2(c + Vector2(-61, 39), Vector2(122, 6)), Color(0, 0, 0, 0.8))
		draw_layer.draw_rect(Rect2(c + Vector2(-60, 40), Vector2(120 * charge, 4)), Color.CYAN)
	if scope_alpha > 0.01:
		var sa := scope_alpha
		var sr := minf(vp.x, vp.y) * 0.41
		# Subtle tactical cyan-amber optic glass tint inside the lens
		draw_layer.draw_circle(c, sr, Color(0.06, 0.16, 0.20, 0.14 * sa))
		# Dark circular scope tube mask around the lens (drawn as thick outer ring + side panels)
		var outer_w := maxf(vp.x, vp.y) * 0.85
		draw_layer.draw_arc(c, sr + outer_w * 0.5, 0.0, TAU, 96, Color(0.01, 0.015, 0.02, 0.95 * sa), outer_w, true)
		# Crisp metallic scope tube bezel rings
		draw_layer.draw_arc(c, sr, 0.0, TAU, 96, Color(0.14, 0.18, 0.22, 0.98 * sa), 10.0, true)
		draw_layer.draw_arc(c, sr - 6.0, 0.0, TAU, 96, Color(0.28, 0.76, 0.94, 0.42 * sa), 1.8, true)
		# Subtle curved glass highlight at upper-left of lens
		draw_layer.draw_arc(c, sr - 14.0, deg_to_rad(205.0), deg_to_rad(265.0), 28, Color(0.82, 0.96, 1.0, 0.22 * sa), 3.0, true)

		# Imperial rangefinder hairlines + mil-dot ticks
		var line_col := Color(0.25, 0.82, 0.96, 0.62 * sa)
		var hot_col := Color(1.0, 0.26, 0.16, 0.95 * sa)
		draw_layer.draw_line(c + Vector2(-sr + 10.0, 0.0), c + Vector2(-14.0, 0.0), line_col, 1.4, true)
		draw_layer.draw_line(c + Vector2(14.0, 0.0), c + Vector2(sr - 10.0, 0.0), line_col, 1.4, true)
		draw_layer.draw_line(c + Vector2(0.0, -sr + 10.0), c + Vector2(0.0, -14.0), line_col, 1.4, true)
		draw_layer.draw_line(c + Vector2(0.0, 14.0), c + Vector2(0.0, sr - 10.0), line_col, 1.4, true)
		for step in [1, 2, 3]:
			var off := float(step) * (sr * 0.22)
			var tw := 7.0 if step == 1 else 5.0
			draw_layer.draw_line(c + Vector2(-off, -tw), c + Vector2(-off, tw), line_col, 1.2, true)
			draw_layer.draw_line(c + Vector2(off, -tw), c + Vector2(off, tw), line_col, 1.2, true)
			draw_layer.draw_line(c + Vector2(-tw, off), c + Vector2(tw, off), line_col, 1.2, true)
		# Imperial glowing red-orange center targeting bracket + pinpoint dot
		draw_layer.draw_arc(c, 12.0, deg_to_rad(20.0), deg_to_rad(70.0), 10, hot_col, 1.8, true)
		draw_layer.draw_arc(c, 12.0, deg_to_rad(110.0), deg_to_rad(160.0), 10, hot_col, 1.8, true)
		draw_layer.draw_arc(c, 12.0, deg_to_rad(200.0), deg_to_rad(250.0), 10, hot_col, 1.8, true)
		draw_layer.draw_arc(c, 12.0, deg_to_rad(290.0), deg_to_rad(340.0), 10, hot_col, 1.8, true)
		draw_layer.draw_circle(c, 2.4, hot_col)
		# 2.0X OPTIC badge inside lower lens
		var opt_txt := "E-11 OPTIC  //  2.0X"
		var ow := font.get_string_size(opt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_layer.draw_string(font, c + Vector2(-ow * 0.5, sr - 28.0), opt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.38, 0.90, 1.0, 0.85 * sa))

	# =========================================================================
	# 1. CENTER CROSSHAIR (dynamically expands with hip-fire bloom & tightens on ADS!)
	# =========================================================================
	if not is_dead and scope_alpha <= 0.1:
		if is_ads:
			draw_layer.draw_circle(c, 2.2, Color(1.0, 0.32, 0.22, 0.95))
		else:
			var gap := 6.0 + crosshair_spread * 26.0
			var tick := 8.0 + crosshair_spread * 4.0
			var xcol := Color(0.75, 0.95, 1.0, 0.78)
			draw_layer.draw_line(c + Vector2(-gap - tick, 0), c + Vector2(-gap, 0), xcol, 1.6, true)
			draw_layer.draw_line(c + Vector2(gap, 0), c + Vector2(gap + tick, 0), xcol, 1.6, true)
			draw_layer.draw_line(c + Vector2(0, -gap - tick), c + Vector2(0, -gap), xcol, 1.6, true)
			draw_layer.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + tick), xcol, 1.6, true)
			draw_layer.draw_circle(c, 1.5, cyan)

	if not is_dead and not force_info.get("aim", {}).is_empty():
		_draw_force_lock(force_info.aim, c, vp)

	# Crisp hitmarker X (white on hit, crimson on kill!)
	if hitmarker_active:
		var hm_col := Color(1.0, 0.20, 0.14, 0.98) if hitmarker_kill else Color(1.0, 0.98, 0.92, 0.95)
		var hm_in := 5.0
		var hm_out := 13.0 if hitmarker_kill else 10.5
		var hm_w := 2.4 if hitmarker_kill else 1.8
		draw_layer.draw_line(c + Vector2(-hm_out, -hm_out), c + Vector2(-hm_in, -hm_in), hm_col, hm_w, true)
		draw_layer.draw_line(c + Vector2(hm_out, -hm_out), c + Vector2(hm_in, -hm_in), hm_col, hm_w, true)
		draw_layer.draw_line(c + Vector2(-hm_out, hm_out), c + Vector2(-hm_in, hm_in), hm_col, hm_w, true)
		draw_layer.draw_line(c + Vector2(hm_out, hm_out), c + Vector2(hm_in, hm_in), hm_col, hm_w, true)

	# Death / Respawn countdown banner
	if is_dead:
		var ban_w := 440.0
		var ban_h := 74.0
		var ban_pos := Vector2(c.x - ban_w * 0.5, c.y - ban_h * 0.5)
		draw_layer.draw_rect(Rect2(ban_pos, Vector2(ban_w, ban_h)), Color(0.06, 0.02, 0.02, 0.86))
		draw_layer.draw_rect(Rect2(ban_pos, Vector2(ban_w, ban_h)), Color(0.95, 0.24, 0.14, 0.92), false, 2.0)
		var k_txt := killed_by_text if not killed_by_text.is_empty() else "ELIMINATED"
		var kw := font.get_string_size(k_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_layer.draw_string(font, Vector2(c.x - kw * 0.5, c.y - 6.0), k_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.34, 0.22, 1.0))
		var r_txt := "RESPAWNING IN %.1fs..." % maxf(0.0, respawn_timer)
		var rw := font.get_string_size(r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_layer.draw_string(font, Vector2(c.x - rw * 0.5, c.y + 20.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.96, 0.82, 0.48, 0.95))

	# Thermal Detonator OG throw-power charge bar (hold G to charge, RMB for Impact mode; over-cooking blows up!)
	if grenade_charging and not is_dead:
		var bw := 168.0
		var bh := 9.0
		var bx0 := c.x - bw * 0.5
		var by0 := c.y + 38.0
		var overcooking := grenade_charge > 0.99
		var fill_col := Color(1.0, 0.60, 0.12, 0.96) if grenade_impact_mode else Color(1.0, lerpf(0.62, 0.14, grenade_charge), 0.08, 0.96)
		if overcooking and int(Time.get_ticks_msec() / 90) % 2 == 0:
			fill_col = Color(1.0, 0.12, 0.06, 1.0)
		draw_layer.draw_rect(Rect2(bx0 - 2.0, by0 - 2.0, bw + 4.0, bh + 4.0), Color(0.04, 0.06, 0.09, 0.84))
		draw_layer.draw_rect(Rect2(bx0, by0, bw * clampf(grenade_charge, 0.05, 1.0), bh), fill_col)
		draw_layer.draw_rect(Rect2(bx0 - 2.0, by0 - 2.0, bw + 4.0, bh + 4.0), Color(0.95, 0.45, 0.18, 0.72), false, 1.2)
		var mode_str := ("THERMAL DETONATOR  //  IMPACT  [%s: TIMED]" if grenade_impact_mode else "THERMAL DETONATOR  //  TIMED  [%s: IMPACT]") % Bars.key("aim_ads")
		if overcooking:
			mode_str = "!!  DETONATOR OVERCOOKING — THROW NOW!  !!"
		var mw := font.get_string_size(mode_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_layer.draw_string(font, Vector2(c.x - mw * 0.5, by0 + 22.0), mode_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, fill_col)

	# =========================================================================
	# 2. TOP CENTER BRACKET & JEDI CREST
	# =========================================================================
	var top_cx := vp.x * 0.5
	draw_layer.draw_line(Vector2(top_cx - 180, 12), Vector2(top_cx - 56, 32), cyan_dim, 2.0, true)
	draw_layer.draw_line(Vector2(top_cx + 180, 12), Vector2(top_cx + 56, 32), cyan_dim, 2.0, true)
	draw_layer.draw_arc(Vector2(top_cx, 28), 16.0, deg_to_rad(15), deg_to_rad(165), 24, cyan, 2.2, true)
	# Stylized saber/wing crest
	draw_layer.draw_line(Vector2(top_cx, 12), Vector2(top_cx, 38), Color(0.70, 0.96, 1.0, 0.95), 2.5, true)
	draw_layer.draw_arc(Vector2(top_cx, 26), 11.0, deg_to_rad(210), deg_to_rad(330), 16, cyan, 2.0, true)

	# Top-left map title
	draw_layer.draw_string(font, Vector2(22, 26), "JK: DF2 REMASTER", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cyan)
	draw_layer.draw_string(font, Vector2(22, 44), map_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.88, 0.95, 0.78))

	# Top-right subtle controls hint (properly right-aligned inside viewport)
	var cam_tag := "3RD" if is_third_person else "1ST"
	var hint := "%s ADS   |   HOLD %s THERMAL   |   %s SCORES   |   %s %s" % [
		Bars.key("aim_ads"), Bars.key("throw_detonator"), Bars.key("scoreboard"), Bars.key("toggle_camera"), cam_tag]
	if vp.x < 850:
		hint = "%s SCORES   |   %s %s" % [Bars.key("scoreboard"), Bars.key("toggle_camera"), cam_tag]
	if not is_dead:
		bars.draw(draw_layer, vp, force_info, grenade_charging)
	var hint_w := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_layer.draw_string(font, Vector2(vp.x - 22.0 - hint_w, 26.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.68, 0.86, 0.96, 0.75))

	# Bottom-center swimming badge when in water
	if is_in_water:
		var swim_txt := "SWIMMING  |  %s: UP / BREACH  |  C / CTRL: DIVE" % Bars.key("jump")
		var sw := font.get_string_size(swim_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_layer.draw_string(font, Vector2((vp.x - sw) * 0.5, vp.y - 236.0), swim_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.38, 0.94, 1.0, 0.92))

	# =========================================================================
	# 3. BOTTOM-LEFT: OG JK CIRCULAR HEALTH & SHIELDS DIAL
	# =========================================================================
	var r_dial := 58.0
	var bl := Vector2(82.0, vp.y - 82.0)

	# Outer dark metallic housing + cyan accent ring
	draw_layer.draw_circle(bl, r_dial + 6.0, bezel_bg)
	draw_layer.draw_arc(bl, r_dial + 6.0, 0.0, TAU, 48, bezel_rim, 2.5, true)
	draw_layer.draw_arc(bl, r_dial + 2.0, deg_to_rad(110), deg_to_rad(340), 36, cyan_dim, 1.5, true)

	# Background tracks for Shield (outer) & Health (inner) arcs
	var start_ang := deg_to_rad(135.0)
	var sweep := deg_to_rad(245.0)
	draw_layer.draw_arc(bl, r_dial - 7.0, start_ang, start_ang + sweep, 40, Color(0.10, 0.16, 0.22, 0.85), 8.0, true)
	draw_layer.draw_arc(bl, r_dial - 19.0, start_ang, start_ang + sweep, 40, Color(0.10, 0.16, 0.22, 0.85), 8.0, true)

	# Active Shield arc (glowing cyan-blue)
	var sh_ratio := clampf(shields / max_shields, 0.0, 1.0)
	if sh_ratio > 0.005:
		draw_layer.draw_arc(bl, r_dial - 7.0, start_ang, start_ang + sweep * sh_ratio, 40, Color(0.18, 0.78, 1.0, 0.95), 7.5, true)

	# Active Health arc (green -> amber -> red)
	var hp_ratio := clampf(health / max_health, 0.0, 1.0)
	var hp_col := Color(0.20, 0.94, 0.36, 0.95)
	if hp_ratio < 0.35:
		hp_col = Color(0.98, 0.24, 0.22, 0.95)
	elif hp_ratio < 0.65:
		hp_col = Color(0.98, 0.72, 0.18, 0.95)
	if hp_ratio > 0.005:
		draw_layer.draw_arc(bl, r_dial - 19.0, start_ang, start_ang + sweep * hp_ratio, 40, hp_col, 7.5, true)

	# Numeric readouts inside the left dial (homage to OG JK!)
	draw_layer.draw_string(font, bl + Vector2(-24, 2), "%03d" % int(health), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, hp_col)
	draw_layer.draw_string(font, bl + Vector2(-20, 22), "%03d" % int(shields), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.28, 0.86, 1.0, 0.95))

	# Sleek horizontal extension bars to the right of the left dial
	var bx := bl.x + r_dial + 14.0
	var by := bl.y + 8.0
	if vp.x >= 1000:
		if force_info.has("bacta"):
			draw_layer.draw_string(font, Vector2(bx, by - 9), force_info.bacta, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cyan)
		draw_layer.draw_rect(Rect2(bx, by, 108, 9), Color(0.06, 0.10, 0.15, 0.75))
		draw_layer.draw_rect(Rect2(bx, by, 108 * hp_ratio, 9), hp_col)
		draw_layer.draw_rect(Rect2(bx, by + 15, 108, 9), Color(0.06, 0.10, 0.15, 0.75))
		draw_layer.draw_rect(Rect2(bx, by + 15, 108 * sh_ratio, 9), Color(0.18, 0.78, 1.0, 0.92))
		draw_layer.draw_line(Vector2(bl.x + 28, bl.y + r_dial + 4), Vector2(bx + 116, bl.y + r_dial + 4), cyan_dim, 1.5, true)

	# =========================================================================
	# 4. BOTTOM-RIGHT: OG JK CIRCULAR AMMO & FORCE MANA DIAL
	# =========================================================================
	var br := Vector2(vp.x - 82.0, vp.y - 82.0)

	draw_layer.draw_circle(br, r_dial + 6.0, bezel_bg)
	draw_layer.draw_arc(br, r_dial + 6.0, 0.0, TAU, 48, bezel_rim, 2.5, true)
	draw_layer.draw_arc(br, r_dial + 2.0, deg_to_rad(200), deg_to_rad(430), 36, cyan_dim, 1.5, true)

	# Force Mana arc (outer right sweep)
	var m_start := deg_to_rad(160.0)
	var m_sweep := deg_to_rad(245.0)
	draw_layer.draw_arc(br, r_dial - 8.0, m_start, m_start + m_sweep, 40, Color(0.10, 0.16, 0.22, 0.85), 8.5, true)

	var mana_ratio := clampf(mana / maxf(1.0, max_mana), 0.0, 1.0)
	var mana_col := Color(1.0, 0.76, 0.22, 0.98) if force_speed_active else Color(0.24, 0.88, 1.0, 0.95)
	if mana_ratio > 0.005:
		draw_layer.draw_arc(br, r_dial - 8.0, m_start, m_start + m_sweep * mana_ratio, 40, mana_col, 8.0, true)

	# Classic OG JK glowing amber-red digital counter inside the right dial!
	var ammo_str := "SBR" if saber_active else ("%03d" % ammo)
	var ammo_col := Color(0.32, 1.0, 0.48, 0.98) if saber_active else Color(1.0, 0.34, 0.22, 0.98)
	draw_layer.draw_string(font, br + Vector2(-24, 4), ammo_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ammo_col)
	draw_layer.draw_string(font, br + Vector2(-22, 23), "F:%03d" % int(mana), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, mana_col)

	# Sleek left-extending Weapon + Force Power status bar
	var rx := br.x - r_dial - 122.0
	var ry := br.y + 12.0
	if vp.x >= 1000:
		draw_layer.draw_string(font, Vector2(rx, ry - 18), weapon_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ammo_col)
		draw_layer.draw_rect(Rect2(rx, ry + 4, 108, 8), Color(0.06, 0.10, 0.15, 0.75))
		draw_layer.draw_rect(Rect2(rx + 108 * (1.0 - mana_ratio), ry + 4, 108 * mana_ratio, 8), mana_col)
		draw_layer.draw_line(Vector2(rx - 8, br.y + r_dial + 4), Vector2(br.x - 28, br.y + r_dial + 4), cyan_dim, 1.5, true)

	# Pickup feedback above the ammo dial.
	var tags: Array = force_info.get("active_tags", [])
	for ti in range(tags.size()):
		var tag_txt := String(tags[ti])
		var tw := font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var tx := vp.x - 24.0 - tw
		var ty := br.y - r_dial - 18.0 - float(ti) * 22.0
		draw_layer.draw_rect(Rect2(tx - 8.0, ty - 13.0, tw + 16.0, 18.0), Color(0.05, 0.12, 0.20, 0.80))
		draw_layer.draw_string(font, Vector2(tx, ty), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.42, 0.96, 1.0, 0.96))


func _draw_force_lock(aim: Dictionary, center: Vector2, viewport: Vector2) -> void:
	var locked := aim.has("point")
	var point: Vector2 = aim.get("point", center)
	var tint := Color("53dcff")
	if aim.side == "light":
		tint = Color("90ff95")
	elif aim.side == "dark":
		tint = Color("ff6650")
	var t := Time.get_ticks_msec() * 0.001
	var pulse := 0.5 + 0.5 * sin(t * 6.0)
	var scale_factor := clampf(viewport.y / 900.0, 0.8, 1.6)
	var radius := (31.0 + pulse * 3.0 if locked else 43.0) * scale_factor
	var shadow := Color("020713d9")
	var ink := tint if locked else Color(tint, 0.58)
	if locked:
		draw_layer.draw_arc(point, radius, 0, TAU, 64, shadow, 3.5, true)
		draw_layer.draw_arc(point, radius, 0, TAU, 64, Color(tint, 0.45 + pulse * 0.5), 1.6, true)
	for i in 4:
		var angle := i * PI * 0.5 + t * (0.55 if locked else -0.28)
		var span := 0.48 if locked else 0.24
		var outer := radius + 5.0
		draw_layer.draw_arc(point, outer, angle - span, angle + span, 20, shadow, 5.0, true)
		draw_layer.draw_arc(point, outer, angle - span, angle + span, 20, ink, 2.5, true)
		if locked:
			var axis := Vector2.from_angle(i * PI * 0.5)
			draw_layer.draw_line(point + axis * (radius - 7), point + axis * radius, Color.WHITE, 2, true)
	var font := ThemeDB.fallback_font
	var caption := "%s  ·  %s" % [aim.label, aim.hint]
	var pixels := roundi(14 * scale_factor)
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 24
	var left := clampf(point.x - width * 0.5, 4, viewport.x - width - 4)
	var top := point.y + radius + 12
	if top + pixels + 16 > viewport.y:
		top = point.y - radius - pixels - 28
	var box := Rect2(left, top, width, pixels + 12)
	draw_layer.draw_rect(box, shadow)
	draw_layer.draw_line(box.position, box.position + Vector2(width, 0), ink, 1.5)
	draw_layer.draw_string(font, box.position + Vector2(12, pixels + 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)
