shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.012, 0.006, 0.012);
	ALPHA = 0.62 * pow(clamp(1.0 - r, 0.0, 1.0), 1.4);
}
