shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Realistic distant desert mountain & Monument Valley mesa shader:
// - Sharp stratified Navajo sandstone & red-ochre cliff bands
// - Steep-cliff vs. talus-slope blending + vertical erosion gullies
// - True aerial perspective haze fading distant peaks naturally into the desert sky!

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 cliff_color : source_color = vec3(0.64, 0.34, 0.20);
uniform vec3 strata_band_a : source_color = vec3(0.42, 0.20, 0.14);
uniform vec3 strata_band_b : source_color = vec3(0.84, 0.58, 0.36);
uniform vec3 talus_color : source_color = vec3(0.76, 0.54, 0.34);
uniform vec3 haze_color : source_color = vec3(0.76, 0.66, 0.58);
uniform float haze_start = 65.0;
uniform float haze_end = 280.0;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.68;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_cam_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += vnoise(p) * 0.55;
	v += vnoise(p * 2.17 + vec2(5.2, 1.3)) * 0.30;
	v += vnoise(p * 4.53 + vec2(-3.1, 6.4)) * 0.15;
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	v_cam_dist = length(cam_pos - v_world_pos);
}

void fragment() {
	vec3 wn = normalize(v_world_normal) * (FRONT_FACING ? 1.0 : -1.0);

	// Macro rock variation & horizontal Monument Valley sedimentary strata
	float macro = fbm(v_world_pos.xz * 0.018 + vec2(v_world_pos.y * 0.012));
	float h_warp = (macro - 0.5) * 9.0;
	float y_s = (v_world_pos.y + h_warp) * 0.16;
	float s1 = sin(y_s * 3.14159) * 0.5 + 0.5;
	float s2 = sin(y_s * 8.7 + 1.1) * 0.5 + 0.5;
	float s3 = sin(y_s * 19.3 - 0.6) * 0.5 + 0.5;
	float strata = clamp(s1 * 0.48 + s2 * 0.34 + s3 * 0.18, 0.0, 1.0);

	// Vertical erosion gullies & desert varnish streaks down cliff walls
	float gully = fbm(vec2((v_world_pos.x + v_world_pos.z) * 0.09, v_world_pos.y * 0.014));
	float cliff_mask = 1.0 - smoothstep(0.32, 0.72, wn.y);

	// Triplanar detail rock texture blended with rich red-ochre strata
	float blend = smoothstep(-0.36, 0.36, abs(wn.x) - abs(wn.z));
	vec3 rock_tex = mix(texture(rock_albedo, v_world_pos.xy * 0.032).rgb,
			texture(rock_albedo, v_world_pos.zy * 0.032).rgb, blend);
	vec3 sand_tex = texture(sand_albedo, v_world_pos.xz * 0.025).rgb;

	vec3 cliff_col = mix(strata_band_a, strata_band_b, strata) * mix(vec3(0.75), rock_tex * 1.25, 0.65);
	cliff_col = mix(cliff_col, cliff_color, 0.25);
	cliff_col *= mix(0.68, 1.08, gully);

	// Sun-baked sandy talus slopes & flat mesa tops
	vec3 slope_col = talus_color * mix(vec3(0.78), sand_tex * 1.18, 0.55) * mix(0.85, 1.12, macro);
	vec3 col = mix(slope_col, cliff_col, cliff_mask);

	// Subtle darker crevice occlusion in low-altitude canyon bases
	float height_ao = smoothstep(-25.0, 45.0, v_world_pos.y);
	col *= mix(0.72, 1.0, height_ao);

	// Aerial perspective haze (distant peaks fade softly into dusty golden-blue desert atmosphere!)
	float haze_t = smoothstep(haze_start, haze_end, v_cam_dist) * haze_strength;
	col = mix(col, haze_color, haze_t);

	ALBEDO = col;
	// Subtle atmospheric scattering lift in the distance so far mountain silhouettes feel huge & airy
	EMISSION = haze_color * (haze_t * 0.22);
	METALLIC = 0.0;
	SPECULAR = 0.04;
	ROUGHNESS = 0.96;
}
