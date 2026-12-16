shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Soft camera-facing wispy smoke / steam puff (zero blocky sphere edges!)
// Works cleanly on OpenGL 3.3 Compatibility + Forward+.
varying vec4 v_color;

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
	v_color = COLOR;
	// Camera-facing billboard preserving per-particle scale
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

	// Soft animated swirling fBM cloud wisp
	vec2 drift = vec2(TIME * 0.18, -TIME * 0.35);
	float n1 = vnoise(UV * 3.8 + drift);
	float n2 = vnoise(UV * 7.6 - drift * 1.4);
	float cloud = n1 * 0.65 + n2 * 0.35;

	float radial = 1.0 - smoothstep(0.12, 0.96, r + (cloud - 0.5) * 0.42);
	float alpha = radial * radial * v_color.a;
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = v_color.rgb * mix(0.82, 1.08, cloud);
	ALPHA = alpha;
}
