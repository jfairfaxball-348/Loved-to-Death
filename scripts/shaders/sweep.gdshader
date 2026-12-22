shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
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
	float fade = 1.0 - progress * progress;
	float a;
	vec3 c = paint.rgb;
	if (shape.w == 0.0) {
		float body = smoothstep(0.0, 0.9, UV.y) * smoothstep(1.0, 0.94, UV.y);
		float rim = smoothstep(0.84, 0.95, UV.y) * smoothstep(1.0, 0.97, UV.y);
		a = (body * 0.35 + rim * 0.9) * fade;
	} else {
		// A crescent: broad and bright where the limb is, drawn out to a thread behind it.
		float u = shape.w > 0.0 ? UV.x : 1.0 - UV.x;
		float behind = progress * 1.45 - u;
		float trail = behind < 0.0 ? 0.0 : exp(-behind * 3.2) * smoothstep(0.0, 0.05, behind);
		float inner = mix(0.05, 0.93, clamp(behind * 1.5, 0.0, 1.0));
		float body = smoothstep(inner, 1.0, UV.y) * smoothstep(1.0, 0.985, UV.y);
		float edge = smoothstep(0.86, 0.97, UV.y) * smoothstep(1.0, 0.985, UV.y);
		float ends = shape.z > 3.0 ? 1.0 : smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
		a = trail * (body * 0.42 + edge) * ends * fade;
		c = mix(c, vec3(1.0, 0.97, 0.90), edge * 0.55);
	}
	ALBEDO = c;
	ALPHA = clamp(paint.a * a, 0.0, 1.0);
}
