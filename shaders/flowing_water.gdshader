shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 shallow_tint : source_color = vec3(0.10, 0.58, 0.56);
uniform vec3 deep_tint : source_color = vec3(0.01, 0.14, 0.22);
uniform vec3 sky_reflect_color : source_color = vec3(0.55, 0.74, 0.88);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.99);

uniform vec2 flow_direction = vec2(0.35, 0.94);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.48;
uniform float wave_scale : hint_range(0.05, 4.0) = 0.82;
uniform float wave_height : hint_range(0.0, 0.25) = 0.035;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.022;
uniform float clarity : hint_range(0.05, 1.5) = 0.28;
uniform float edge_foam_width : hint_range(0.0, 2.0) = 0.45;


varying vec3 v_world_pos;
varying vec3 v_world_normal;

float wave_octave(vec2 p, vec2 dir, float t, float speed, float freq) {
	vec2 q = p * freq - dir * (t * speed);
	float a = sin(q.x * 2.1 + cos(q.y * 1.7 + t * 0.55));
	float b = cos(q.y * 2.5 - sin(q.x * 1.9 - t * 0.48));
	return (a + b) * 0.25 + 0.5;
}

float wave_height_fn(vec2 p, vec2 dir, float t, float spd) {
	float w1 = wave_octave(p, dir, t, spd * 1.0, 1.0);
	float w2 = wave_octave(p + vec2(3.7, 1.9), vec2(dir.y, -dir.x) * 0.55 + dir * 0.80, t, spd * 1.4, 1.9);
	float w3 = wave_octave(p + vec2(-2.3, 5.1), dir, t, spd * 2.0, 3.6);
	return w1 * 0.50 + w2 * 0.34 + w3 * 0.16;
}

float caustic_pattern(vec2 p, float t) {
	vec2 a = p * 1.6 + vec2(t * 0.28, -t * 0.21);
	vec2 b = p * 2.1 + vec2(-t * 0.24, t * 0.31);
	float c1 = abs(sin(a.x + sin(a.y * 1.4)) + cos(a.y + cos(a.x * 1.3)));
	float c2 = abs(sin(b.x * 1.2 - cos(b.y)) + cos(b.y * 1.1 + sin(b.x)));
	float ridge = 1.0 - clamp(min(c1, c2) * 0.65, 0.0, 1.0);
	return pow(ridge, 3.0);
}

float linearize_depth(float raw_depth, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	return -view.z;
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
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	vec2 p = v_world_pos.xz * wave_scale;
	vec2 drift = p - dir * TIME * flow_speed;
	float eddy, ripple, fine, froth;
	current_detail(drift, eddy, ripple, fine, froth);
	vec2 slope = vec2(ripple, fine) - 0.5;

	// Reconstruct true scene depth behind the water (Compatibility + Forward+ safe!)
	float surface_dist = -VERTEX.z;
	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float scene_dist = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float water_depth = max(0.0, scene_dist - surface_dist);

	// Screen-space refraction (bend the submerged riverbed/rock with ripple normals!)
	vec2 refr_offset = slope * refraction_strength * clamp(water_depth * 0.7, 0.0, 1.0);
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));

	// Prevent foreground objects (like the lightsaber!) from bleeding into refraction
	float refr_raw_depth = textureLod(depth_texture, refr_uv, 0.0).r;
	float refr_scene_dist = linearize_depth(refr_raw_depth, refr_uv, INV_PROJECTION_MATRIX);
	if (refr_scene_dist < surface_dist) {
		refr_uv = SCREEN_UV;
		refr_scene_dist = scene_dist;
	}
	float refr_depth = max(0.0, refr_scene_dist - surface_dist);
	vec3 bg_col = textureLod(screen_texture, refr_uv, 0.0).rgb;

	// Use the vertical gap for the shoreline so a low camera still sees the shallows.
	vec3 world_view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float vertical = abs(world_view.y);
	float depth = water_depth * vertical / max(VIEW.z, 0.001);
	float transmit = exp(-min(refr_depth, 6.0) * clarity);
	float caustic = caustic_pattern(p, TIME) * transmit * 0.14;
	vec3 bed = bg_col * vec3(0.28, 0.79, 0.82) + vec3(0.45, 0.85, 0.88) * caustic;
	vec3 shallow = mix(bed, shallow_tint, 0.40);
	vec3 water = mix(deep_tint, shallow, 0.46 + 0.54 * transmit);

	float fresnel = pow(1.0 - clamp(vertical + dot(world_view.xz, slope) * 0.19, 0.0, 1.0), 3.0);
	water = mix(water, sky_reflect_color, fresnel * (0.24 + 0.36 * eddy));
	float glitter = smoothstep(0.66, 0.98, fine * 0.68 + ripple * 0.32);
	water += vec3(0.44, 0.56, 0.62) * glitter;

	float lap = sin(depth * 19.0 - TIME * 2.3 + eddy * 6.0) * 0.035;
	float bank = 1.0 - smoothstep(0.0, max(edge_foam_width, 0.001), depth + lap);
	float foam = smoothstep(0.69, 0.96, fine * 0.34 + froth * 0.45 + bank * 0.18);
	ALBEDO = mix(water, foam_color, foam);
	ALPHA = 0.78 + 0.22 * smoothstep(0.0, 0.095, depth + lap * 0.45);

	if (is_waterfall) {
		// Imported vertical faces can point along either horizontal axis.
		vec2 tangent = normalize(vec2(v_world_normal.z, -v_world_normal.x));
		vec2 fall = vec2(dot(v_world_pos.xz, tangent), v_world_pos.y + TIME * flow_speed * 9.0);
		float streak = water_noise(fall * vec2(14.0, 1.1));
		float spray = water_noise(fall * vec2(43.0, 4.0) + streak);
		ALBEDO = mix(shallow_tint, foam_color, smoothstep(0.2, 0.86, mix(streak, spray, 0.42)));
		ALPHA = 0.35 + 0.55 * streak;
	}
}
