shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled, specular_disabled;
// Still, cold and shallow. The noise is read from its blurred mip levels, so the surface rolls instead of glittering.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Puddles, as (x, z, radius). With none, the whole surface is water.
uniform vec3 spots[8];
uniform int spot_count = 0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	vec2 a = textureLod(noise_tex, p * 0.050 + TIME * vec2(0.0060, 0.0040), 3.0).rg - 0.5;
	vec2 b = textureLod(noise_tex, p * 0.090 - TIME * vec2(0.0050, 0.0080), 3.0).gr - 0.5;
	vec2 s = a + b;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(s.x * 0.16, 1.0, s.y * 0.16)), 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// A slow web of light, the way it lies on the bottom of a bath.
	float web = pow(1.0 - clamp(abs(s.x * 2.4 + s.y * 1.6), 0.0, 1.0), 16.0);
	float web2 = pow(1.0 - clamp(abs(a.y * 3.0 - b.x * 2.6), 0.0, 1.0), 20.0);
	ALBEDO = mix(vec3(0.014, 0.052, 0.082), vec3(0.055, 0.150, 0.215), clamp(0.5 + s.x + s.y, 0.0, 1.0));
	EMISSION = vec3(0.16, 0.36, 0.46) * (0.20 * web + 0.16 * web2 + f * 0.30);
	ROUGHNESS = 0.6;
	ALPHA = 0.84;
	if (spot_count > 0) {
		float shore = 100.0;
		for (int i = 0; i < spot_count; i++) shore = min(shore, length(p - spots[i].xy) - spots[i].z);
		shore += (textureLod(noise_tex, p * 0.085, 3.0).r - 0.5) * 1.5;
		// A bright lip where the water ends, and damp cloth round it.
		float in_ = smoothstep(0.03, -0.05, shore);
		EMISSION = EMISSION * in_ + vec3(0.20, 0.38, 0.46) * 0.34 * smoothstep(0.09, 0.0, abs(shore + 0.05));
		ALBEDO *= mix(0.35, 1.0, in_);
		ALPHA = mix(0.52 * smoothstep(0.75, 0.0, shore), 0.80, in_);
	}
}
