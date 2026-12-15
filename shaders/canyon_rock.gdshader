shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Classic Desert Oasis stratified sandstone & canyon cliff shader.
// World-space triplanar + geological strata + slope sand blending + wet waterline & oasis moss.
// Distance-faded normals eliminate far-wall shimmer on Intel UHD / OpenGL 3.3 Compatibility!

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 base_tint : source_color = vec3(0.86, 0.62, 0.42);
uniform vec3 strata_dark : source_color = vec3(0.46, 0.27, 0.18);
uniform vec3 strata_light : source_color = vec3(0.95, 0.80, 0.58);
uniform vec3 sand_color : source_color = vec3(0.92, 0.78, 0.56);
uniform vec3 moss_color : source_color = vec3(0.20, 0.34, 0.17);

uniform float tri_scale : hint_range(0.02, 1.0) = 0.11;
uniform float strata_scale : hint_range(0.05, 2.0) = 0.28;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.52;
uniform float sand_slope_blend : hint_range(0.0, 1.0) = 0.65;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.65;
uniform float water_level_y = -999.0;
uniform float wetness_height : hint_range(0.2, 4.0) = 1.6;
uniform float base_roughness : hint_range(0.3, 1.0) = 0.88;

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
	vec3 wn = normalize(v_world_normal);

	// Macro variation so huge canyon walls never look like repeating wallpaper
	float macro_n = fbm2(v_world_pos.xz * 0.045 + vec2(v_world_pos.y * 0.03));
	float micro_n = fbm2(v_world_pos.xy * 0.16 + v_world_pos.zy * 0.14);

	// Warped horizontal geological sandstone strata
	float warp = (macro_n - 0.5) * 4.5 + (micro_n - 0.5) * 1.1;
	float h = (v_world_pos.y + warp) * strata_scale;
	float band1 = sin(h * 3.14159) * 0.5 + 0.5;
	float band2 = sin(h * 7.4 + 1.3) * 0.5 + 0.5;
	float band3 = sin(h * 15.2 - 0.7) * 0.5 + 0.5;
	float strata = clamp(band1 * 0.55 + band2 * 0.30 + band3 * 0.15, 0.0, 1.0);

	// Triplanar detail rock texture blended with macro sandstone strata (physically accurate matte PBR range)
	vec3 tex_alb = triplanar_sample(rock_albedo, v_world_pos, wn, tri_scale);
	vec3 rock_col = tex_alb * base_tint * mix(0.68, 0.96, macro_n);
	vec3 strata_col = mix(strata_dark, strata_light, strata);
	rock_col = mix(rock_col, rock_col * strata_col, strata_strength);

	// Subtle desert sand / warm sandstone on upward-facing flat ledges & floors
	float up_mask = smoothstep(0.58, 0.88, wn.y) * sand_slope_blend;
	vec3 sand_tex = mix(sand_color * 0.52, sand_color * 0.68, micro_n);
	vec3 col = mix(rock_col, sand_tex, up_mask * 0.62);

	// Wet waterline darkening & oasis moss hugging the water level!
	float above_water = v_world_pos.y - water_level_y;
	float wet_band = 1.0 - smoothstep(-0.2, wetness_height, above_water);
	float submerged = 1.0 - smoothstep(-0.4, 0.15, above_water);
	float wet_mask = clamp(max(wet_band, submerged), 0.0, 1.0);

	// Moss grows in damp crevices right above the waterline
	float moss_band = smoothstep(-0.15, 0.35, above_water) * (1.0 - smoothstep(0.45, wetness_height * 1.35, above_water));
	float moss_mask = moss_band * smoothstep(0.42, 0.78, micro_n) * (1.0 - up_mask * 0.4);
	col = mix(col, moss_color * mix(0.7, 1.1, micro_n), moss_mask * 0.72);
	// Darken wet stone realistically
	col *= mix(1.0, 0.52, wet_mask * 0.85);

	// Distance-faded triplanar normal map (crisp up close, ZERO shimmer on distant mountains!)
	float dist_fade = 1.0 - smoothstep(14.0, 62.0, v_cam_dist);
	vec3 n_sample = triplanar_sample(rock_normal, v_world_pos, wn, tri_scale);
	NORMAL_MAP = n_sample;
	NORMAL_MAP_DEPTH = normal_strength * dist_fade * mix(1.0, 0.45, up_mask);

	ALBEDO = col;
	METALLIC = 0.0;
	SPECULAR = mix(0.08, 0.42, wet_mask);
	ROUGHNESS = mix(0.95, 0.24, wet_mask * 0.82);
}
