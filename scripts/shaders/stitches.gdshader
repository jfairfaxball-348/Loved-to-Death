shader_type canvas_item;
// Running stitch, one quad to a stitch and one mesh to a title. UV is in pixels from the middle of the stitch, along and across it.
// COLOR.r is how late it is sewn, COLOR.g is 0 for its shadow, COLOR.b is half its length.
uniform vec4 thread : source_color = vec4(1.0);
uniform float sewn = 1.0;
uniform float thick = 5.0;
varying vec3 info;
void vertex() { info = COLOR.rgb; }
void fragment() {
	float r = thick * 0.5;
	float hl = info.b * 32.0;
	float l = length(vec2(max(abs(UV.x) - hl, 0.0), UV.y));
	float there = step(info.r, sewn) * thread.a * COLOR.a;
	if (info.g < 0.25) {
		COLOR = vec4(0.0, 0.0, 0.0, smoothstep(r * 1.5 + 1.0, r * 0.55, l) * 0.72 * there);
	} else {
		vec2 g = normalize(vec2(dFdx(UV.y), dFdy(UV.y)) + vec2(0.00001));
		float across = clamp(UV.y / r, -1.0, 1.0);
		float lit = dot(g, vec2(-0.50, -0.86)) * across;
		float twist = 0.5 + 0.5 * sin((UV.x + UV.y * 1.1) * 6.2832 / (thick * 0.62));
		float ends = smoothstep(hl + r, hl - r * 0.6, abs(UV.x));
		vec3 c = thread.rgb * (0.64 + 0.16 * info.g + 0.34 * lit + 0.20 * twist);
		c += vec3(1.0, 0.94, 0.86) * 0.26 * smoothstep(0.35, 0.85, lit) * (0.5 + 0.5 * twist);
		COLOR = vec4(c * mix(0.55, 1.0, ends), smoothstep(r + 0.7, r - 0.7, l) * there);
	}
}
