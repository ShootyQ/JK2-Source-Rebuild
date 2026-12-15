shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Realistic transparent Oasis water shader with:
// - Real screen-space refraction (sees & bends the riverbed/rocks below!)
// - Beer-Lambert depth absorption (crystal-clear shallows -> rich deep lagoon)
// - Animated shoreline contact foam where water meets canyon walls/ledges
// - Sunlit underwater caustic shimmer + Fresnel sky reflection
// - Automatic vertical waterfall mode
// Works on BOTH Compatibility (OpenGL 3.3 / Intel UHD) AND Forward+ (Vulkan)!

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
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
uniform float roughness_val : hint_range(0.01, 0.4) = 0.035;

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
	vec2 dir = is_waterfall ? vec2(0.0, -1.0) : normalize(flow_direction + vec2(0.0001));
	float spd = is_waterfall ? (flow_speed * 3.8) : flow_speed;
	vec2 p = is_waterfall
		? vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y) * (wave_scale * 1.4)
		: v_world_pos.xz * wave_scale;

	float w = wave_height_fn(p, dir, TIME, spd);
	float eps = 0.04;
	float wx = wave_height_fn(p + vec2(eps, 0.0), dir, TIME, spd);
	float wy = wave_height_fn(p + vec2(0.0, eps), dir, TIME, spd);

	vec2 slope = vec2(w - wx, w - wy);
	vec3 ripple_n = normalize(vec3(slope.x * 4.2, slope.y * 4.2, 1.0));
	NORMAL_MAP = ripple_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = is_waterfall ? 0.90 : 0.72;

	// Reconstruct true scene depth behind the water (Compatibility + Forward+ safe!)
	float surface_dist = -VERTEX.z;
	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float scene_dist = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float water_depth = max(0.0, scene_dist - surface_dist);

	// Screen-space refraction (bend the submerged riverbed/rock with ripple normals!)
	vec2 refr_offset = slope * (refraction_strength * 14.0) * clamp(water_depth * 0.7, 0.0, 1.0);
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

	// Beer-Lambert optical absorption: crystal clear at shallow edges, deep emerald-blue in the abyss
	float transmit = exp(-refr_depth * clarity);
	float depth_mix = clamp(1.0 - exp(-refr_depth * (clarity * 0.65)), 0.0, 1.0);
	vec3 water_tint = mix(shallow_tint, deep_tint, depth_mix);

	// Add shimmering sunlit caustics visible on the submerged floor
	float caust = caustic_pattern(v_world_pos.xz * 0.65, TIME) * clamp(transmit, 0.1, 1.0) * 0.28;
	vec3 underwater_col = bg_col * mix(vec3(1.0), water_tint * 1.45, 0.55) + vec3(0.45, 0.85, 0.88) * caust;
	vec3 refracted_water = mix(deep_tint, underwater_col, clamp(transmit, 0.12, 1.0));

	// Fresnel reflection (clear looking straight down -> bright sky mirror at grazing angles)
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	vec3 col = mix(refracted_water, sky_reflect_color, fresnel * 0.65);

	// Animated lapping shoreline foam where water flows softly into the sandy bank & rocks
	float lap_wave = sin(water_depth * 11.0 - TIME * 2.8 + w * 4.5) * 0.5 + 0.5;
	float edge_mask = 1.0 - smoothstep(0.0, edge_foam_width * 1.45, water_depth);
	float shore_foam = edge_mask * smoothstep(0.18, 0.82, lap_wave * 0.65 + edge_mask * 0.72);

	// Delicate crest foam (stronger on vertical waterfalls)
	float crest_foam = is_waterfall
		? smoothstep(0.42, 0.88, w) * 0.85
		: smoothstep(0.84, 0.98, w) * 0.35;

	float total_foam = clamp(max(shore_foam * 0.85, crest_foam), 0.0, 1.0);
	// Softly feather the very edge (0..12cm depth) into the refracted damp sand so it flows naturally!
	float edge_feather = smoothstep(0.0, 0.16, water_depth);
	col = mix(bg_col, mix(col, foam_color, total_foam), clamp(edge_feather + total_foam * 0.55, 0.0, 1.0));

	if (is_waterfall) {
		ALBEDO = mix(shallow_tint, foam_color, clamp(crest_foam + 0.35, 0.0, 0.92));
		ALPHA = clamp(0.55 + crest_foam * 0.38, 0.45, 0.92);
		ROUGHNESS = 0.25;
		METALLIC = 0.05;
		SPECULAR = 0.7;
	} else {
		// Output already-lit refracted riverbed via EMISSION (no double-lighting!),
		// while ALBEDO + SPECULAR handle sky Fresnel reflection, shoreline foam, and sun glints!
		float surface_weight = clamp(fresnel * 0.62 + total_foam, 0.0, 1.0);
		EMISSION = refracted_water * (1.0 - surface_weight) + sky_reflect_color * (fresnel * 0.28 * (1.0 - total_foam));
		ALBEDO = mix(water_tint * 0.22 + sky_reflect_color * (fresnel * 0.45), foam_color, total_foam);
		ALPHA = 1.0;
		ROUGHNESS = mix(roughness_val, 0.48, total_foam);
		METALLIC = 0.06;
		SPECULAR = 0.95;
	}
}
