shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float energy = 1.25;
uniform sampler2D noise_tex : repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float m = texture(noise_tex, vec2(w.x + w.z, w.y) * 0.35).r;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * energy * (0.55 + 0.75 * m);
}
