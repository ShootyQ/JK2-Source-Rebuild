float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float water_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), f.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + vec2(1)), f.x), f.y);
}

// Broad eddies carry smaller ripples and flecks along the same current.
void current_detail(vec2 drift, out float eddy, out float ripple, out float fine, out float froth) {
	eddy = water_noise(drift * 1.4);
	ripple = water_noise(drift * vec2(5.0, 2.0) + eddy * 2.4);
	fine = water_noise(drift * vec2(9.0, 21.0) + ripple * 2.0);
	froth = water_noise(drift * 28.0 + fine * 1.5);
}
