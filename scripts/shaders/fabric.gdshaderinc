// Cloth sampling and lighting shared by the characters and the cathedral.
uniform sampler2DArray fabric_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray fabric_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.0;
uniform float bump = 1.0;
uniform float fuzz = 0.9;

varying vec3 v_p;
varying vec3 v_n;
varying float v_soft;

// Triplanar cloth: nothing in the game needs unwrapped UVs.
void cloth(vec3 p, vec3 n, float layer, out vec4 alb, out vec3 nn) {
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 ux = vec3(p.zy * tile, layer), uy = vec3(p.xz * tile, layer), uz = vec3(p.xy * tile, layer);
	alb = texture(fabric_albedo, ux) * w.x + texture(fabric_albedo, uy) * w.y + texture(fabric_albedo, uz) * w.z;
	vec2 tx = texture(fabric_normal, ux).xy * 2.0 - 1.0;
	vec2 ty = texture(fabric_normal, uy).xy * 2.0 - 1.0;
	vec2 tz = texture(fabric_normal, uz).xy * 2.0 - 1.0;
	nn = normalize(n + bump * (vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.xy, 0.0) * w.z));
}

// Soft wrap, a fuzzy edge that catches the light, and a small highlight for buttons and satin.
void cloth_light(vec3 nrm, vec3 view, vec3 to_light, vec3 colour, float att, float rough, inout vec3 diff, inout vec3 spec) {
	float nl = dot(nrm, to_light);
	float wrap = 0.38 * v_soft;
	float d = clamp((nl + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
	float edge = pow(1.0 - clamp(dot(nrm, view), 0.0, 1.0), 2.6);
	float halo = edge * smoothstep(-0.55, 0.65, nl) * fuzz * v_soft;
	diff += colour * att * (d + halo) / PI;
	vec3 h = normalize(to_light + view);
	float a2 = pow(max(rough, 0.09), 4.0);
	float nh = max(dot(nrm, h), 0.0);
	float q = nh * nh * (a2 - 1.0) + 1.0;
	spec += colour * att * max(nl, 0.0) * a2 / (PI * q * q) * 0.035;
}
