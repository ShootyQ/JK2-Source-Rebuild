shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Expanding foamy water splash ripple ring when a blaster bolt hits an oasis pool!
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring_r = mix(0.12, 0.88, progress);
	float ring_w = mix(0.14, 0.06, progress);
	float ring1 = 1.0 - smoothstep(0.0, ring_w, abs(r - ring_r));
	float ring2 = (1.0 - smoothstep(0.0, ring_w * 0.8, abs(r - ring_r * 0.62))) * 0.55;
	float fade = (1.0 - progress) * (1.0 - smoothstep(0.75, 1.0, r));
	float a = clamp((ring1 + ring2) * fade * 0.85, 0.0, 1.0);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = vec3(0.75, 0.96, 1.0);
	ALPHA = a;
}
