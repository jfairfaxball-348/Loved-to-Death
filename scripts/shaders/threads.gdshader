shader_type canvas_item;
// Threads hanging in from the edge of the screen as Scrap runs low. One mesh, moved entirely here.
// Each vertex starts at its thread's root: UV.x is how far along the thread, UV.y which side of it.
uniform float k = 0.0;
uniform vec2 screen = vec2(1920.0, 1080.0);
varying float side;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

vec2 lie(vec2 at, vec2 inward, float q, float seed, float t) {
	float r = hash(seed);
	float len = (60.0 + 300.0 * r * r * r + 90.0 * r) * k;
	float curl = (0.35 + r) * (hash(seed + 3.1) > 0.5 ? 1.0 : -1.0);
	float bend = sin(q * (2.6 + 3.0 * r) + seed) - sin(seed);
	vec2 across = vec2(-inward.y, inward.x);
	return at + inward * len * q * (1.0 - 0.12 * q) + across * (bend * len * 0.20 * curl + sin(t * 1.1 + seed + q * 2.0) * 3.0 * q);
}

void vertex() {
	vec2 at = VERTEX;
	vec2 inward = vec2(1.0, 0.0);
	float near = at.x;
	if (screen.x - at.x < near) { near = screen.x - at.x; inward = vec2(-1.0, 0.0); }
	if (at.y < near) { near = at.y; inward = vec2(0.0, 1.0); }
	if (screen.y - at.y < near) { inward = vec2(0.0, -1.0); }
	float seed = at.x * 0.0131 + at.y * 0.0177 + 1.0;
	vec2 a = lie(at, inward, UV.x, seed, TIME);
	vec2 b = lie(at, inward, UV.x + 0.02, seed, TIME);
	vec2 along = normalize(b - a + vec2(0.0001));
	side = UV.y;
	VERTEX = a + vec2(-along.y, along.x) * UV.y * (1.7 + 1.5 * hash(seed + 7.7));
}

void fragment() {
	float s = abs(side);
	COLOR = vec4(COLOR.rgb * mix(1.0, 0.45, smoothstep(0.25, 0.9, s)), smoothstep(1.0, 0.45, s) * clamp(k * 2.4, 0.0, 0.95));
}
