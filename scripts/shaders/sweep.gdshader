shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A flat fan bent into shape here: swings, shockwaves and rings are the same mesh.
instance uniform vec4 shape = vec4(1.0, 2.0, 1.57, 0.0); // inner radius, outer radius, half angle, side
instance uniform vec4 paint = vec4(1.0);
instance uniform float progress = 0.0;
void vertex() {
	float a = (UV.x * 2.0 - 1.0) * shape.z;
	float r = mix(shape.x, shape.y, UV.y);
	VERTEX = vec3(sin(a) * r, VERTEX.y, cos(a) * r);
}
void fragment() {
	float u = shape.w > 0.0 ? UV.x : 1.0 - UV.x;
	float head = progress * 1.7;
	float trail = shape.w == 0.0 ? 1.0 : smoothstep(head - 0.85, head, u) * step(u, head);
	float band = smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float ends = shape.z > 3.0 ? 1.0 : smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	ALBEDO = paint.rgb;
	ALPHA = paint.a * trail * band * ends * (1.0 - progress * progress);
}
