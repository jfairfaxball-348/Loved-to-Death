shader_type canvas_item;
// Cuts the doll out of card: a pale margin round the figure and a soft shadow behind it.
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float rim = c.a, shade = 0.0;
	for (int i = 0; i < 16; i++) {
		vec2 d = vec2(cos(float(i) * 0.3927), sin(float(i) * 0.3927)) * TEXTURE_PIXEL_SIZE;
		rim = max(rim, texture(TEXTURE, UV + d * 5.5).a);
		shade = max(shade, texture(TEXTURE, UV + d * 6.5 - vec2(2.0, 7.0) * TEXTURE_PIXEL_SIZE).a);
	}
	vec3 card = vec3(0.95, 0.88, 0.76);
	vec3 rgb = mix(card, c.rgb / max(c.a, 0.001), smoothstep(0.3, 0.9, c.a));
	float a = smoothstep(0.35, 0.65, rim);
	COLOR = vec4(mix(vec3(0.0), rgb, a), max(a, shade * 0.45));
}
