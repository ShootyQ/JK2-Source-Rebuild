shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 shallow_tint : source_color = vec3(0.08, 0.56, 0.54);
uniform vec3 deep_tint : source_color = vec3(0.014, 0.17, 0.18);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.66, 0.86);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.99);

uniform vec2 flow_direction = vec2(0.35, 0.94);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.46;
uniform float wave_scale : hint_range(0.05, 4.0) = 0.82;
uniform float wave_height : hint_range(0.0, 0.25) = 0.032;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.024;
uniform float clarity : hint_range(0.05, 1.5) = 0.24;
uniform float edge_foam_width : hint_range(0.0, 2.0) = 0.42;
uniform vec3 sun_direction = vec3(0.415, 0.559, 0.718);

// Up to 24 simultaneous real-time 3D dispersive wave trains (blaster shots, jumps, wakes, explosions!)
uniform int wave_count = 0;
uniform vec4 wave_points[24]; // xyz = world impact point, w = age (seconds)
uniform vec4 wave_motion[24]; // xy = swim heading (0 for splash), z = strength, w = wavelength/scale

uniform vec3 arc_start;
uniform vec3 arc_end;
uniform float arc_energy = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec2 swell_phase(vec2 p, vec2 dir, float t) {
	vec2 across = vec2(dir.y, -dir.x);
	return vec2(dot(p, dir) * 1.35, dot(p, dir + across) * 1.9) - t * vec2(1.1, 1.65);
}

float caustic_pattern(vec2 p, float t) {
	vec2 a = p * 1.6 + vec2(t * 0.28, -t * 0.21);
	vec2 b = p * 2.1 + vec2(-t * 0.24, t * 0.31);
	float c1 = abs(sin(a.x + sin(a.y * 1.4)) + cos(a.y + cos(a.x * 1.3)));
	float c2 = abs(sin(b.x * 1.2 - cos(b.y)) + cos(b.y * 1.1 + sin(b.x)));
	float ridge = 1.0 - clamp(min(c1, c2) * 0.65, 0.0, 1.0);
	return pow(ridge, 3.0);
}

vec3 view_position(float raw_depth, vec2 uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return view.xyz / view.w;
}

// Evaluate dispersive multi-crest wave train height & radial derivative for one impact/wake
vec2 eval_wave_train(vec3 wp, vec4 origin, vec4 motion, float organic_jitter) {
	vec2 offset = wp.xz - origin.xz;
	if (abs(wp.y - origin.y) > 0.65) {
		return vec2(0.0);
	}
	float dist_sq = dot(offset, offset);
	float max_r = 22.0;
	if (dist_sq > max_r * max_r) {
		return vec2(0.0);
	}
	float age = origin.w;
	float r = sqrt(dist_sq);
	float wake = clamp(dot(motion.xy, motion.xy), 0.0, 1.0);
	float strength = motion.z;
	float scale = max(motion.w, 0.55);

	// Directional V-wake masking for swimmers, full 360-deg wave train for shots/jumps/explosions
	float arc = 1.0;
	if (wake > 0.05 && r > 0.05) {
		vec2 radial = offset / r;
		float heading = dot(radial, normalize(motion.xy));
		float sides = 1.0 - smoothstep(0.08, 0.85, abs(heading + 0.18));
		arc = mix(1.0, 0.14 + 0.86 * sides, wake);
	}

	// Wave front expands outward; Gaussian packet carries 3-4 realistic crests & troughs!
	float speed = mix(4.2, 2.2, wake) * (0.82 + 0.18 * scale);
	float front_r = age * speed;
	float packet_w = (0.75 + 0.45 * scale) + age * 0.42;
	float dr = (r - front_r) + organic_jitter * 0.16;
	float env = exp(-(dr * dr) / max(packet_w * packet_w, 0.08));

	// Energy spreads as 1/sqrt(r) and decays smoothly over lifetime
	float spread_atten = 1.0 / (1.0 + r * 0.22);
	float life_fade = (1.0 - smoothstep(0.0, 4.2, age)) * smoothstep(0.0, 0.04, age);
	float amp = strength * arc * env * spread_atten * life_fade;

	float k = 5.4 / (0.65 + 0.35 * scale);
	float phase = dr * k;
	float h = cos(phase) * amp;
	float dh_dr = -sin(phase) * k * amp;
	return vec2(h, dh_dr);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	float is_flat = smoothstep(0.35, 0.65, abs(v_world_normal.y));
	vec2 phase = swell_phase(v_world_pos.xz * wave_scale, dir, TIME * flow_speed);
	float disp = dot(sin(phase), vec2(0.30, 0.18)) * wave_height;

	// Real 3D physical wave height bobbing on the subdivided water surface!
	if (wave_count > 0 && is_flat > 0.5) {
		float wave_h = 0.0;
		for (int i = 0; i < wave_count; i++) {
			wave_h += eval_wave_train(v_world_pos, wave_points[i], wave_motion[i], 0.0).x;
		}
		disp += clamp(wave_h, -0.45, 0.55) * 0.24;
	}
	VERTEX.y += disp * is_flat;
}

void fragment() {
	bool is_waterfall = abs(v_world_normal.y) < 0.55;
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	vec2 p = v_world_pos.xz * wave_scale;
	float footprint = length(fwidth(p));

	if (is_waterfall) {
		vec2 tangent = normalize(vec2(v_world_normal.z, -v_world_normal.x));
		vec2 fall = vec2(dot(v_world_pos.xz, tangent), v_world_pos.y + TIME * flow_speed * 9.0);
		float streak = water_noise(fall * vec2(14.0, 1.1));
		float mist = water_noise(fall * vec2(43.0, 4.0) + streak);
		ALBEDO = mix(shallow_tint, foam_color, smoothstep(0.2, 0.86, mix(streak, mist, 0.42)));
		ALPHA = 0.35 + 0.55 * streak;
	} else {
		vec2 drift = p - dir * TIME * flow_speed;
		float eddy, ripple, fine, froth;
		current_detail(drift, eddy, ripple, fine, froth);

		float detail = 1.0 - smoothstep(0.012, 0.065, footprint);
		float mid = 1.0 - smoothstep(0.055, 0.26, footprint);
		float broad = 1.0 - smoothstep(0.25, 0.9, footprint);
		vec2 across = vec2(dir.y, -dir.x);
		vec2 waves = cos(swell_phase(p, dir, TIME * flow_speed));
		vec2 slope = (dir * waves.x * 0.405 + (dir + across) * waves.y * 0.342)
				* wave_scale * wave_height * broad;
		slope += across * (eddy - 0.5) * 0.16 * broad + dir * (ripple - 0.5) * 0.26 * mid;
		slope += vec2(fine - 0.5, froth - 0.5) * 0.14 * detail;

		// Superimpose all active 3D dispersive wave trains (shots, jumps, wakes, explosions!)
		float spray = 0.0;
		float crest_boost = 0.0;
		if (wave_count > 0 && broad > 0.0) {
			float jitter = (eddy - 0.5) * 1.4 + (ripple - 0.5) * 0.5;
			for (int i = 0; i < wave_count; i++) {
				vec4 origin = wave_points[i];
				vec4 motion = wave_motion[i];
				vec2 wv = eval_wave_train(v_world_pos, origin, motion, jitter);
				if (abs(wv.x) + abs(wv.y) > 0.001) {
					vec2 offset = v_world_pos.xz - origin.xz;
					float r = max(length(offset), 0.001);
					vec2 radial = offset / r;
					slope += radial * clamp(wv.y * 0.16, -0.55, 0.55);
					float pos_crest = max(wv.x, 0.0);
					crest_boost += pos_crest;
					spray += smoothstep(0.22, 0.85, pos_crest + abs(wv.y) * 0.12) * (0.28 + 0.58 * froth);
				}
			}
		}

		// Reconstruct true scene depth behind the water (Compatibility + Forward+ safe!)
		float surface_dist = -VERTEX.z;
		float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
		vec3 scene_pos = view_position(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
		float scene_dist = -scene_pos.z;
		float water_depth = max(0.0, scene_dist - surface_dist);

		// Screen-space refraction (bend the submerged riverbed/rock with ripple + wave normals!)
		vec2 refr_offset = slope * 2.5 * refraction_strength * clamp(water_depth * 0.7, 0.0, 1.0);
		vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));

		float refr_raw_depth = textureLod(depth_texture, refr_uv, 0.0).r;
		vec3 refr_pos = view_position(refr_raw_depth, refr_uv, INV_PROJECTION_MATRIX);
		if (-refr_pos.z < surface_dist) {
			refr_uv = SCREEN_UV;
			refr_pos = scene_pos;
		}
		float refr_depth = max(0.0, -refr_pos.z - surface_dist);
		vec3 bg_col = textureLod(screen_texture, refr_uv, 0.0).rgb;

		vec3 world_view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float vertical = abs(world_view.y);
		float depth = water_depth * vertical / max(VIEW.z, 0.001);
		float path = refr_depth / max(VIEW.z, 0.001);
		float transmit = exp(-path * clarity);

		vec2 bed_pos = (INV_VIEW_MATRIX * vec4(refr_pos, 1.0)).xz * wave_scale;
		float caustic = caustic_pattern(bed_pos + slope, TIME) * mid * smoothstep(0.0, 0.25, depth);
		vec3 bed = bg_col * vec3(0.54, 0.90, 0.85) + vec3(0.20, 0.34, 0.28) * caustic;
		vec3 water = mix(deep_tint, mix(bed, shallow_tint, 0.44), transmit);

		if (world_view.y > 0.0) {
			vec3 n = normalize(vec3(-slope.x * 1.15, 1.0, -slope.y * 1.15));
			vec3 ray = reflect(-world_view, n);
			float rim = 0.28 + 0.16 * sin(ray.x * 6.0 + ray.z * 4.0);
			float sky = smoothstep(rim - 0.11, rim + 0.11, ray.y);
			vec3 canyon_refl = mix(vec3(0.32, 0.15, 0.09), vec3(0.56, 0.34, 0.20), clamp(ray.y * 2.5, 0.0, 1.0));
			vec3 sky_refl = mix(vec3(0.76, 0.64, 0.52), sky_reflect_color, smoothstep(0.05, 0.55, ray.y));
			vec3 environment = mix(canyon_refl, sky_refl, sky);
			float fresnel = pow(1.0 - clamp(dot(n, world_view), 0.0, 1.0), 3.4);
			water = mix(water, environment, 0.06 + 0.56 * fresnel);

			// Real sun-aligned specular sparkle across animated ripples & rolling wave crests
			vec3 sun_dir = normalize(sun_direction);
			vec3 half_v = normalize(sun_dir + world_view);
			float ndh = max(dot(n, half_v), 0.0);
			float sun_spec = pow(ndh, 200.0) * 1.65 + pow(ndh, 32.0) * 0.18;
			water += vec3(1.0, 0.90, 0.72) * sun_spec * (0.45 + 0.55 * mid + min(crest_boost, 1.0) * 0.85);

			if (arc_energy > 0.0) {
				vec3 a = arc_start - v_world_pos;
				vec3 d = arc_end - arc_start;
				vec3 across_arc = d - ray * dot(d, ray);
				float t = clamp(-dot(a, across_arc) / max(dot(across_arc, across_arc), 0.0001), 0.0, 1.0);
				vec3 q = a + d * t;
				float along = clamp(dot(q, ray), 0.0, 14.0);
				float gap = length(q - ray * along);
				water += vec3(0.28, 0.58, 1.0) * arc_energy * (1.0 - smoothstep(0.0, 0.24 + along * 0.08, gap));
			}
			float glint = smoothstep(0.055, 0.20, dot(slope, dir));
			water += vec3(0.16, 0.22, 0.24) * glint * (0.3 + 0.7 * eddy);
		} else {
			float window = smoothstep(0.52, 0.78, vertical + dot(world_view.xz, slope));
			vec3 underside = mix(deep_tint, shallow_tint, 0.48 + dot(slope, dir));
			water = mix(underside, bg_col, window * 0.82);
		}

		float lap = sin(depth * 19.0 - TIME * 2.3 + eddy * 6.0) * 0.035 * broad;
		float shallow_d = max(0.0, depth + lap * 0.55);
		float edge_fade = smoothstep(0.0, 0.14, shallow_d);
		float bank = (1.0 - smoothstep(0.0, max(edge_foam_width, 0.001), depth + lap)) * smoothstep(0.008, 0.06, shallow_d);
		float churn = (eddy - 0.5) * broad + (ripple - 0.5) * mid + (froth - 0.5) * detail;
		float foam = bank * smoothstep(0.16, 0.78, churn) * 0.68;
		ALBEDO = mix(water, foam_color, min(0.88, foam + spray));
		ALPHA = mix(0.04, 1.0, edge_fade);
	}
}
