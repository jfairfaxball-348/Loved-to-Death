shader_type canvas_item;
// The edge of the world coming unpicked. k is how close Scrap is to gone.
uniform float k = 0.0;
uniform float hurt = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = min(1.0 - abs(p.x), (1.0 - abs(p.y)) * 0.75);
	float along = abs(p.x) > 1.0 - (1.0 - abs(p.y)) * 0.75 ? UV.y : UV.x * 1.78;
	float strand = texture(noise_tex, vec2(along * 2.6, edge * 0.22 + TIME * 0.006)).r;
	float fine = texture(noise_tex, vec2(along * 9.0, edge * 0.5 - TIME * 0.004)).g;
	float reach = k * (0.05 + 0.42 * strand * strand + 0.16 * fine);
	float cloth = k > 0.001 ? smoothstep(reach, reach * 0.35, edge) : 0.0;
	float hair = k > 0.001 ? smoothstep(0.045, 0.0, abs(edge - reach * (0.9 + 0.5 * fine))) * step(0.52, fine) : 0.0;
	float corner = smoothstep(0.95, 1.75, length(p * vec2(1.0, 0.92))) * 0.55;
	float pain = hurt * smoothstep(0.34, 0.0, edge) * 0.55;
	vec3 c = mix(vec3(0.02, 0.008, 0.018), vec3(0.55, 0.05, 0.09), clamp(pain * 1.4 - cloth, 0.0, 1.0));
	c = mix(c, vec3(0.80, 0.70, 0.58), hair * 0.75);
	COLOR = vec4(c, clamp(max(max(cloth, corner), max(pain, hair * 0.8)), 0.0, 1.0));
}
