shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D wave_sim_tex : filter_linear, repeat_disable;
uniform vec4 wave_sim_bounds = vec4(0.0, 0.0, 0.01, 0.01);
uniform float use_wave_sim = 0.0;

uniform vec3 shallow_tint : source_color = vec3(0.08, 0.56, 0.54);
uniform vec3 deep_tint : source_color = vec3(0.014, 0.17, 0.18);
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.66, 0.86);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.99);

uniform vec2 flow_direction = vec2(0.35, 0.94);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.46;
uniform float wave_scale : hint_range(0.05, 4.0) = 0.82;
uniform float wave_height : hint_range(0.0, 0.25) = 0.032;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.022;
uniform float clarity : hint_range(0.05, 1.5) = 0.24;
uniform float edge_foam_width : hint_range(0.0, 2.0) = 0.42;
uniform vec3 sun_direction = vec3(0.415, 0.559, 0.718);

// Match MAX_WAVES on the map. A zero direction marks a splash.
uniform int wave_count = 0;
uniform vec4 wave_points[10]; // world position, age in seconds
uniform vec4 wave_motion[10]; // XZ heading, intensity, reserved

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = normalize(flow_direction + vec2(0.0001));
	float is_flat = smoothstep(0.35, 0.65, abs(v_world_normal.y));
	vec2 phase = swell_phase(v_world_pos.xz * wave_scale, dir, TIME * flow_speed);
	float disp = dot(sin(phase), vec2(0.30, 0.18)) * wave_height;
	if (use_wave_sim > 0.5 && is_flat > 0.5) {
		vec2 sim_uv = (v_world_pos.xz - wave_sim_bounds.xy) * wave_sim_bounds.zw;
		if (sim_uv.x > 0.005 && sim_uv.x < 0.995 && sim_uv.y > 0.005 && sim_uv.y < 0.995) {
			float sim_h = textureLod(wave_sim_tex, sim_uv, 0.0).r;
			disp += sim_h * 0.36;
		}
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

		// Real-time GPU 2D shallow-water wave simulation (Forward+ Balanced/Ultra) or 10-ring fallback (Laptop)
		float spray = 0.0;
		float sim_crest = 0.0;
		if (use_wave_sim > 0.5) {
			vec2 sim_uv = (v_world_pos.xz - wave_sim_bounds.xy) * wave_sim_bounds.zw;
			if (sim_uv.x > 0.005 && sim_uv.x < 0.995 && sim_uv.y > 0.005 && sim_uv.y < 0.995) {
				vec4 sim = textureLod(wave_sim_tex, sim_uv, 0.0);
				slope += sim.ba * 2.8;
				float steep = length(sim.ba);
				sim_crest = clamp(max(sim.r, 0.0) * 1.1 + steep * 1.8, 0.0, 1.0);
				spray += smoothstep(0.18, 0.68, sim_crest) * (0.30 + 0.60 * froth);
			}
		} else if (wave_count > 0 && mid > 0.0) {
			for (int i = 0; i < wave_count; i++) {
				vec4 origin = wave_points[i];
				vec2 offset = v_world_pos.xz - origin.xz;
				if (abs(v_world_pos.y - origin.y) > 0.45 || dot(offset, offset) > 25.0) {
					continue;
				}
				vec3 motion = wave_motion[i].xyz;
				float age = origin.w;
				float radius = length(offset);
				vec2 radial = offset / max(radius, 0.001);
				float wake = dot(motion.xy, motion.xy);
				float heading = dot(radial, motion.xy);
				float sides = 1.0 - smoothstep(0.1, 0.8, abs(heading + 0.16));
				float arc = mix(1.0, 0.12 + 0.88 * sides, wake);
				float front = radius - 0.24 - age * mix(3.4, 1.7, wake) + (eddy - 0.5) * 0.14;
				float fade = motion.z * mid * arc * (1.0 - smoothstep(0.04, 1.25, age));
				float crest = fade * (1.0 - smoothstep(0.0, 0.32, abs(front)));
				float echo = fade * (1.0 - smoothstep(0.0, 0.22, abs(front + 0.49)));
				slope += radial * (crest - echo * 0.5) * 0.26;
				spray += (crest + echo * 0.32) * (0.16 + 0.36 * froth);
			}
		}

		// Reconstruct true scene depth behind the water (Compatibility + Forward+ safe!)
		float surface_dist = -VERTEX.z;
		float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
		vec3 scene_pos = view_position(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
		float scene_dist = -scene_pos.z;
		float water_depth = max(0.0, scene_dist - surface_dist);

		// Screen-space refraction (bend the submerged riverbed/rock with ripple + wave-sim normals!)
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

			// Real sun-aligned specular sparkle across animated ripples & wave crests
			vec3 sun_dir = normalize(sun_direction);
			vec3 half_v = normalize(sun_dir + world_view);
			float ndh = max(dot(n, half_v), 0.0);
			float sun_spec = pow(ndh, 200.0) * 1.65 + pow(ndh, 32.0) * 0.18;
			water += vec3(1.0, 0.90, 0.72) * sun_spec * (0.45 + 0.55 * mid + sim_crest * 0.75);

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
