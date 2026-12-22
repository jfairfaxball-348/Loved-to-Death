shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.x, p.y) + TIME * 0.5;
	float dash = smoothstep(0.10, 0.22, abs(fract(a * 14.0 / 6.28318) - 0.5));
	float ring = smoothstep(0.045, 0.02, abs(r - 0.86)) * dash;
	float glow = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * (0.30 + 0.08 * sin(TIME * 3.0));
	ALBEDO = vec3(1.0, 0.74, 0.32) * (ring * 0.9 + glow);
}
