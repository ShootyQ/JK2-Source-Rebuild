shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// Supersonic jagged Star Wars Thermal Detonator concussion shockwave disc
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool ion = false;
uniform float seed = 0.0;
uniform vec3 wave_color = vec3(1.0, 0.62, 0.22);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

uniform float terrain_radius = 0.0;
varying vec3 offset;

void vertex() {
	offset = VERTEX;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (terrain_radius > 0.0) {
		view_pos.xyz *= 0.998;
	}
	POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
	vec2 uv = (UV - 0.5) * 2.0;
	float r = terrain_radius > 0.0 ? length(offset) / terrain_radius : length(uv);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(uv.y, uv.x);
	float n1 = noise2(vec2(ang * 5.0 + seed, r * 6.0 - progress * 4.0));
	float n2 = noise2(vec2(ang * 13.0 - seed * 1.4, r * 12.0));
	if (ion) {
		// Sampling a circle avoids a visible seam at the atan wrap.
		vec2 dir = uv / max(r, 0.001);
		if (terrain_radius > 0.0) {
			vec3 unit = offset / max(length(offset), 0.001);
			dir = unit.xy + unit.z * vec2(.63,-.77);
		}
		n1 = noise2(dir * 5.0 + seed - progress * 4.0);
		n2 = noise2(dir * 13.0 - seed + r * 4.0);
	}
	float warp = (n1 - 0.5) * 0.08 + (n2 - 0.5) * 0.035;

	// Fast expanding razor-sharp leading edge with turbulent trailing plasma wash
	float front = mix(0.14, 0.96, pow(progress, 0.62));
	float dr = (r + warp) - front;

	float leading = exp(-abs(dr) * 34.0);
	float trail = smoothstep(-0.34, 0.0, dr) * (1.0 - smoothstep(0.0, 0.03, dr)) * (0.45 + 0.55 * n1);
	float ring_mask = clamp(leading * 1.35 + trail * 0.65, 0.0, 1.5);

	float edge_fade = 1.0 - smoothstep(0.84, 1.0, r);
	float time_fade = (1.0 - smoothstep(0.35, 1.0, progress)) * smoothstep(0.0, 0.05, progress);

	float intensity = ring_mask * edge_fade * time_fade;
	vec3 col = mix(wave_color, ion ? vec3(0.17, 0.76, 1.0) : vec3(1.0, 0.96, 0.86), clamp(leading * 0.85, 0.0, 1.0));
	// A broad, continuous wash remains visible where the billboard meets rock.
	if (terrain_radius > 0.0) {
		float wash = (1.0 - smoothstep(0.0, front + 0.12, r)) * (1.0-progress);
		intensity += wash * 0.82;
	}
	ALBEDO = col * (1.55 * intensity);
	ALPHA = clamp(intensity, 0.0, 0.95);
}
