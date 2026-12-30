shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D wave_sim_tex : filter_linear, repeat_disable;
uniform vec4 wave_sim_bounds = vec4(0.0, 0.0, 0.01, 0.01);
uniform float use_wave_sim = 0.0;

uniform vec3 shallow_tint : source_color = vec3(0.05, 0.38, 0.37);
uniform vec3 deep_tint : source_color = vec3(0.008, 0.09, 0.12);
uniform vec3 foam_color : source_color = vec3(0.88, 0.94, 0.96);

uniform vec2 flow_direction = vec2(0.35, 0.94);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.42;
uniform float wave_scale : hint_range(0.05, 4.0) = 0.78;
uniform float wave_height : hint_range(0.0, 0.25) = 0.025;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.018;
uniform float clarity : hint_range(0.05, 1.5) = 0.34;
uniform float edge_foam_width : hint_range(0.0, 2.0) = 0.38;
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
	float disp = dot(sin(phase), vec2(0.28, 0.16)) * wave_height;
	if (use_wave_sim > 0.5 && is_flat > 0.5) {
		vec2 sim_uv = (v_world_pos.xz - wave_sim_bounds.xy) * wave_sim_bounds.zw;
		if (sim_uv.x > 0.005 && sim_uv.x < 0.995 && sim_uv.y > 0.005 && sim_uv.y < 0.995) {
			float sim_h = textureLod(wave_sim_tex, sim_uv, 0.0).r;
			disp += sim_h * 0.34;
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
		float foam_v = smoothstep(0.26, 0.86, mix(streak, mist, 0.42));
		vec2 refr_uv = clamp(SCREEN_UV + vec2(streak - 0.5, mist - 0.5) * 0.018, vec2(0.002), vec2(0.998));
		vec3 behind = textureLod(screen_texture, refr_uv, 0.0).rgb;
		ALBEDO = mix(shallow_tint * 0.7, foam_color, foam_v);
		EMISSION = behind * (1.0 - foam_v) * 0.45;
		ROUGHNESS = mix(0.12, 0.55, foam_v);
		SPECULAR = 0.35;
		ALPHA = 0.35 + 0.55 * streak;
	} else {
		vec2 drift = p - dir * TIME * flow_speed;
		float eddy, ripple, fine, froth;
		current_detail(drift, eddy, ripple, fine, froth);

		// Anti-aliased, calm oasis ripple slopes (gentle 3-8 deg tilt, zero choppy zebra paint!)
		float detail = 1.0 - smoothstep(0.012, 0.065, footprint);
		float mid = 1.0 - smoothstep(0.055, 0.26, footprint);
		float broad = 1.0 - smoothstep(0.25, 0.9, footprint);
		vec2 across = vec2(dir.y, -dir.x);
		vec2 waves = cos(swell_phase(p, dir, TIME * flow_speed));
		vec2 slope = (dir * waves.x * 0.36 + (dir + across) * waves.y * 0.30)
				* wave_scale * wave_height * broad;
		slope += across * (eddy - 0.5) * 0.14 * broad + dir * (ripple - 0.5) * 0.22 * mid;
		slope += vec2(fine - 0.5, froth - 0.5) * 0.12 * detail;

		// Real-time GPU 2D shallow-water wave simulation (Forward+ Balanced/Ultra) or 10-ring fallback (Laptop)
		float spray = 0.0;
		if (use_wave_sim > 0.5) {
			vec2 sim_uv = (v_world_pos.xz - wave_sim_bounds.xy) * wave_sim_bounds.zw;
			if (sim_uv.x > 0.005 && sim_uv.x < 0.995 && sim_uv.y > 0.005 && sim_uv.y < 0.995) {
				vec4 sim = textureLod(wave_sim_tex, sim_uv, 0.0);
				// Add simulated wave slopes for realistic wall-bouncing ripples & sun reflections
				slope += sim.ba * 1.85;
				float wave_steep = length(sim.ba);
				float crest_foam = smoothstep(0.14, 0.62, max(sim.r, 0.0) * 0.9 + wave_steep * 1.55);
				spray += crest_foam * (0.28 + 0.58 * froth);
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
				slope += radial * (crest - echo * 0.5) * 0.28;
				spray += (crest + echo * 0.32) * (0.16 + 0.36 * froth);
			}
		}

		// Reconstruct true scene depth behind the water (Compatibility + Forward+ safe!)
		float surface_dist = -VERTEX.z;
		float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
		vec3 scene_pos = view_position(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
		float scene_dist = -scene_pos.z;
		float water_depth = max(0.0, scene_dist - surface_dist);

		// Screen-space refraction (bend the submerged riverbed/rock with gentle ripple normals!)
		vec2 refr_offset = slope * 2.0 * refraction_strength * clamp(water_depth * 0.75, 0.0, 1.0);
		vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));

		// Prevent foreground objects (weapons/players) from bleeding into refraction
		float refr_raw_depth = textureLod(depth_texture, refr_uv, 0.0).r;
		vec3 refr_pos = view_position(refr_raw_depth, refr_uv, INV_PROJECTION_MATRIX);
		if (-refr_pos.z < surface_dist) {
			refr_uv = SCREEN_UV;
			refr_pos = scene_pos;
		}
		float refr_depth = max(0.0, -refr_pos.z - surface_dist);
		vec3 bg_col = textureLod(screen_texture, refr_uv, 0.0).rgb;

		// Beer-Lambert optical absorption along viewing path
		vec3 world_view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float vertical = abs(world_view.y);
		float depth = water_depth * vertical / max(VIEW.z, 0.001);
		float path = refr_depth / max(VIEW.z, 0.001);
		float transmit = exp(-path * clarity);

		// World-anchored animated underwater caustics (modulated by riverbed brightness!)
		vec2 bed_pos = (INV_VIEW_MATRIX * vec4(refr_pos, 1.0)).xz * wave_scale;
		float bed_luma = clamp(dot(bg_col, vec3(0.299, 0.587, 0.114)) * 2.2, 0.08, 1.0);
		float caustic = caustic_pattern(bed_pos + slope, TIME) * mid * smoothstep(0.0, 0.25, depth) * bed_luma;
		vec3 bed = bg_col * mix(vec3(0.42, 0.84, 0.80), vec3(0.92, 0.98, 0.96), clamp(transmit, 0.0, 1.0))
				+ vec3(0.14, 0.26, 0.22) * caustic;

		// Shoreline foam & gentle wave-lap feathering
		float lap = sin(depth * 19.0 - TIME * 2.3 + eddy * 6.0) * 0.032 * broad;
		float shallow_d = max(0.0, depth + lap * 0.55);
		float edge_fade = smoothstep(0.0, 0.13, shallow_d);
		float bank = (1.0 - smoothstep(0.0, max(edge_foam_width, 0.001), depth + lap)) * smoothstep(0.008, 0.06, shallow_d);
		float churn = (eddy - 0.5) * broad + (ripple - 0.5) * mid + (froth - 0.5) * detail;
		float foam = min(0.86, bank * smoothstep(0.18, 0.78, churn) * 0.62 + spray);

		// Gentle realistic water normal (0.34 scale -> silky ripples that catch natural sky & sun!)
		vec3 n_world = normalize(vec3(-slope.x * 0.34, 1.0, -slope.y * 0.34));
		NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

		if (world_view.y > 0.0) {
			float ndv = clamp(dot(n_world, world_view), 0.0, 1.0);
			// Physical water Fresnel (IOR 1.33 -> F0 = 0.02)
			float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);

			// Real lit water volume scatter + shoreline foam (receives real canyon & bridge shadows!)
			vec3 volume_col = mix(deep_tint, shallow_tint, clamp(transmit * 0.85, 0.0, 1.0));
			float scatter_weight = clamp(1.0 - transmit * 0.55, 0.22, 1.0);
			ALBEDO = mix(volume_col * scatter_weight, foam_color, foam);

			// Already-shadowed refracted riverbed passes cleanly through with Beer-Lambert transmission
			vec3 emission_col = bed * transmit * (1.0 - fresnel * 0.85) * (1.0 - foam);

			// Lightning arc reflection across water
			if (arc_energy > 0.0) {
				vec3 ray = reflect(-world_view, n_world);
				vec3 a = arc_start - v_world_pos;
				vec3 d = arc_end - arc_start;
				vec3 across_arc = d - ray * dot(d, ray);
				float t = clamp(-dot(a, across_arc) / max(dot(across_arc, across_arc), 0.0001), 0.0, 1.0);
				vec3 q = a + d * t;
				float along = clamp(dot(q, ray), 0.0, 14.0);
				float gap = length(q - ray * along);
				emission_col += vec3(0.28, 0.58, 1.0) * arc_energy * (1.0 - smoothstep(0.0, 0.24 + along * 0.08, gap));
			}

			EMISSION = emission_col;
			METALLIC = 0.0;
			// Physical water specular (IOR 1.33 = 0.30 in Godot PBR; avoids chrome/mirror washout!)
			SPECULAR = mix(0.32, 0.14, foam);
			ROUGHNESS = mix(0.085 + 0.04 * (1.0 - mid), 0.62, foam);
		} else {
			// Underwater Snell's window looking up through the surface
			float window = smoothstep(0.52, 0.78, vertical + dot(world_view.xz, slope));
			vec3 underside = mix(deep_tint, shallow_tint, 0.48 + dot(slope, dir));
			ALBEDO = mix(underside, foam_color, foam * 0.4);
			EMISSION = bg_col * window * 0.78;
			ROUGHNESS = 0.14;
			SPECULAR = 0.30;
		}
		ALPHA = mix(0.04, 1.0, edge_fade);
	}
}
