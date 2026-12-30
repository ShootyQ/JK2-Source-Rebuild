shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

void vertex() {
	float phase = 26.0 * UV.y - TIME * 10.5 + UV2.x * 4.0;
	VERTEX.x += UV.y * (0.08 * sin(phase) + 0.045 * sin(phase * 2.2 + UV.x * 3.0));
	VERTEX.z += 0.07 * sin(phase + UV.x * 4.5) * smoothstep(0.05, 0.35, UV.y);
}

void fragment() {
	float jet = UV2.x;
	// _make_cascade() already spaces UV.y in equal gravity time steps (y = h*(1 - t^2)),
	// so a constant UV.y scroll speed produces true downward gravitational acceleration!
	float drop_t = UV.y;
	float age = drop_t - TIME * (0.42 + jet * 0.018);
	float x = (UV.x - 0.5) * UV2.y;

	float swirl = water_noise(vec2(x * 5.5 + jet, age * 16.0));
	float lane = x + jet * 5.7 + (swirl - 0.5) * (0.03 + drop_t * 0.09);
	float body = water_noise(vec2(lane * 11.0, age * 7.5));
	float threads = water_noise(vec2(lane * 52.0, age * 24.0));
	float flecks = water_noise(vec2(lane * 110.0, age * 96.0));
	float density = body * 0.48 + threads * 0.34 + flecks * 0.18;

	// Soft irregular outer veil edges
	float edge = abs(UV.x * 2.0 - 1.0) + (swirl - 0.5) * 0.42;
	float veil = 1.0 - smoothstep(0.36, 1.0, edge);
	float lip_solid = 1.0 - smoothstep(0.0, 0.16, drop_t);
	float breakup = mix(smoothstep(0.10 + drop_t * 0.18, 0.56, density), 1.0, lip_solid * 0.60);

	// Aerated foam increases naturally as the falling sheet accelerates & plunges into the basin
	float aeration = smoothstep(0.18, 0.88, drop_t) * 0.22 + smoothstep(0.76, 1.0, drop_t) * 0.30;
	float foam = smoothstep(0.42, 0.86, density + aeration);

	// Screen-space refraction: bend the wet dark cliff behind clear falling water!
	vec2 refr_offset = vec2((swirl - 0.5) * 0.018, (threads - 0.5) * 0.014) * (1.0 - foam * 0.7);
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));
	vec3 behind = textureLod(screen_texture, refr_uv, 0.0).rgb;

	// Subtle tumbling surface normal
	vec3 n_perturb = normalize(vec3((body - 0.5) * 0.32, (threads - 0.5) * 0.18, 1.0));
	NORMAL = normalize(mix(NORMAL, n_perturb, 0.30));

	// Lit PBR water: receives real canyon shadows instead of glowing neon white!
	vec3 clear_tint = vec3(0.06, 0.36, 0.38);
	vec3 foam_tint = vec3(0.88, 0.94, 0.96);
	ALBEDO = mix(clear_tint, foam_tint, foam);
	EMISSION = behind * (1.0 - foam) * 0.62;
	METALLIC = 0.0;
	SPECULAR = mix(0.35, 0.14, foam);
	ROUGHNESS = mix(0.10, 0.64, foam);
	ALPHA = veil * breakup * (0.56 + foam * 0.38);
}
