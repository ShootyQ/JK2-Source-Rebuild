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
	// Gravity-accelerated drop: glossy sheet at the top lip, stretching faster into ribbons & spray below.
	float drop_t = UV.y;
	float speed = mix(0.32, 0.88, drop_t * drop_t);
	float age = drop_t - TIME * (speed + jet * 0.015);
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
	float lip_solid = 1.0 - smoothstep(0.0, 0.18, drop_t);
	float breakup = mix(smoothstep(0.10 + drop_t * 0.18, 0.56, density), 1.0, lip_solid * 0.65);

	// Aerated foam increases naturally as the falling sheet accelerates & plunges into the basin
	float aeration = smoothstep(0.16, 0.88, drop_t) * 0.24 + smoothstep(0.76, 1.0, drop_t) * 0.32;
	float foam = smoothstep(0.42, 0.86, density + aeration);

	// Real screen-space refraction: bend the wet dark cliff behind clear falling water!
	vec2 refr_offset = vec2((swirl - 0.5) * 0.022, (threads - 0.5) * 0.018) * (1.0 - foam * 0.7);
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));
	vec3 behind = textureLod(screen_texture, refr_uv, 0.0).rgb;

	// Perturb normal slightly for tumbling specular glints
	vec3 n_perturb = normalize(vec3((body - 0.5) * 0.65, (threads - 0.5) * 0.35, 1.0));
	NORMAL = normalize(mix(NORMAL, n_perturb, 0.42));

	// Lit PBR water: receives real canyon shadows instead of glowing neon white!
	vec3 clear_tint = vec3(0.08, 0.42, 0.44);
	vec3 foam_tint = vec3(0.90, 0.96, 0.98);
	ALBEDO = mix(clear_tint, foam_tint, foam);
	// Refracted wet rock passes through clear ribbons; subtle fresnel rim-sheen catches skylight
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	EMISSION = behind * (1.0 - foam) * 0.72 + vec3(0.16, 0.24, 0.28) * fresnel * (1.0 - foam * 0.5);
	METALLIC = 0.0;
	SPECULAR = mix(0.92, 0.22, foam);
	ROUGHNESS = mix(0.07, 0.62, foam);
	ALPHA = veil * breakup * (0.58 + foam * 0.38);
}
