shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Danger, tacked out on the floor in red thread. The cloth fills in as the blow comes.
instance uniform vec4 shape = vec4(0.0, 1.0, 1.0, 0.0); // kind 0 circle 1 arc 2 lane, reach, half angle or half width, progress
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float k = shape.w, d, along, fill;
	if (shape.x < 1.5) {
		p *= shape.y;
		float r = length(p), a = atan(p.x, p.y);
		float side = shape.x > 0.5 ? (shape.z - abs(a)) * r : 9.0;
		d = min(shape.y - 0.06 - r, side);
		along = (shape.y - r < side) ? a * shape.y : r;
		fill = step(r, shape.y * k);
	} else {
		p = vec2(p.x * shape.z, (p.y * 0.5 + 0.5) * shape.y);
		float side = shape.z - 0.05 - abs(p.x);
		float ends = min(p.y - 0.05, shape.y - 0.05 - p.y);
		d = min(side, ends);
		along = side < ends ? p.y : p.x;
		fill = step(p.y, shape.y * k);
	}
	float dash = smoothstep(0.12, 0.20, abs(fract(along * 1.9) - 0.5));
	float line = smoothstep(0.055, 0.03, abs(d - 0.04)) * dash;
	float body = step(0.0, d) * (0.10 + 0.22 * fill);
	ALBEDO = mix(vec3(0.60, 0.05, 0.08), vec3(1.0, 0.20, 0.16), line);
	ALPHA = clamp(max(line * 0.95, body) * smoothstep(0.0, 0.12, k), 0.0, 1.0);
}
