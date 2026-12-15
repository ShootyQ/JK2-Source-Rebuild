shader_type sky;

// Realistic Star Wars Desert Oasis sky with drifting multi-layer sunlit clouds,
// deep desert-cobalt zenith, warm golden horizon haze, and crisp glowing twin desert suns!

uniform vec3 zenith_color : source_color = vec3(0.08, 0.24, 0.56);
uniform vec3 mid_sky_color : source_color = vec3(0.28, 0.52, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.88, 0.70, 0.52);
uniform vec3 ground_color : source_color = vec3(0.32, 0.22, 0.16);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 cloud_shadow_color : source_color = vec3(0.48, 0.46, 0.56);
uniform float cloud_speed = 0.012;
uniform float cloud_coverage : hint_range(0.2, 0.8) = 0.48;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += vnoise(p) * amp;
		p = rot * p * 2.08 + vec2(1.7, 3.1);
		amp *= 0.50;
	}
	return v;
}

void sky() {
	vec3 rd = normalize(EYEDIR);
	float elev = clamp(rd.y, 0.0, 1.0);

	// 1. Rich three-stop atmospheric desert sky gradient
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.34, elev));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.22, 0.88, elev));
	if (rd.y < 0.0) {
		sky_col = mix(horizon_color * 0.72, ground_color, smoothstep(0.0, -0.25, rd.y));
	}

	// 2. Primary desert sun + subtle golden atmospheric halo + distant smaller Tatooine twin sun!
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_dot = max(dot(rd, sun_dir), 0.0);
	float sun_disc = smoothstep(0.9982, 0.9994, sun_dot);
	float sun_halo = pow(sun_dot, 18.0) * 0.42 + pow(sun_dot, 3.5) * 0.14;
	sky_col += vec3(1.0, 0.86, 0.62) * sun_halo;
	sky_col = mix(sky_col, vec3(1.35, 1.25, 1.05), sun_disc);

	// Smaller pale-amber secondary twin sun offset slightly lower & to the right
	vec3 sun2_dir = normalize(sun_dir + vec3(0.14, -0.09, 0.08));
	float sun2_dot = max(dot(rd, sun2_dir), 0.0);
	float sun2_disc = smoothstep(0.9991, 0.9997, sun2_dot);
	sky_col += vec3(1.0, 0.72, 0.48) * pow(sun2_dot, 45.0) * 0.25;
	sky_col = mix(sky_col, vec3(1.25, 0.96, 0.74), sun2_disc * 0.85);

	// 3. Drifting multi-layer desert clouds (soft cumulus + high wispy cirrus!)
	if (rd.y > 0.025) {
		vec2 cloud_uv = rd.xz / (rd.y + 0.16);
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.38);

		// Main sunlit desert cumulus layer
		float c_base = fbm(cloud_uv * 0.42 + drift);
		float c_detail = fbm(cloud_uv * 1.15 + drift * 1.45 + vec2(4.2, -2.1));
		float density = smoothstep(1.0 - cloud_coverage, 0.84, c_base * 0.75 + c_detail * 0.25);

		// Self-shadowing toward the sun so clouds have real 3D puffy volume!
		vec2 sun_step = normalize(sun_dir.xz + vec2(0.0001)) * 0.14;
		float c_sun = fbm((cloud_uv + sun_step) * 0.42 + drift);
		float lit = clamp(0.62 + (c_base - c_sun) * 3.2 + pow(sun_dot, 6.0) * 0.45, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, lit);
		// Warm golden silver-lining near the sun
		cloud_col += vec3(1.0, 0.82, 0.52) * pow(sun_dot, 10.0) * 0.42;

		// High wispy cirrus streaks
		float cirrus = smoothstep(0.56, 0.82, fbm(cloud_uv * vec2(0.28, 0.95) + drift * 0.65)) * 0.32;

		// Fade clouds gently into the horizon haze so there's zero hard cutoff
		float horiz_fade = smoothstep(0.03, 0.24, rd.y);
		sky_col = mix(sky_col, mix(cloud_lit_color, horizon_color, 0.35), cirrus * horiz_fade);
		sky_col = mix(sky_col, cloud_col, density * horiz_fade * 0.86);
	}

	COLOR = sky_col;
}
