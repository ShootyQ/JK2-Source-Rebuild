shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Multi-texture Classic Desert Oasis stratified canyon rock shader.
// Blends primary rock + secondary alt rock across macro patches (zero wallpaper repetition!),
// real wind-rippled desert sand on flat ledges/slopes, geological strata, wet waterline & oasis moss.

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D alt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 base_tint : source_color = vec3(0.84, 0.62, 0.44);
uniform vec3 strata_dark : source_color = vec3(0.42, 0.24, 0.16);
uniform vec3 strata_light : source_color = vec3(0.88, 0.72, 0.52);
uniform vec3 moss_color : source_color = vec3(0.18, 0.32, 0.15);

uniform float tri_scale : hint_range(0.02, 1.0) = 0.12;
uniform float alt_scale : hint_range(0.02, 1.0) = 0.085;
uniform float alt_blend_strength : hint_range(0.0, 1.0) = 0.55;
uniform float strata_scale : hint_range(0.05, 2.0) = 0.28;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.48;
uniform float sand_slope_blend : hint_range(0.0, 1.0) = 0.72;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.65;
uniform float water_level_y = -999.0;
uniform float wetness_height : hint_range(0.2, 4.0) = 1.6;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_cam_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += value_noise(p) * 0.55;
	v += value_noise(p * 2.13 + vec2(4.2, 1.7)) * 0.30;
	v += value_noise(p * 4.41 + vec2(-2.8, 5.3)) * 0.15;
	return v;
}

vec3 triplanar_sample(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 cx = texture(tex, wp.zy * sc).rgb;
	vec3 cy = texture(tex, wp.xz * sc).rgb;
	vec3 cz = texture(tex, wp.xy * sc).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	v_cam_dist = length(cam_pos - v_world_pos);
}

void fragment() {
	vec3 wn = normalize(v_world_normal) * (FRONT_FACING ? 1.0 : -1.0);

	// Macro variation so huge canyon walls never look like repeating wallpaper
	float macro_n = fbm2(v_world_pos.xz * 0.055 + vec2(v_world_pos.y * 0.035));
	float patch_n = fbm2(v_world_pos.xy * 0.08 + v_world_pos.zy * 0.07 + vec2(9.1, 3.4));
	float micro_n = fbm2(v_world_pos.xy * 0.18 + v_world_pos.zy * 0.16);

	// Blend primary rock texture + secondary alt rock texture across organic macro patches!
	vec3 tex_a = triplanar_sample(rock_albedo, v_world_pos, wn, tri_scale);
	vec3 tex_b = triplanar_sample(alt_albedo, v_world_pos + vec3(7.3, 2.1, -4.9), wn, alt_scale);
	float alt_mask = smoothstep(0.28, 0.72, patch_n) * alt_blend_strength;
	vec3 blended_rock = mix(tex_a, tex_b, alt_mask);

	// Warped horizontal geological sandstone strata
	float warp = (macro_n - 0.5) * 4.2 + (micro_n - 0.5) * 1.1;
	float h = (v_world_pos.y + warp) * strata_scale;
	float band1 = sin(h * 3.14159) * 0.5 + 0.5;
	float band2 = sin(h * 7.4 + 1.3) * 0.5 + 0.5;
	float band3 = sin(h * 15.2 - 0.7) * 0.5 + 0.5;
	float strata = clamp(band1 * 0.55 + band2 * 0.30 + band3 * 0.15, 0.0, 1.0);

	vec3 rock_col = blended_rock * base_tint * mix(0.70, 0.98, macro_n);
	vec3 strata_col = mix(strata_dark, strata_light, strata);
	rock_col = mix(rock_col, rock_col * strata_col, strata_strength);

	// Wind-rippled desert sand & textured oasis riverbank cobbles on upward-facing ledges, slopes & base floor!
	float up_mask = smoothstep(0.54, 0.86, wn.y) * sand_slope_blend;
	vec3 sand_tex = texture(sand_albedo, v_world_pos.xz * 0.22).rgb * vec3(0.84, 0.72, 0.54);
	vec3 cobble_tex = texture(alt_albedo, v_world_pos.xz * 0.18).rgb * vec3(0.68, 0.58, 0.44);
	float cobble_mask = smoothstep(0.38, 0.70, patch_n) * 0.65;
	vec3 base_ground = mix(sand_tex, cobble_tex, cobble_mask);
	vec3 col = mix(rock_col, base_ground, up_mask * 0.78);

	// Natural oasis shoreline: tight animated lapping wet-sand band + lush mossy riverbank patches (NO shiny grey mirror!)
	float above_water = v_world_pos.y - water_level_y;
	float wave_lap = sin(TIME * 2.1 + v_world_pos.x * 0.8 + v_world_pos.z * 0.7) * 0.08;
	float shore_wet = 1.0 - smoothstep(-0.15, 0.42 + wave_lap, above_water);
	float damp_apron = (1.0 - smoothstep(0.15, wetness_height * 1.15, above_water)) * smoothstep(-0.3, 0.05, above_water);

	// Lush green oasis moss & grass tufts growing organically across the damp riverbank & lower cliff crevices!
	float oasis_grass_noise = fbm2(v_world_pos.xz * 0.28 + vec2(3.1, -5.7));
	float bank_moss = damp_apron * smoothstep(0.42, 0.74, oasis_grass_noise) * mix(0.65, 0.85, up_mask);
	vec3 lush_moss = mix(moss_color * 0.85, vec3(0.28, 0.44, 0.20), micro_n);
	col = mix(col, lush_moss, bank_moss * 0.75);

	// Warm damp sand darkening (golden-umber damp sand instead of washed-out grey-blue!)
	col *= mix(vec3(1.0), vec3(0.68, 0.60, 0.50), damp_apron * 0.55);
	col *= mix(vec3(1.0), vec3(0.56, 0.50, 0.44), shore_wet * 0.75);

	// Distance-faded triplanar normal map (crisp tactile sand/pebble detail on the base floor, zero far shimmer!)
	float dist_fade = 1.0 - smoothstep(14.0, 62.0, v_cam_dist);
	vec3 n_sample = triplanar_sample(rock_normal, v_world_pos, wn, tri_scale * mix(1.0, 1.45, up_mask));
	NORMAL_MAP = n_sample;
	NORMAL_MAP_DEPTH = normal_strength * dist_fade * mix(1.0, 0.82, up_mask);

	ALBEDO = col;
	// Subtle warm sandstone canyon bounce so deep shadow walls always show rock texture instead of pure black
	EMISSION = col * 0.18;
	METALLIC = 0.0;
	// Keep base floor naturally matte-damp (only the thin animated lapping waterline glistens!)
	SPECULAR = mix(0.08, 0.34, shore_wet);
	ROUGHNESS = mix(0.92, 0.36, shore_wet * 0.85) - damp_apron * 0.12;
}
