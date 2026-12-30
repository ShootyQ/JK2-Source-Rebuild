shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Multi-texture Classic Desert Oasis stratified canyon rock shader.
// Blends primary rock + secondary alt rock across macro patches (zero wallpaper repetition!),
// real wind-rippled desert sand on flat ledges/slopes, geological strata, wet waterline & oasis moss.

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D slab_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float variation_strength : hint_range(0.0, 1.0) = 1.0;

uniform vec3 base_tint : source_color = vec3(0.84, 0.62, 0.44);
uniform vec3 strata_dark : source_color = vec3(0.42, 0.24, 0.16);
uniform vec3 strata_light : source_color = vec3(0.88, 0.72, 0.52);
uniform vec3 moss_color : source_color = vec3(0.18, 0.32, 0.15);

uniform float tri_scale : hint_range(0.02, 1.0) = 0.12;
uniform float alt_scale : hint_range(0.02, 1.0) = 0.085;
uniform float alt_blend_strength : hint_range(0.0, 1.0) = 0.55;
uniform float strata_scale : hint_range(0.05, 2.0) = 0.28;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.48;
uniform float sand_slope_blend : hint_range(0.0, 1.0) = 0.72;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.65;
uniform bool eroded_cliff = false;
uniform bool shore_bank = false;
uniform bool shore_stone = false;
uniform float contact_shade : hint_range(0.0, 1.0) = 0.62;
uniform float contact_dust : hint_range(0.0, 1.0) = 0.9;
uniform bool paved_ledges = false;
uniform float water_level_y = -999.0;
uniform float wetness_height : hint_range(0.2, 4.0) = 1.6;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_cam_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += value_noise(p) * 0.55;
	v += value_noise(p * 2.13 + vec2(4.2, 1.7)) * 0.30;
	v += value_noise(p * 4.41 + vec2(-2.8, 5.3)) * 0.15;
	return v;
}

vec3 triplanar_sample(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = wn * wn;
	w *= w;
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 cx = texture(tex, wp.zy * sc).rgb;
	vec3 cy = texture(tex, wp.xz * sc).rgb;
	vec3 cz = texture(tex, wp.xy * sc).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

// World-space courses stay aligned across imported triangles and material seams.
// Distances are in metres so beveled edges keep the same width on every slab.
void sandstone(vec2 p, vec2 dx, vec2 dy, float pixel, float weathering, vec3 stone, out vec3 color, out vec2 tilt, out float polish) {
	vec2 grain_pos = p;
	float detail = 1.0 - smoothstep(0.014, 0.085, pixel);
	float chips = (value_noise(p * 18.0) - 0.5) * detail;
	p += (vec2(value_noise(p * 2.8), value_noise(p * 3.4)) - 0.5) * 0.034;
	p += vec2(chips, -chips) * 0.014;

	float row = floor(p.y);
	float seed = hash21(vec2(row, 3.1));
	float width = mix(1.28, 1.88, seed);
	vec2 grid = vec2(p.x / width + seed * 4.0, p.y);
	vec2 cell = floor(grid);
	float tone = hash21(cell);
	vec2 local = fract(grid) - 0.5;
	vec2 edge = (0.5 - abs(local)) * vec2(width, 1.0);

	// Rounded, chipped corners and shallow joints that collect windblown grit.
	float radius = 0.045 + 0.055 * tone;
	vec2 corner = max(vec2(radius) - edge, vec2(0.0));
	float dist = max(min(edge.x, edge.y), radius) - length(corner);
	float wear = smoothstep(0.46, 0.86, value_noise(p * 6.5) + chips * 0.35);
	dist -= wear * 0.028;
	float aa = max(0.004, pixel * 0.55);
	float joint = (1.0 - smoothstep(0.012 - aa, 0.012 + aa, dist)) * min(1.0, 0.024 / aa);
	float bevel = (1.0 - smoothstep(0.012, 0.065 + aa, dist)) * min(1.0, 0.045 / aa);
	vec2 outward = sign(local) * corner / max(length(corner), 0.001);
	tilt = outward * bevel * (1.0 - joint) * (0.48 + wear * 0.35) * detail;
	tilt += (vec2(tone, hash21(cell + 8.0)) - 0.5) * 0.07;

	// Sample an unjointed patch per slab. Derivatives from the continuous
	// plane keep the mip level stable across random offsets and row changes.
	float finish = hash21(cell + vec2(12.8, 4.6));
	float scale = mix(0.22, 0.48, finish);
	vec2 offset = vec2(tone, hash21(cell + 3.7));
	vec3 grain = textureGrad(slab_grain, grain_pos * scale + offset, dx * scale, dy * scale).rgb;
	float strength = variation_strength * (1.0 - smoothstep(0.06, 0.29, pixel));
	vec3 mineral = mix(vec3(0.92, 0.84, 0.73), vec3(1.05, 1.08, 1.13), weathering);
	stone = mix(stone, grain * vec3(0.77, 0.64, 0.46) * mineral, strength * 0.86);
	// Windblown fines fill the low parts of worn joints in broad patches.
	float grit = strength * weathering * (0.35 + 0.65 * wear);
	joint *= 1.0 - 0.66 * grit;
	tilt *= 1.0 - grit * bevel * 0.70;
	polish = (1.0 - bevel) * (0.35 + 0.65 * tone);
	polish *= 1.0 - strength * (0.32 * finish + 0.48 * weathering);
	color = stone * mix(vec3(0.80, 0.74, 0.69), vec3(1.16, 1.19, 1.24), tone);
	color *= 1.0 + bevel * (0.10 + 0.14 * wear);
	color *= 1.0 - joint * (0.70 - 0.20 * wear);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(eroded_cliff ? MODEL_NORMAL_MATRIX * NORMAL : mat3(MODEL_MATRIX) * NORMAL);
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	v_cam_dist = length(cam_pos - v_world_pos);
}

void fragment() {
	vec3 wn = normalize(v_world_normal) * (FRONT_FACING ? 1.0 : -1.0);

	// Macro variation so huge canyon walls never look like repeating wallpaper
	float macro_n = fbm2(v_world_pos.xz * 0.055 + vec2(v_world_pos.y * 0.035));
	float patch_n = fbm2(v_world_pos.xy * 0.08 + v_world_pos.zy * 0.07 + vec2(9.1, 3.4));
	float micro_n = fbm2(v_world_pos.xy * 0.18 + v_world_pos.zy * 0.16);

	// Blend primary rock texture + secondary alt rock texture across organic macro patches!
	float steep_mask = 1.0 - smoothstep(0.25, 0.65, abs(wn.y));
	float cliff = eroded_cliff ? steep_mask : 0.0;
	// Bend the texture along the bedding, breaking up repeated rectangular seams.
	vec3 rock_pos = v_world_pos + cliff * vec3(macro_n * 2.3, micro_n * 0.84, patch_n * 2.3);
	// Shear the beds laterally without interrupting their vertical ordering.
	// World coordinates keep the same weathering field across mesh groups.
	float variation = paved_ledges ? variation_strength : 0.0;
	float weathering = smoothstep(0.33, 0.70, macro_n * 0.64 + micro_n * 0.36);
	// Only low frequencies drive UV displacement. Fine weathering would
	// fold the texture back on itself around narrow patches.
	vec2 field = v_world_pos.xz * 0.061 + v_world_pos.y * vec2(0.037, -0.043);
	float drift = (value_noise(field) - 0.5) * variation;
	rock_pos += cliff * drift * vec3(4.2, 0.68, -3.8);
	vec3 tex_a = triplanar_sample(rock_albedo, rock_pos, wn, tri_scale);
	vec3 alt_pos = v_world_pos + vec3(7.3, 2.1, -4.9) + drift * vec3(-2.1, 0.48, 2.7);
	vec3 tex_b = triplanar_sample(alt_albedo, alt_pos, wn, alt_scale);
	float alt_mask = smoothstep(0.28, 0.72, patch_n + (weathering - 0.5) * variation * 0.26) * (alt_blend_strength + variation * 0.18);
	vec3 blended_rock = mix(tex_a, tex_b, alt_mask);

	// Warped horizontal geological sandstone strata
	float warp = (macro_n - 0.5) * 4.2 + (micro_n - 0.5) * 1.1;
	float h = (v_world_pos.y + warp) * strata_scale;
	float band1 = sin(h * 3.14159) * 0.5 + 0.5;
	float band2 = sin(h * 7.4 + 1.3) * 0.5 + 0.5;
	float band3 = sin(h * 15.2 - 0.7) * 0.5 + 0.5;
	float strata = clamp(band1 * 0.52 + band2 * 0.32 + band3 * 0.16, 0.0, 1.0);

	// Iconic Southwest / Tatooine vertical desert-varnish mineral streaks on steep cliff walls!
	float varnish = 0.0;
	if (steep_mask > 0.0) {
		float streak_coord = (v_world_pos.x + v_world_pos.z) * 0.42;
		float streak_n = fbm2(vec2(streak_coord, v_world_pos.y * 0.045));
		varnish = smoothstep(0.56, 0.82, streak_n) * steep_mask;
	}

	vec3 rock_col = blended_rock * base_tint * mix(0.70, 0.98, macro_n);
	rock_col *= vec3(1.0) + cliff * drift * vec3(0.24, 0.37, 0.45);
	vec3 strata_col = mix(strata_dark, strata_light, strata);
	rock_col = mix(rock_col, rock_col * strata_col, strata_strength);
	// Darken vertical mineral runoff streaks slightly for realistic canyon weathering
	rock_col *= mix(vec3(1.0), vec3(0.58, 0.52, 0.48), varnish * 0.55);

	// Crisp wind-rippled desert sand & river-pebble gravel on upward-facing ledges, slopes & base floor!
	float up_mask = smoothstep(0.54, 0.86, wn.y) * sand_slope_blend;
	float seam = min(UV2.x, UV2.y) - 1.0;
	// Carry grain up the wall without stretching the floor sample vertically.
	vec2 sand_uv = v_world_pos.xz + drift * vec2(0.82, -0.58);
	if (seam >= 0.0) {
		sand_uv += wn.xz * min(seam, 0.8) * steep_mask * contact_dust;
	}
	vec3 sand_tex = texture(sand_albedo, sand_uv * 0.36).rgb * vec3(0.82, 0.68, 0.48);
	vec3 cobble_tex = texture(alt_albedo, v_world_pos.xz * 0.28).rgb * vec3(0.66, 0.54, 0.38);
	float cobble_mask = smoothstep(0.36, 0.68, patch_n) * 0.62;
	vec3 base_ground = mix(sand_tex, cobble_tex, cobble_mask);
	vec3 col = mix(rock_col, base_ground, up_mask * 0.84);

	// Tight natural shoreline darkening ONLY right where water laps the sand (zero glossy plastic floor!)
	float above_water = v_world_pos.y - water_level_y;
	float wave_lap = sin(TIME * 2.0 + v_world_pos.x * 0.8 + v_world_pos.z * 0.7) * 0.04;
	float shore_wet = 1.0 - smoothstep(-0.08, 0.18 + wave_lap, above_water);
	float damp_band = (1.0 - smoothstep(0.05, 0.85, above_water)) * smoothstep(-0.2, 0.02, above_water);

	// A flat shelf can extend metres inland at the same height as the water.
	// Banks carry distance in UV.x. On rounded rocks follow the vertical contour.
	vec3 bounce = vec3(0.0);
	float film = 0.0;
	if (shore_bank || shore_stone) {
		float reach = shore_bank ? UV.x : above_water * 3.2;
		vec2 p = v_world_pos.xz;
		float grain = value_noise(p * 7.0) - 0.5;
		float wash = reach - wave_lap * 1.6 + grain * 0.11 + (micro_n - 0.5) * 0.26;
		shore_wet = 1.0 - smoothstep(0.06, 0.48, wash);
		damp_band = smoothstep(-0.10, 0.22, wash) * (1.0 - smoothstep(0.34, 1.08, wash));
		film = shore_wet * smoothstep(-0.16, 0.02, above_water);

		// Soft moving ribbons of pool light reflected onto nearby stone.
		vec2 q = p * 4.3 + vec2(2.7, -4.1) * above_water;
		float a = sin(q.x + sin(q.y + TIME * 0.82) - TIME * 0.67);
		float b = cos(q.y + cos(q.x - TIME * 0.6) + TIME * 0.72);
		float ribbon = 1.0 - smoothstep(0.0, 0.38, abs(a + b));
		float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float near_pool = (1.0 - smoothstep(0.08, 0.80, reach)) * smoothstep(-0.18, 0.0, above_water);
		float fade = 1.0 - smoothstep(9.0, 26.0, length(VERTEX));
		bounce = vec3(0.09, 0.24, 0.25) * near_pool * (0.16 + 0.52 * ribbon * fade);
		bounce += vec3(0.23, 0.38, 0.44) * film * grazing;
	}

	float paving = 0.0;
	float polish = 0.0;
	vec2 tilt = vec2(0.0);
	if (paved_ledges) {
		vec2 dx = dFdx(v_world_pos.xz);
		vec2 dy = dFdy(v_world_pos.xz);
		float pixel = length(abs(dx) + abs(dy));
		// Keep carved sandstone slabs on upper walkways/ledges, leaving the bottom oasis floor natural sand & turf!
		paving = smoothstep(0.88, 0.985, wn.y) * smoothstep(2.2, 3.6, above_water);
		paving *= 1.0 - smoothstep(0.12, 0.42, pixel);
		if (paving > 0.0) {
			vec3 slab;
			sandstone(v_world_pos.xz, dx, dy, pixel, weathering, mix(col, cobble_tex, 0.42), slab, tilt, polish);
			col = mix(col, slab, paving);
		}
	}

	// One continuous deposit across both materials. Other props
	// have no contact data and keep their existing shoreline shading.
	float dust = 0.0;
	if (seam >= 0.0 && seam < 0.8 && contact_dust > 0.0) {
		vec2 grain_uv = v_world_pos.xz + v_world_pos.y * vec2(0.71, 0.53);
		float scatter = value_noise(grain_uv * 2.4) * 0.7 + value_noise(grain_uv * 12.0) * 0.3;
		float reach = mix(0.22, 0.68, smoothstep(0.25,0.86,wn.y)) * (0.46 + scatter * 0.7);
		// Drift pockets broaden on the floor and taper up the wall.
		float pocket = smoothstep(0.35, 0.76, weathering * 0.72 + scatter * 0.28);
		reach = min(0.79, reach * mix(0.84, 1.46, pocket));
		dust = (1.0 - smoothstep(0.0, reach, seam)) * contact_dust;
		dust *= smoothstep(0.06, 0.52, above_water);
		vec3 sediment = sand_tex * vec3(0.8, 0.74, 0.68) * (0.77 + scatter * 0.37 + pocket * 0.13);
		col = mix(col, sediment, dust);
		polish *= 1.0 - dust;
		tilt *= 1.0 - dust;
	}

	// Short contact shadow and broader ambient falloff on dry inside corners.
	// The two seam channels meet at corners without multiplying the dark core.
	float occlusion = 0.0;
	if (seam >= 0.0 && seam < 0.8) {
		float reach = mix(0.34, 0.72, smoothstep(0.25, 0.86, wn.y));
		float core = 1.0 - smoothstep(0.0, 0.14, seam);
		float skirt = 1.0 - smoothstep(0.0, reach, seam);
		float corner = 1.0 - smoothstep(0.0, reach, max(UV2.x, UV2.y) - 1.0);
		occlusion = contact_shade * (0.55 * core + 0.38 * skirt + 0.07 * corner);
		occlusion *= smoothstep(0.06, 0.52, above_water);
	}
	AO = 1.0 - occlusion;
	col *= 1.0 - 0.48 * occlusion;

	// Lush mottled green oasis turf across the rolling bottom basin floor (fades into sand on crests & near water)
	if (!shore_stone && above_water > 0.04 && above_water < 2.8 && wn.y > 0.62) {
		float basin_band = smoothstep(0.06, 0.28, above_water) * (1.0 - smoothstep(1.45, 2.55, above_water));
		float slope_ok = smoothstep(0.65, 0.88, wn.y);
		float turf_n = fbm2(v_world_pos.xz * 0.24 + vec2(4.7, -2.9));
		float fine_turf = value_noise(v_world_pos.xz * 3.8);
		// Keep sandy beach clear right at the water edge on shore_bank meshes
		float beach_clear = shore_bank ? smoothstep(0.55, 1.45, UV.x) : 1.0;
		float turf_mask = basin_band * slope_ok * beach_clear * smoothstep(0.26, 0.68, turf_n + (fine_turf - 0.5) * 0.22);
		turf_mask *= (1.0 - dust * 0.75) * (1.0 - paving);
		vec3 turf_deep = vec3(0.14, 0.28, 0.11);
		vec3 turf_bright = vec3(0.25, 0.42, 0.16);
		vec3 turf_col = mix(turf_deep, turf_bright, clamp(micro_n * 0.65 + fine_turf * 0.35, 0.0, 1.0));
		col = mix(col, turf_col, turf_mask * 0.78);
	}

	// Subtle organic desert-moss accents tucked near the damp bank & rock bases
	if (damp_band > 0.0) {
		float oasis_grass_noise = fbm2(v_world_pos.xz * 0.34 + vec2(3.1, -5.7));
		float bank_moss = damp_band * smoothstep(0.46, 0.76, oasis_grass_noise);
		vec3 lush_moss = mix(vec3(0.16, 0.26, 0.12), vec3(0.26, 0.38, 0.16), micro_n);
		col = mix(col, lush_moss, bank_moss * 0.65);
	}

	// Natural warm dark damp sand right at the water edge
	col *= mix(vec3(1.0), vec3(0.66, 0.58, 0.48), damp_band * 0.52);
	col *= mix(vec3(1.0), vec3(0.55, 0.48, 0.42), shore_wet * 0.65);

	// Crisp close-up triplanar normal map (rich tactile sand ripples & pebbles, zero far shimmer!)
	float dist_fade = 1.0 - smoothstep(14.0, 58.0, v_cam_dist);
	vec3 n_sample = triplanar_sample(rock_normal, rock_pos, wn, tri_scale * mix(1.0, 2.1, up_mask));
	NORMAL_MAP = n_sample;
	NORMAL_MAP_DEPTH = normal_strength * dist_fade * mix(1.0, 1.15, up_mask);

	float mineral = 0.0;
	float runoff = 0.0;
	// Vertical splits cross softer horizontal beds. Use a continuous world
	// field so the cracks turn corners and stay fixed as the camera moves.
	if (eroded_cliff) {
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		float pixel = max(length(dx), length(dy));
		float detail = 1.0 - smoothstep(0.035, 0.16, pixel);
		float grit = (n_sample.x - 0.5) * detail;
		float weather = value_noise(v_world_pos.xz * 0.57 + vec2(0.21, -0.39) * v_world_pos.y);
		float level = v_world_pos.y + warp * 0.54 + grit * 0.07 + weather * 0.27;
		float bed = abs(sin(level * 1.27 + patch_n * 4.0 + macro_n * 2.0));
		vec2 fracture_drift = vec2(0.034, -0.023) * level + micro_n * 0.26 + weather * 0.08;
		float joint = abs(value_noise(v_world_pos.xz * 0.38 + fracture_drift) - 0.48 + grit * 0.016);
		float split = (1.0 - smoothstep(0.002, 0.016 + pixel * 0.08, joint))
				* smoothstep(0.24, 0.56, patch_n) * smoothstep(0.14, 0.42, weather) * detail;
		float seam = (1.0 - smoothstep(0.015, 0.17, bed)) * smoothstep(0.27, 0.72, weather) * (1.0 - 0.6 * patch_n);
		float groove = max(split, seam);
		col *= 1.0 - cliff * (groove * 0.58 + varnish * 0.12);

		// Pale deposits follow porous bedding. Dark runoff leaves a thin
		// drying rim above the main pool and collects in the fractures.
		float porous = smoothstep(0.32, 0.63, weather * 0.56 + patch_n * 0.44);
		float salt_line = abs(above_water - 0.54 - 0.24 * weather - 0.11 * grit);
		float salt = 1.0 - smoothstep(0.025, 0.14 + pixel, salt_line);
		float vein = 1.0 - smoothstep(0.035, 0.18, abs(bed - 0.25 + grit * 0.1));
		mineral = cliff * porous * max(salt, vein * (0.68 + grit)) * detail;
		runoff = cliff * smoothstep(0.35, 0.88, varnish + groove * 0.3) * porous;
		col *= vec3(1.0) - vec3(0.36, 0.28, 0.20) * runoff;
		col = mix(col, col * vec3(1.22, 1.45, 1.64) + vec3(0.12, 0.091, 0.056), mineral);

		// Perturb the view-space normal from the height gradient without OBJ tangents.
		float relief = 0.085 * strata - 0.034 * groove - 0.026 * varnish + 0.003 * grit + 0.006 * mineral;
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 gradient = (r1 * dFdx(relief) + r2 * dFdy(relief)) * sign(det) / max(abs(det), 1e-9);
		NORMAL = normalize(NORMAL - gradient * cliff * dist_fade / max(1.0, length(gradient)));
		NORMAL_MAP_DEPTH *= 1.0 - cliff;
	}

	// Runtime OBJ meshes have no tangent basis. Light bevels in world space.
	if (paving > 0.0) {
		tilt += (n_sample.xy * 2.0 - 1.0) * 0.16 * dist_fade;
		vec3 slab_normal = normalize(wn + vec3(tilt.x, 0.0, tilt.y));
		NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX) * slab_normal, paving));
		NORMAL_MAP_DEPTH *= 1.0 - paving;
	}

	NORMAL_MAP_DEPTH *= 1.0 - dust * 0.75;
	ALBEDO = col;
	// Forward+ uses real SDFGI + sky radiance for shadow fill; keep fake emission only on Compatibility (Laptop).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	EMISSION = col * 0.045 + bounce;
#else
	EMISSION = col * 0.006 + bounce * 1.15;
	AO_LIGHT_AFFECT = 0.65;
#endif
	METALLIC = 0.0;
	// Worn slab faces and wet shoreline stone catch crisp golden sunlight while sandy joints stay dry & matte.
	float micro_sparkle = (value_noise(v_world_pos.xz * 26.0 + v_world_pos.y * 9.0) - 0.5) * dist_fade;
	SPECULAR = mix(0.08, 0.34, shore_wet) + 0.24 * paving * polish + 0.18 * film;
	float surface_roughness = mix(0.92, 0.38, shore_wet * 0.85) - 0.32 * paving * polish - 0.28 * film + micro_sparkle * 0.08;
	ROUGHNESS = clamp(surface_roughness + 0.05 * mineral - 0.22 * runoff, 0.24, 1.0);
}
