shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
varying float h;
void vertex() {
	h = clamp(VERTEX.y / 0.34, 0.0, 1.0);
	vec3 w = MODEL_MATRIX[3].xyz;
	float t = TIME * 7.0 + w.x * 3.1 + w.z * 1.7;
	VERTEX.x += sin(t + h * 3.0) * 0.030 * h * h;
	VERTEX.z += sin(t * 1.3 + h * 2.0) * 0.022 * h * h;
	VERTEX.y *= 1.0 + 0.13 * sin(t * 1.9);
}
void fragment() {
	vec3 c = mix(vec3(1.0, 0.83, 0.42), vec3(1.0, 0.36, 0.06), smoothstep(0.35, 1.0, h));
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = c * (1.5 + 2.4 * core);
}
