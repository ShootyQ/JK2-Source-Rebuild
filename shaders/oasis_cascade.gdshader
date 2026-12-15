shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/oasis_noise.gdshaderinc"

void vertex() {
	float phase = 29.0 * UV.y - TIME * 11.0 + UV2.x * 4.0;
	VERTEX.x += UV.y * (0.09 * sin(phase) + 0.055 * sin(phase * 2.3 + UV.x * 3.0));
	VERTEX.z += 0.08 * sin(phase + UV.x * 5.0);
}

void fragment() {
	float jet = UV2.x;
	float age = UV.y - TIME * (0.39 + jet * 0.017);
	float x = (UV.x - 0.5) * UV2.y;
	float swirl = water_noise(vec2(x * 6.0 + jet, age * 19.0));
	float lane = x + jet * 5.7 + (swirl - 0.5) * (0.04 + UV.y * 0.08);
	float body = water_noise(vec2(lane * 12.0, age * 8.0));
	float threads = water_noise(vec2(lane * 58.0, age * 26.0));
	float flecks = water_noise(vec2(lane * 115.0, age * 106.0));
	float density = body * 0.48 + threads * 0.35 + flecks * 0.17;
	float edge = abs(UV.x * 2.0 - 1.0) + (swirl - 0.5) * 0.44;
	float veil = 1.0 - smoothstep(0.38, 1.0, edge);
	float breakup = smoothstep(0.08 + UV.y * 0.16, 0.55, density);
	float foam = smoothstep(0.32, 0.79, density + 0.06 * UV.y + 0.13 * smoothstep(0.84, 1.0, UV.y));
	ALBEDO = mix(vec3(0.065, 0.32, 0.35), vec3(0.94, 0.99, 1.0), foam);
	ALPHA = veil * breakup * (0.61 + foam * 0.34);
}
