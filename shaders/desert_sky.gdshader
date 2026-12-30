shader_type sky;

// Photorealistic Desert Oasis sky:
// - Deep desert-cobalt zenith blending into warm golden-amber horizon
// - Domain-warped gradient Perlin cumulus & high wispy cirrus clouds (zero grid lines or triangles!)
// - Real sun silver-lining & soft self-shadowed cloud undersides + twin Tatooine suns

uniform vec3 zenith_color : source_color = vec3(0.07, 0.23, 0.56);
uniform vec3 mid_sky_color : source_color = vec3(0.24, 0.50, 0.80);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.72, 0.50);
uniform vec3 ground_color : source_color = vec3(0.32, 0.22, 0.16);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.96, 0.89);
uniform vec3 cloud_shadow_color : source_color = vec3(0.46, 0.53, 0.68);
uniform float cloud_speed = 0.008;
uniform float cloud_coverage : hint_range(0.2, 0.8) = 0.44;

vec2 grad2(vec2 p) {
	vec2 q = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	vec2 h = fract(sin(q) * 43758.5453123);
	float ang = h.x * 6.2831853;
	return vec2(cos(ang), sin(ang));
}

// True C2-continuous quintic gradient Perlin noise (zero straight-line grid creases!)
float pnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

	float a = dot(grad2(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float b = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.50;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += pnoise(p) * amp;
		p = rot * p * 2.04 + vec2(13.7, 7.3);
		amp *= 0.50;
	}
	return v;
}

float cloud_field(vec2 uv, vec2 drift) {
	// Organic domain warping bends cloud puffs into natural billowing shapes
	vec2 q = uv * 0.45 + drift;
	vec2 warp = vec2(fbm(q + vec2(1.7, 9.2)), fbm(q + vec2(8.3, 2.8))) - 0.5;
	float base = fbm(q + warp * 0.72);
	float puffs = fbm(q * 2.15 - warp * 0.45 + drift * 0.6);
	return clamp(base * 0.72 + puffs * 0.28, 0.0, 1.0);
}

void sky() {
	vec3 rd = normalize(EYEDIR);
	float elev = clamp(rd.y, 0.0, 1.0);

	// 1. Crisp desert sky gradient
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.32, elev));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.22, 0.88, elev));
	if (rd.y < 0.0) {
		sky_col = mix(ground_color, horizon_color, smoothstep(-0.25, 0.0, rd.y));
	}

	// 2. Primary desert sun + subtle golden atmospheric halo + secondary Tatooine twin sun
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

	// 3. Real fluffy domain-warped cumulus + high wispy cirrus clouds
	if (rd.y > 0.02) {
		// Dome-curved projection prevents horizon stretching
		float proj = 1.0 / (rd.y + 0.22);
		vec2 cloud_uv = rd.xz * proj;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);

		float c0 = cloud_field(cloud_uv, drift);
		float density = smoothstep(1.0 - cloud_coverage, 0.80, c0);

		// Directional sun self-shadowing (gives real 3D puffy cloud volume!)
		vec2 sun_step = normalize(sun_dir.xz + vec2(0.0001)) * 0.16;
		float c_sun = cloud_field(cloud_uv + sun_step, drift);
		float light_t = clamp(0.60 + (c0 - c_sun) * 3.8 + pow(sun_dot, 5.0) * 0.35, 0.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow_color, cloud_lit_color, light_t);
		// Warm golden silver-lining near the sun
		cloud_col += vec3(1.0, 0.84, 0.56) * pow(sun_dot, 12.0) * (1.0 - density * 0.55) * 0.45;

		// High delicate wispy cirrus streaks
		float cirrus_n = fbm(cloud_uv * vec2(0.32, 0.78) + drift * 0.55 + vec2(21.4, -8.7));
		float cirrus = smoothstep(0.58, 0.84, cirrus_n) * 0.24;

		float horiz_fade = smoothstep(0.03, 0.26, rd.y);
		sky_col = mix(sky_col, mix(cloud_lit_color, horizon_color, 0.30), cirrus * horiz_fade);
		sky_col = mix(sky_col, cloud_col, density * horiz_fade * 0.88);
	}

	COLOR = sky_col;
}
