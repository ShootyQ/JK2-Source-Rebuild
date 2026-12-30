shader_type sky;

// Realistic Desert Oasis sky with seamless 512x512 FastNoiseLite cloud textures:
// - Deep desert-cobalt zenith blending into warm golden-amber horizon
// - Soft, feathery, domain-warped cumulus + high wispy cirrus clouds (zero triangles or grid lines!)
// - Directional sun self-shadowing, warm silver-lining, and twin desert suns

uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

uniform vec3 zenith_color : source_color = vec3(0.07, 0.23, 0.56);
uniform vec3 mid_sky_color : source_color = vec3(0.24, 0.50, 0.80);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.72, 0.50);
uniform vec3 ground_color : source_color = vec3(0.32, 0.22, 0.16);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.96, 0.90);
uniform vec3 cloud_shadow_color : source_color = vec3(0.48, 0.55, 0.70);
uniform float cloud_speed = 0.004;
uniform float cloud_coverage : hint_range(0.15, 0.85) = 0.46;

float sample_clouds(vec2 uv, vec2 drift) {
	vec2 p = uv * 0.14 + drift;
	float w1 = texture(detail_tex, p * 1.45 + vec2(0.17, 0.31)).r - 0.5;
	float w2 = texture(detail_tex, p * 1.45 + vec2(0.63, 0.11)).r - 0.5;
	vec2 warped = p + vec2(w1, w2) * 0.12;
	float base = texture(cloud_tex, warped).r;
	float fine = texture(detail_tex, warped * 2.6 + drift * 0.7).r;
	float billow = clamp(base * 0.76 + fine * 0.24, 0.0, 1.0);
	return billow;
}

void sky() {
	vec3 rd = normalize(EYEDIR);
	float elev = clamp(rd.y, 0.0, 1.0);

	// 1. Desert sky gradient
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.32, elev));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.22, 0.88, elev));
	if (rd.y < 0.0) {
		sky_col = mix(ground_color, horizon_color, smoothstep(-0.25, 0.0, rd.y));
	}

	// 2. Primary desert sun + warm halo + secondary Tatooine twin sun
	vec3 sun_dir = normalize(LIGHT0_DIRECTION);
	float sun_dot = max(dot(rd, sun_dir), 0.0);
	float sun_disc = smoothstep(0.9984, 0.9994, sun_dot);
	float sun_halo = pow(sun_dot, 64.0) * 0.24 + pow(sun_dot, 10.0) * 0.04;
	sky_col += vec3(1.0, 0.86, 0.62) * sun_halo;
	sky_col = mix(sky_col, vec3(1.45, 1.32, 1.12), sun_disc);

	vec3 sun2_dir = normalize(sun_dir + vec3(0.14, -0.09, 0.08));
	float sun2_dot = max(dot(rd, sun2_dir), 0.0);
	float sun2_disc = smoothstep(0.9991, 0.9997, sun2_dot);
	sky_col += vec3(1.0, 0.72, 0.48) * pow(sun2_dot, 90.0) * 0.12;
	sky_col = mix(sky_col, vec3(1.30, 0.98, 0.76), sun2_disc * 0.85);

	// 3. Soft realistic texture-driven cumulus & high cirrus clouds
	if (rd.y > 0.025) {
		vec2 cloud_uv = rd.xz / (rd.y + 0.24);
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);

		float c0 = sample_clouds(cloud_uv, drift);
		float lo = 1.0 - cloud_coverage;
		float density = smoothstep(lo, lo + 0.34, c0);

		// Directional sun lighting across cloud puffs
		vec2 sun_step = normalize(sun_dir.xz + vec2(0.0001)) * 0.22;
		float c_sun = sample_clouds(cloud_uv + sun_step, drift);
		float lit = clamp(0.62 + (c0 - c_sun) * 3.6 + pow(sun_dot, 5.0) * 0.32, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, lit);
		// Warm golden silver-lining near the sun
		cloud_col += vec3(1.0, 0.86, 0.60) * pow(sun_dot, 12.0) * (1.0 - density * 0.5) * 0.45;

		// High delicate wispy cirrus
		float cirrus_raw = texture(detail_tex, cloud_uv * vec2(0.05, 0.13) + drift * 0.5).r;
		float cirrus = smoothstep(0.58, 0.86, cirrus_raw) * 0.22;

		float horiz_fade = smoothstep(0.03, 0.26, rd.y);
		sky_col = mix(sky_col, mix(cloud_lit_color, horizon_color, 0.28), cirrus * horiz_fade);
		sky_col = mix(sky_col, cloud_col, density * horiz_fade * 0.90);
	}

	COLOR = sky_col;
}
