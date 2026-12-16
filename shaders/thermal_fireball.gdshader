shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

// Boiling turbulent Star Wars Thermal Detonator fireball:
// Animated 3D noise vertex displacement + blackbody temperature ramp + organic erosion.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

varying vec3 v_local_pos;
varying float v_noise;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash3(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 3; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(1.7, -2.3, 0.9);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec3 n_pos = VERTEX * 2.4 + vec3(seed, -progress * 3.8, seed * 0.7);
	float n = fbm3(n_pos);
	// Boil outward organically as explosion expands
	float disp = (n - 0.35) * (0.28 + progress * 0.42);
	VERTEX += NORMAL * disp;
	v_local_pos = VERTEX;
	v_noise = n;
}

void fragment() {
	vec3 p = v_local_pos * 3.4 + vec3(seed * 1.3, -progress * 5.2, seed * 0.5);
	float turb = fbm3(p);
	float detail = noise3(p * 2.6 + vec3(0.0, -progress * 7.0, 0.0));
	float heat_noise = mix(turb, detail, 0.35);

	// Fresnel makes the outer billowing edges cooler/darker while inner cracks burn white-hot!
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.4);

	// Temperature cools from blinding white-hot flash (progress=0) to crimson & charred soot (progress=1)
	float temp = (1.18 - progress * 1.15) + (heat_noise - 0.48) * 0.85 - fres * 0.38;

	// Organic erosion cutout as the fireball dissipates
	float erode_thresh = smoothstep(0.32, 0.98, progress) * 0.88;
	float alpha = smoothstep(erode_thresh - 0.14, erode_thresh + 0.16, heat_noise + (1.0 - progress) * 0.38);
	alpha *= (1.0 - smoothstep(0.76, 1.0, progress));
	if (alpha < 0.02) {
		discard;
	}

	// Blackbody fire palette: charred soot -> deep crimson -> searing orange -> incandescent yellow -> white-blue core
	vec3 col_soot = vec3(0.08, 0.06, 0.05);
	vec3 col_red = vec3(0.95, 0.18, 0.02);
	vec3 col_orange = vec3(1.0, 0.54, 0.08);
	vec3 col_yellow = vec3(1.0, 0.90, 0.48);
	vec3 col_white = vec3(1.0, 0.98, 0.95);

	vec3 col = col_soot;
	col = mix(col, col_red, smoothstep(0.05, 0.28, temp));
	col = mix(col, col_orange, smoothstep(0.28, 0.54, temp));
	col = mix(col, col_yellow, smoothstep(0.54, 0.80, temp));
	col = mix(col, col_white, smoothstep(0.80, 1.05, temp));

	// Extra HDR-style brightness punch in the initial flash
	float flash_boost = 1.0 + (1.0 - smoothstep(0.0, 0.25, progress)) * 1.4;
	ALBEDO = col * flash_boost;
	ALPHA = clamp(alpha, 0.0, 0.96);
}
