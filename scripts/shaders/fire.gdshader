shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Tongues of flame, torn at the top by noise. INSTANCE_CUSTOM.x is how high this one burns right now.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float heat = 1.0;
varying float h;
varying vec3 seed;
void vertex() {
	h = clamp(VERTEX.y / 0.34, 0.0, 1.0);
	seed = MODEL_MATRIX[3].xyz;
	float t = TIME * 6.0 + seed.x * 5.1 + seed.z * 3.7;
	float lick = 0.72 + 0.28 * sin(t * 1.7) + 0.16 * sin(t * 3.1 + 1.0);
	VERTEX.x += (sin(t + h * 3.4) * 0.055 + sin(t * 2.3 + h * 6.0) * 0.022) * h;
	VERTEX.z += sin(t * 1.3 + h * 2.6) * 0.040 * h;
	VERTEX.y *= lick * heat;
	VERTEX.xz *= mix(1.35, 0.75, h) * mix(0.4, 1.0, heat);
}
void fragment() {
	float n = texture(noise_tex, vec2(UV2.y + seed.x * 0.37 + VERTEX.x * 0.55, h * 0.42 + seed.z * 0.21 - TIME * 0.95)).r;
	if (h > 0.30 && n < (h - 0.30) * 0.92) {
		discard;
	}
	float facing = abs(dot(NORMAL, VIEW));
	float core = pow(facing, 1.6) * (1.0 - h * 0.75);
	vec3 c = mix(vec3(0.95, 0.16, 0.03), vec3(1.0, 0.50, 0.10), smoothstep(0.05, 0.50, core));
	c = mix(c, vec3(1.0, 0.88, 0.50), smoothstep(0.42, 0.90, core));
	ALBEDO = c * (1.15 + 2.1 * core);
}
