shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	vec2 a = texture(noise_tex, p * 0.10 + TIME * vec2(0.012, 0.007)).rg - 0.5;
	vec2 b = texture(noise_tex, p * 0.21 - TIME * vec2(0.009, 0.014)).gr - 0.5;
	vec3 n = normalize(vec3((a + b) * 0.20, 1.0).xzy);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float glint = smoothstep(0.62, 0.80, texture(noise_tex, p * 0.075 + (a + b) * 0.35).r) * smoothstep(0.45, 0.62, texture(noise_tex, p * 0.16 - (a + b) * 0.4).r);
	ALBEDO = mix(vec3(0.020, 0.052, 0.105), vec3(0.10, 0.19, 0.33), f + 0.25 * (a.x + b.y + 0.5));
	EMISSION = vec3(0.20, 0.36, 0.62) * (glint * 0.34 + f * 0.25);
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	ALPHA = 0.80;
}
