shader_type canvas_item;
// The edge of the world coming unpicked. k is how close Scrap is to gone. The loose threads are drawn over this.
uniform float k = 0.0;
uniform float hurt = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = min(1.0 - abs(p.x), (1.0 - abs(p.y)) * 0.75);
	float along = abs(p.x) > 1.0 - (1.0 - abs(p.y)) * 0.75 ? UV.y : UV.x * 1.78;
	float rag = texture(noise_tex, vec2(along * 1.1, 0.31)).r;
	float weave = texture(noise_tex, vec2(along * 5.0, edge * 0.35)).g;
	float reach = k * (0.035 + 0.13 * rag + 0.05 * weave);
	float cloth = k > 0.001 ? smoothstep(reach, reach * 0.55, edge) : 0.0;
	float gloom = k * smoothstep(0.42, 0.0, edge) * 0.55;
	float corner = smoothstep(0.95, 1.75, length(p * vec2(1.0, 0.92))) * 0.55;
	float pain = hurt * smoothstep(0.34, 0.0, edge) * 0.55;
	vec3 c = mix(vec3(0.02, 0.008, 0.018), vec3(0.55, 0.05, 0.09), clamp(pain * 1.4 - cloth, 0.0, 1.0));
	COLOR = vec4(c, clamp(max(max(cloth, gloom), max(corner, pain)), 0.0, 1.0));
}
