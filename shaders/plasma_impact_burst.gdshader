shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Cinema-grade Star Wars blaster plasma impact starburst (white-hot core + jagged plasma rays + shock ring)
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform vec3 burst_color : source_color = vec3(1.0, 0.45, 0.12);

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

void vertex() {
	vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sx.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sx.z, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Jagged asymmetric Star Wars plasma rays shooting outward
	float ray_n1 = vnoise(vec2(ang * 5.0 + seed * 3.7, r * 2.5 - progress * 4.0));
	float ray_n2 = vnoise(vec2(ang * 11.0 - seed * 2.1, r * 4.0 - progress * 6.0));
	float spikes = pow(clamp(ray_n1 * 0.6 + ray_n2 * 0.4, 0.0, 1.0), 1.7);

	// Blinding white-hot center that collapses fast
	float core_r = mix(0.32, 0.08, progress);
	float core = exp(-r * r / max(core_r * core_r, 0.002)) * (1.0 - progress * 0.85);

	// Jagged plasma rays flaring outward
	float ray_reach = mix(0.28, 0.98, pow(progress, 0.55));
	float rays = (1.0 - smoothstep(0.05, ray_reach, r - spikes * 0.36)) * spikes * (1.0 - progress);

	// Fast expanding fiery shock ring
	float ring_r = mix(0.14, 0.88, pow(progress, 0.65));
	float ring = exp(-pow((r - ring_r) * 14.0, 2.0)) * (1.0 - progress) * (0.55 + 0.45 * ray_n1);

	vec3 col = vec3(1.0, 0.97, 0.86) * core * 2.6
		+ mix(burst_color, vec3(1.0, 0.82, 0.35), spikes) * rays * 2.0
		+ burst_color * ring * 1.4;

	float alpha = clamp((core + rays * 0.95 + ring * 0.75) * (1.0 - smoothstep(0.85, 1.0, r)), 0.0, 1.0);
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
