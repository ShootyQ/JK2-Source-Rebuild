shader_type canvas_item;
render_mode blend_disabled;

// 2D Shallow-Water Wave Equation with Neumann reflective canyon-wall boundaries!
// Stored in RGBA16F (use_hdr_2d = true):
//   R = current height h(t)
//   G = previous height h(t - dt)
//   B = dh/dx slope
//   A = dh/dz slope

uniform sampler2D prev_state : filter_linear, repeat_disable;
uniform sampler2D water_mask : filter_nearest, repeat_disable;
uniform vec2 texel_size = vec2(1.0 / 256.0, 1.0 / 256.0);
uniform float damping = 0.986;

uniform int impulse_count = 0;
uniform vec4 impulses[8]; // xy = UV, z = radius_uv, w = signed amplitude
uniform float reset_sim = 0.0;

void fragment() {
	if (reset_sim > 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
		return;
	}
	float m_c = texture(water_mask, UV).r;
	if (m_c < 0.5) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec4 st = texture(prev_state, UV);
		float h_c = st.r;
		float h_prev = st.g;

		vec2 uv_l = clamp(UV - vec2(texel_size.x, 0.0), vec2(0.0), vec2(1.0));
		vec2 uv_r = clamp(UV + vec2(texel_size.x, 0.0), vec2(0.0), vec2(1.0));
		vec2 uv_u = clamp(UV - vec2(0.0, texel_size.y), vec2(0.0), vec2(1.0));
		vec2 uv_d = clamp(UV + vec2(0.0, texel_size.y), vec2(0.0), vec2(1.0));

		float m_l = texture(water_mask, uv_l).r;
		float m_r = texture(water_mask, uv_r).r;
		float m_u = texture(water_mask, uv_u).r;
		float m_d = texture(water_mask, uv_d).r;

		// Reflective Neumann boundary on solid walls/shores so waves physically bounce back!
		float h_l = (m_l > 0.5) ? texture(prev_state, uv_l).r : h_c;
		float h_r = (m_r > 0.5) ? texture(prev_state, uv_r).r : h_c;
		float h_u = (m_u > 0.5) ? texture(prev_state, uv_u).r : h_c;
		float h_d = (m_d > 0.5) ? texture(prev_state, uv_d).r : h_c;

		// Slightly extra damping right at shore boundary pixels keeps reflections natural & prevents jitter
		float edge_count = m_l + m_r + m_u + m_d;
		float local_damp = (edge_count < 3.5) ? (damping * 0.985) : damping;

		// Unconditionally stable 2D wave equation (c^2 = 0.24 < 0.5)
		float lap = (h_l + h_r + h_u + h_d) - 4.0 * h_c;
		float h_next = (2.0 * h_c - h_prev + 0.24 * lap) * local_damp;

		// Inject splashes, blaster impacts, jumps, swimmer wakes, and explosive shockwaves
		for (int i = 0; i < impulse_count; i++) {
			vec4 imp = impulses[i];
			float d = length(UV - imp.xy) / max(imp.z, 0.0005);
			if (d < 1.0) {
				float c = cos(d * 1.5707963);
				h_next += imp.w * c * c;
			}
		}

		h_next = clamp(h_next, -1.6, 1.6);
		float dh_dx = (h_r - h_l) * 0.5;
		float dh_dz = (h_d - h_u) * 0.5;
		COLOR = vec4(h_next, h_c, dh_dx, dh_dz);
	}
}
