shader_type canvas_item;
// The Favourite's satin ribbon. k is how much of it is left, and the cut end frays.
uniform float k = 1.0;
uniform vec2 box = vec2(1080.0, 120.0);
uniform float wide = 980.0;
varying vec2 px;

float wave(float x) { return sin(x * 0.011 + TIME * 1.1) * 4.0 + sin(x * 0.027 - TIME * 0.7) * 1.8; }

vec4 over(vec4 a, vec4 b) {
	float o = b.a + a.a * (1.0 - b.a);
	return vec4((b.rgb * b.a + a.rgb * a.a * (1.0 - b.a)) / max(o, 0.0001), o);
}

void vertex() { px = UV * box; }

void fragment() {
	float x = px.x;
	float y = px.y - box.y * 0.5;
	float end = wide * k;
	float w = wave(x);
	vec4 c = vec4(0.0);
	// Where the ribbon used to be.
	float dash = step(fract(x / 19.6), 0.46) * step(end + 34.0, x) * step(x, wide);
	c = vec4(0.62, 0.72, 0.95, dash * 0.30 * smoothstep(1.6, 0.6, abs(y - w)));
	// Its shadow, then the satin.
	float on = smoothstep(end + 0.6, end - 0.6, x);
	c = over(c, vec4(0.0, 0.0, 0.0, 0.38 * on * smoothstep(19.0, 15.0, abs(y - w - 6.0))));
	float sheen = pow(0.5 + 0.5 * sin(x * 0.035 + TIME * 0.9), 3.0);
	float fold = 0.88 + 0.12 * sin((y - w) * 0.16 + x * 0.004);
	vec3 satin = mix(vec3(0.075, 0.185, 0.47), vec3(0.46, 0.62, 0.95), sheen * 0.75) * fold;
	c = over(c, vec4(satin, on * smoothstep(17.5, 16.3, abs(y - w))));
	c = over(c, vec4(0.92, 0.76, 0.42, 0.85 * on * smoothstep(1.4, 0.5, abs(abs(y - w) - 13.3)) * step(fract(x / 9.0), 0.62)));
	// Mended here before: the two places it will give way.
	for (int m = 0; m < 2; m++) {
		float at = wide * (m == 0 ? 0.60 : 0.25);
		for (int i = 0; i < 3; i++) {
			vec2 d = vec2(x - at, y - wave(at) + 9.0 - float(i) * 9.0);
			float line = smoothstep(2.0, 0.9, abs(d.y - d.x * 0.4)) * smoothstep(6.0, 5.0, abs(d.x));
			c = over(c, vec4(0.97, 0.91, 0.80, line * step(at, end)));
		}
	}
	// The end is coming undone.
	if (k < 0.995 && k > 0.0 && x > end - 1.0) {
		for (int i = 0; i < 17; i++) {
			float f = float(i);
			float len = 16.0 + 42.0 * abs(sin(f * 12.9)) * (1.25 - k);
			float q = (x - end) / len;
			if (q > 1.0) { continue; }
			float ty = wave(end) - 16.0 + 32.0 * f / 16.0 + q * q * (9.0 + 12.0 * sin(f * 4.1)) + sin(TIME * 2.0 + f + q * 4.0) * 2.4 * q;
			vec3 tone = i % 4 == 0 ? vec3(0.92, 0.76, 0.42) : mix(vec3(0.16, 0.30, 0.66), vec3(0.45, 0.60, 0.95), fract(f * 0.37));
			c = over(c, vec4(tone, smoothstep(1.7, 0.6, abs(y - ty)) * (1.0 - q * 0.4)));
		}
	}
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
