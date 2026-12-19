shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://shaders/oasis_noise.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.8);
uniform float metalness = 0.5;
uniform float tile_scale = 0.28;
uniform float depth = 0.6;
uniform float oxidation = 0.25;
uniform bool panel_joints = true;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	// Industrial faces are flat and have no reliable OBJ tangents. Project
	// onto their dominant plane, keeping courses continuous across triangles.
	vec3 n = normalize(face);
	vec3 axes = abs(n);
	bool horizontal = axes.y >= max(axes.x, axes.z);
	vec3 u = !horizontal && axes.x > axes.z ? vec3(0,0,1) : vec3(1,0,0);
	vec3 v = horizontal ? vec3(0,0,1) : vec3(0,-1,0);
	vec2 p = vec2(dot(world, u), dot(world, v));
	vec2 uv = p * tile_scale;
	vec3 base = texture(paint, uv).rgb * tint;
	vec2 bump = texture(relief, uv).xy * 2.0 - 1.0;
	float rough = texture(finish, uv).r;
	float pixel = max(length(fwidth(p)), 0.001);
	float detail = 1.0 - smoothstep(0.025, 0.13, pixel);

	// Align a recessed expansion joint with the border of each texture.
	vec2 local = fract(uv) - 0.5;
	vec2 edge = (0.5 - abs(local)) / tile_scale;
	float dist = min(edge.x, edge.y);
	float aa = pixel * 0.45;
	float joint = panel_joints ? (1.0 - smoothstep(0.009-aa, 0.009+aa, dist)) * detail : 0.0;
	float lip = (1.0 - smoothstep(0.009, 0.041 + aa, dist)) * detail * (1.0 - joint);
	vec2 outward = sign(local) * (edge.x < edge.y ? vec2(1,0) : vec2(0,1));
	float grain = water_noise(p * 22.0) * detail;
	float wear = clamp(lip + length(bump) * 0.74 * detail, 0.0, 1.0);
	float bare = wear * smoothstep(0.25, 0.82, grain + rough * 0.25);

	// Gravity stretches stains on walls. On decks corrosion gathers in seams.
	vec2 stain_uv = horizontal ? p * 1.25 : p * vec2(3.4, 0.37);
	float stain = water_noise(stain_uv + water_noise(p * 0.53) * 0.4);
	float rust = smoothstep(0.68, 1.03, stain * 0.60 + grain * 0.16 + wear * 0.28 + oxidation * 0.37);
	rust *= 1.0 - bare * 0.8;
	base *= mix(0.87, 1.12, hash_cell(floor(uv)));
	base = mix(base, vec3(0.30, 0.32, 0.34), bare * 0.52);
	base = mix(base, vec3(0.21, 0.053, 0.014) * (0.47 + grain), rust * 0.83);
	ALBEDO = base * (1.0 - joint * 0.76);
	METALLIC = mix(mix(metalness, 0.86, bare), 0.06, rust);
	ROUGHNESS = clamp(rough + 0.14 + rust * 0.34 - bare * 0.24, 0.32, 0.96);
	AO = 1.0 - joint * 0.6;
	vec2 slope = vec2(bump.x, -bump.y) * depth * 0.72 + outward * lip * 0.36;
	vec3 offset = u * slope.x + v * slope.y;
	n = normalize(n + offset - n * dot(n, offset));
	NORMAL = mat3(VIEW_MATRIX) * n * (FRONT_FACING ? 1.0 : -1.0);
}
