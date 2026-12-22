shader_type spatial;
render_mode cull_back;
#include "res://scripts/shaders/fabric.gdshaderinc"

// Per toy, so every part in the game shares one material.
instance uniform vec4 state = vec4(1.0, 0.0, 0.0, 0.0); // stuffing 0..1, soaked, burning, hit flash
instance uniform vec4 look = vec4(0.0, 0.0, 0.0, 0.0);  // loose pulse, golden glow, char, spare
// The line through the middle of this limb. An emptying skin sinks towards it, taking its stitches along.
instance uniform vec3 core_a = vec3(0.0);
instance uniform vec3 core_b = vec3(0.0, 0.001, 0.0);
uniform float lift = 0.13;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 rim_colour : source_color = vec3(0.55, 0.47, 0.62);

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	float empty = (1.0 - state.x) * UV2.y;
	float crease = sin(VERTEX.y * 31.0 + 1.9 * sin(VERTEX.x * 17.0) + VERTEX.z * 9.0);
	vec3 ab = core_b - core_a;
	vec3 out_ = VERTEX - (core_a + ab * clamp(dot(VERTEX - core_a, ab) / dot(ab, ab), 0.0, 1.0));
	float far = length(out_);
	VERTEX -= out_ / max(far, 0.0001) * min(empty * (0.042 + 0.016 * crease), far * 0.72);
	VERTEX.y -= (empty * 0.035 + state.y * UV2.y * 0.018) * (0.5 + 0.5 * NORMAL.y);
}

void fragment() {
	vec3 n0 = normalize(v_n);
	vec4 a;
	vec3 n;
	cloth(v_p, n0, floor(UV.x + 0.5), a, n);
	float empty = 1.0 - state.x;
	// An emptying skin wrinkles.
	vec2 q = v_p.xy * 1.7 + v_p.z;
	float w1 = texture(noise_tex, q).g - 0.5, w2 = texture(noise_tex, q.yx + 0.37).g - 0.5;
	n = normalize(n + vec3(w1, w2, w1 * w2) * empty * 1.5);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float gloss = COLOR.a;
	float groove = exp(-pow(UV2.x / 0.010, 2.0));
	float ao = UV.y * mix(1.0, 0.45, groove);
	vec3 col = tint * a.rgb * 2.1 * mix(0.42, 1.0, ao);
	float wet = state.y;
	col *= mix(1.0, 0.58, wet);
	float hot = 0.0;
	if (state.z > 0.01) {
		vec3 bw = n0 * n0;
		vec3 bp = v_p * 0.40 - vec3(0.0, TIME * 0.022, 0.0);
		float ember = textureLod(noise_tex, bp.zy, 1.5).r * bw.x + textureLod(noise_tex, bp.xz, 1.5).r * bw.y + textureLod(noise_tex, bp.xy, 1.5).r * bw.z;
		float eaten = ember - mix(0.75, 0.46, state.z);
		col = mix(col, vec3(0.020, 0.012, 0.012), smoothstep(-0.02, 0.03, eaten) * 0.92);
		hot = exp(-pow(eaten / 0.016, 2.0)) * state.z * (0.8 + 0.2 * sin(TIME * 9.0 + v_p.x * 7.0));
	}
	bool stuffing = UV.x > 6.5;
	v_soft = clamp(gloss, 0.0, 1.0) * mix(1.0, 0.35, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(a.a * mix(0.16, 1.0, gloss) * mix(1.0, 0.42, wet), 0.05, 1.0);
	METALLIC = gloss < 0.13 ? 0.55 : 0.0;
	SPECULAR = 0.4;
	AO = ao;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Toys stay readable in every room, however blue the light.
	vec3 e = col * rim_colour * edge * 0.9 * v_soft + col * lift;
	e += stuffing ? col * 0.42 : vec3(0.0);
	e += vec3(1.0, 0.34, 0.05) * hot * 2.6 + vec3(0.30, 0.085, 0.015) * state.z * (0.35 + edge);
	e += vec3(1.0, 0.92, 0.82) * state.w * 0.85;
	e += (vec3(0.95, 0.80, 0.52) * edge * 1.5 + col * 0.35) * look.x;
	e += (vec3(1.0, 0.72, 0.22) * (edge * 1.3 + 0.10)) * look.y;
	EMISSION = e;
}

void light() {
	cloth_light(NORMAL, VIEW, LIGHT, LIGHT_COLOR, ATTENUATION, ROUGHNESS, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
