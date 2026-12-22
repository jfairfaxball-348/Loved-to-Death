shader_type spatial;
// The attic itself: old floorboards in the dark, under everything the toys have built.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = w.x / 3.4;
	float plank = floor(x);
	float along = w.z / 15.0 + fract(plank * 0.618) * 3.0;
	float piece = floor(along);
	float id = fract(sin(plank * 12.9898 + piece * 78.233) * 43758.5453);
	float grain = texture(noise_tex, vec2(w.x * 0.42 + id * 7.0, w.z * 0.030 + id * 3.0)).r;
	float fine = texture(noise_tex, vec2(w.x * 1.9 + id, w.z * 0.11)).g;
	float gap = smoothstep(0.0, 0.018, min(fract(x), 1.0 - fract(x))) * smoothstep(0.0, 0.004, min(fract(along), 1.0 - fract(along)));
	vec3 c = mix(vec3(0.060, 0.038, 0.030), vec3(0.135, 0.090, 0.066), grain * 0.7 + fine * 0.3);
	ALBEDO = c * (0.70 + 0.45 * id) * mix(0.12, 1.0, gap);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
}
