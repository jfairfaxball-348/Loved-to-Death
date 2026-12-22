shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.55, 0.68, 1.0);
uniform float strength = 0.11;
uniform sampler2D noise_tex : repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float fall = smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.10, UV.y);
	float dust = 0.55 + 0.75 * texture(noise_tex, w.xz * 0.11 + vec2(TIME * 0.008, w.y * 0.13 - TIME * 0.012)).r;
	ALBEDO = tint * edge * fall * dust * strength;
}
