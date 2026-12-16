shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Organic broken-crest expanding water impact waves (domain-warped multi-crest ripples, NOT plain circles!)
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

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

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Domain-warp radius with animated organic water turbulence so waves aren't geometric circles
	float n_ang = vnoise(vec2(ang * 3.2 + seed * 4.1, r * 3.5 - progress * 2.2));
	float n_fine = vnoise(p * 6.5 + vec2(seed * 2.7, -progress * 3.4));
	float wr = r + (n_ang - 0.5) * 0.11 + (n_fine - 0.5) * 0.06;

	// 3 dispersive organic wave crests (leading crest + secondary + trailing capillary ripple)
	float c1_r = mix(0.10, 0.86, pow(progress, 0.72));
	float c2_r = mix(0.06, 0.64, pow(progress, 0.82));
	float c3_r = mix(0.03, 0.42, pow(progress, 0.90));

	float w1 = exp(-pow((wr - c1_r) * 18.0, 2.0));
	float w2 = exp(-pow((wr - c2_r) * 20.0, 2.0)) * 0.72;
	float w3 = exp(-pow((wr - c3_r) * 24.0, 2.0)) * 0.45;

	// Break up foam patches organically along each crest (patchy sunlit foam, not solid rings!)
	float foam_break = smoothstep(0.28, 0.78, n_ang * 0.55 + n_fine * 0.45);
	float foam_center = (1.0 - smoothstep(0.02, 0.34, wr)) * (1.0 - smoothstep(0.0, 0.55, progress)) * (0.45 + 0.55 * n_fine);

	float wave_mask = clamp((w1 + w2 + w3) * (0.35 + 0.85 * foam_break) + foam_center, 0.0, 1.0);
	float env_fade = (1.0 - smoothstep(0.35, 1.0, progress)) * (1.0 - smoothstep(0.76, 0.98, r));

	vec3 col = mix(vec3(0.32, 0.78, 0.86), vec3(0.92, 0.99, 1.0), clamp(foam_break + foam_center * 0.6, 0.0, 1.0));
	float a = clamp(wave_mask * env_fade * 0.82, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
