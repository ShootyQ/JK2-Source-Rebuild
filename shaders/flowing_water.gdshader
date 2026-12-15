shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Rich, Compatibility-safe (OpenGL 3.3 / Intel UHD) animated Oasis water shader.
// Uses world-space coordinates so adjacent JK sectors join seamlessly with zero UV seams,
// and automatically switches to fast-flowing foamy waterfall mode on vertical surfaces!

uniform vec4 shallow_color : source_color = vec4(0.11, 0.52, 0.58, 0.72);
uniform vec4 deep_color : source_color = vec4(0.02, 0.16, 0.26, 0.90);
uniform vec4 sky_reflect_color : source_color = vec4(0.62, 0.80, 0.92, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.95, 0.98, 1.0);
uniform vec2 flow_direction = vec2(0.35, 0.94);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.65;
uniform float wave_scale : hint_range(0.05, 4.0) = 0.42;
uniform float wave_height : hint_range(0.0, 0.25) = 0.055;
uniform float foam_threshold : hint_range(0.3, 0.95) = 0.76;
uniform float roughness_val : hint_range(0.02, 0.5) = 0.05;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float wave_octave(vec2 p, vec2 dir, float t, float speed, float freq) {
	vec2 q = p * freq - dir * (t * speed);
	float a = sin(q.x * 2.1 + cos(q.y * 1.7 + t * 0.6));
	float b = cos(q.y * 2.5 - sin(q.x * 1.9 - t * 0.5));
	return (a + b) * 0.25 + 0.5;
}

float wave_height_fn(vec2 p, vec2 dir, float t, float spd) {
	float w1 = wave_octave(p, dir, t, spd * 1.0, 1.0);
	float w2 = wave_octave(p + vec2(3.7, 1.9), vec2(dir.y, -dir.x) * 0.45 + dir * 0.85, t, spd * 1.45, 1.85);
	float w3 = wave_octave(p + vec2(-2.3, 5.1), dir, t, spd * 2.1, 3.4);
	return w1 * 0.52 + w2 * 0.32 + w3 * 0.16;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	float is_flat = smoothstep(0.35, 0.65, abs(v_world_normal.y));
	float w = wave_height_fn(v_world_pos.xz * wave_scale, dir, TIME, flow_speed);
	VERTEX.y += (w - 0.5) * wave_height * is_flat;
}

void fragment() {
	bool is_waterfall = abs(v_world_normal.y) < 0.55;
	vec2 dir = is_waterfall ? vec2(0.0, -1.0) : normalize(flow_direction + vec2(0.0001));
	float spd = is_waterfall ? (flow_speed * 3.2) : flow_speed;
	vec2 p = is_waterfall
		? vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y) * (wave_scale * 1.35)
		: v_world_pos.xz * wave_scale;

	float w = wave_height_fn(p, dir, TIME, spd);
	float eps = 0.045;
	float wx = wave_height_fn(p + vec2(eps, 0.0), dir, TIME, spd);
	float wy = wave_height_fn(p + vec2(0.0, eps), dir, TIME, spd);

	// Crisp animated ripple normal for glittering sunlight highlights
	vec3 ripple_n = normalize(vec3((w - wx) * 3.8, (w - wy) * 3.8, 1.0));
	NORMAL_MAP = ripple_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = is_waterfall ? 0.95 : 0.78;

	// Fresnel reflection (clear turquoise looking down, sky-mirror at grazing angles)
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.2);

	// Subtle sunlit caustic shimmer in the water body
	float caustic = pow(clamp(w, 0.0, 1.0), 3.0) * 0.35;
	vec3 water_body = mix(deep_color.rgb, shallow_color.rgb, clamp(w * 0.85 + caustic, 0.0, 1.0));
	vec3 reflected = mix(water_body, sky_reflect_color.rgb, fresnel * 0.62);

	// White-water foam streaks (heavier on waterfalls, delicate crests on the river/pool)
	float f_thresh = is_waterfall ? (foam_threshold - 0.24) : foam_threshold;
	float foam = smoothstep(f_thresh, 1.0, w);
	vec3 final_col = mix(reflected, foam_color.rgb, foam * (is_waterfall ? 0.85 : 0.62));

	ALBEDO = final_col;
	EMISSION = foam_color.rgb * (foam * (is_waterfall ? 0.14 : 0.05)) + shallow_color.rgb * (caustic * 0.18);
	ALPHA = clamp(mix(shallow_color.a, 0.96, fresnel * 0.55 + foam * 0.38), 0.55, 0.97);
	METALLIC = 0.18;
	SPECULAR = 0.85;
	ROUGHNESS = mix(roughness_val, 0.42, foam);
}
