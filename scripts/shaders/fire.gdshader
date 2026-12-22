shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_never;
// Flames on cards that turn to the camera, cut into flat bands of colour like layers of felt.
// heat is how high the whole fire burns right now.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float heat = 1.0;
varying float seed;
varying vec2 q;
void vertex() {
	seed = float(INSTANCE_ID) * 0.618 + 0.13;
	q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.9);
	float lick = 0.92 + 0.16 * sin(TIME * 7.0 + seed * 21.0) * sin(TIME * 4.1 + seed * 9.0);
	VERTEX = MODEL_MATRIX[3].xyz + right * q.x * 0.5 * length(MODEL_MATRIX[0].xyz) + up * q.y * length(MODEL_MATRIX[1].xyz) * mix(0.30, 1.0, heat) * lick;
}
void fragment() {
	float y = q.y;
	float n = textureLod(noise_tex, vec2(q.x * 0.10 + seed * 0.37, y * 0.13 - TIME * 0.34 + seed * 0.71), 1.0).r - 0.5;
	float m = textureLod(noise_tex, vec2(q.x * 0.24 - seed * 0.53, y * 0.27 - TIME * 0.62), 1.0).g - 0.5;
	float x = q.x + n * 1.5 * y;
	float wide = 0.86 * sqrt(clamp(y * 7.0 + 0.10, 0.0, 1.0)) * pow(1.0 - y, 0.85);
	float body = wide - abs(x) + m * 1.25 * y * (1.15 - y) + (heat - 1.0) * 0.8;
	vec3 c = mix(vec3(0.86, 0.075, 0.010), vec3(1.0, 0.30, 0.025), smoothstep(0.10, 0.17, body));
	c = mix(c, vec3(1.0, 0.58, 0.09), smoothstep(0.27, 0.34, body));
	c = mix(c, vec3(1.0, 0.86, 0.42), smoothstep(0.46, 0.55, body));
	ALBEDO = c * (1.10 + 1.5 * smoothstep(0.20, 0.60, body));
	ALPHA = smoothstep(0.0, 0.05, body) * 0.94;
}
