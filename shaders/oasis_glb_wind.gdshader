shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

// PBR-preserving wind animation shader for Meshy/glTF oasis trees & desert cacti.
// Keeps the trunk/base anchored at mesh_min_y while upper branches, foliage, and
// cactus arms sway in rolling canyon gusts matching oasis_foliage.gdshader.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0);

uniform sampler2D orm_tex : hint_roughness_g, filter_linear_mipmap, repeat_enable;
uniform bool has_orm_tex = false;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.0;

uniform float mesh_min_y = -0.1;
uniform float mesh_height = 0.2;
uniform float mesh_radius = 0.1;

uniform float sway_amount = 0.011;
uniform float sway_speed = 1.35;
uniform float flutter_amount = 0.0045;
uniform float bend_power = 1.85;
uniform float lantern_glow = 0.0;

varying float v_height;
varying float v_gust;

void vertex() {
	float h = clamp((VERTEX.y - mesh_min_y) / max(mesh_height, 0.0001), 0.0, 1.0);
	v_height = h;

	// World-space anchor gives coherent rolling desert gusts across the whole oasis.
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	float phase = dot(inst_pos.xz, vec2(0.42, 0.21));
	float gust = sin(phase - TIME * sway_speed) * 0.62
		+ sin(phase * 0.47 - TIME * sway_speed * 0.53 + 1.3) * 0.38;
	v_gust = gust;

	// Transform the shared world wind vector into this instance's local XZ space
	// so randomly rotated trees & cacti still lean in the exact same wind direction.
	vec3 world_wind = vec3(0.90, 0.0, 0.43);
	vec3 ax = normalize(MODEL_MATRIX[0].xyz);
	vec3 az = normalize(MODEL_MATRIX[2].xyz);
	vec2 local_wind = vec2(dot(world_wind, ax), dot(world_wind, az));
	float lw_len = length(local_wind);
	if (lw_len > 0.001) {
		local_wind /= lw_len;
	} else {
		local_wind = vec2(1.0, 0.0);
	}
	vec2 local_cross = vec2(-local_wind.y, local_wind.x);

	// 1. Primary trunk/body bend (anchored at base, quadratic toward crown)
	float bend = pow(h, bend_power) * sway_amount;
	float sway_main = (0.35 + 0.65 * gust) * bend;
	float sway_side = sin(phase * 1.35 - TIME * sway_speed * 1.27 + 2.1) * bend * 0.28;

	// 2. Secondary branch/leaf/fruit flutter strongest on upper outer canopy
	float rad = clamp(length(VERTEX.xz) / max(mesh_radius, 0.0001), 0.0, 1.4);
	float tip_mask = smoothstep(0.22, 0.88, h) * (0.35 + 0.65 * rad);
	float f1 = sin(dot(VERTEX * 38.0, vec3(1.7, 2.3, -1.5)) + phase * 3.1 - TIME * sway_speed * 2.9);
	float f2 = cos(dot(VERTEX * 46.0, vec3(-1.3, 1.9, 2.1)) - phase * 2.4 - TIME * sway_speed * 3.6);

	vec2 disp = local_wind * sway_main + local_cross * sway_side + vec2(f1, f2) * (flutter_amount * tip_mask);
	VERTEX.xz += disp;
	// Subtle vertical arc compensation + gentle bob on outer branches
	VERTEX.y -= dot(disp, disp) / max(mesh_height * 2.2, 0.05);
	VERTEX.y += f2 * flutter_amount * 0.45 * tip_mask;
}

void fragment() {
	vec4 base = albedo_color;
	if (has_albedo_tex) {
		base *= texture(albedo_tex, UV);
	}
	ALBEDO = base.rgb;

	if (has_orm_tex) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ROUGHNESS = clamp(orm.g * roughness_val, 0.12, 1.0);
		METALLIC = clamp(orm.b * metallic_val, 0.0, 1.0);
	} else {
		ROUGHNESS = roughness_val;
		METALLIC = metallic_val;
	}

	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	// Subtle warm breathing glow on golden/orange lantern fruits on LanternFruitTree
	if (lantern_glow > 0.0) {
		float warmth = smoothstep(0.18, 0.42, base.r - base.b) * smoothstep(0.45, 0.85, base.r);
		float canopy = smoothstep(0.32, 0.62, v_height);
		float pulse = 0.82 + 0.18 * sin(TIME * 2.1 + v_gust * 2.4);
		EMISSION = base.rgb * warmth * canopy * lantern_glow * pulse;
	}
}
