shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Procedural Star Wars blaster scorch crater:
// Starts molten white-orange in the center, cools into charred carbon soot with radial blast streaks,
// then fades away cleanly! OpenGL 3.3 Compatibility + Forward+ safe.
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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

uniform float terrain_radius = 0.0;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	if (terrain_radius > 0.0) {
		// A small view-space bias keeps shared edges together at corners.
		vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		view_pos.xyz *= 0.997;
		POSITION = PROJECTION_MATRIX * view_pos;
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (terrain_radius > 0.0) {
		vec3 q = local_point / terrain_radius;
		r = length(q);
		if (r >= 0.96) { discard; }
		p = q.xz + q.y * vec2(0.44, 0.82);
	}
	vec2 radial = p / max(r, 0.025);

	// Jagged radial blast streaks & organic soot edge
	float rays = vnoise(radial * 4.5 + vec2(seed * 3.1, r * 3.0 + seed));
	float grit = vnoise(p * 7.5 + vec2(seed * 5.7, seed * 2.3));
	float warped_r = r - (rays - 0.5) * 0.22 - (grit - 0.5) * 0.14;

	// Outer soft carbon soot halo + crisp dark crater core
	float soot = 1.0 - smoothstep(0.28, 0.88, warped_r);
	float core = 1.0 - smoothstep(0.06, 0.34, warped_r);

	// Glowing molten ember ring & white-hot center that cools down via `heat` (1.0 -> 0.0)
	float ember_mask = (1.0 - smoothstep(0.05, 0.42, warped_r)) * heat;
	float hot_center = (1.0 - smoothstep(0.0, 0.20, r)) * heat * heat;

	vec3 char_col = mix(vec3(0.04, 0.03, 0.03), vec3(0.01, 0.01, 0.01), core);
	vec3 ember_col = mix(vec3(1.0, 0.22, 0.02), vec3(1.0, 0.92, 0.65), hot_center);

	vec3 final_col = mix(char_col, ember_col * 2.2, clamp(ember_mask * 1.15, 0.0, 1.0));
	float alpha = clamp(soot * 0.92 + ember_mask * 0.65, 0.0, 1.0) * fade;
	alpha *= 1.0 - smoothstep(0.67, 0.96, r);
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = alpha;
}
