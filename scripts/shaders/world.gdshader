shader_type spatial;
render_mode cull_back;
#include "res://scripts/shaders/fabric.gdshaderinc"

// xyz is Scrap, w is how wide a hole to cut in anything standing in front of him.
global uniform vec4 cut_focus;
instance uniform vec4 tone = vec4(1.0, 1.0, 1.0, 0.0); // tint, glow
uniform bool cutaway = false;
varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_p = v_world;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	if (cutaway && cut_focus.w > 0.0) {
		vec3 f = (VIEW_MATRIX * vec4(cut_focus.xyz, 1.0)).xyz;
		if (VERTEX.z > f.z + 0.75 && v_world.y > 0.35) {
			vec2 off = VERTEX.xy * (f.z / VERTEX.z) - f.xy;
			float gone = 1.0 - smoothstep(cut_focus.w * 0.62, cut_focus.w, length(off));
			float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (gone > dither + 0.02) {
				discard;
			}
		}
	}
	vec4 a;
	vec3 n;
	cloth(v_p, normalize(v_n), floor(UV.x + 0.5), a, n);
	vec3 tint = pow(COLOR.rgb, vec3(2.2)) * tone.rgb;
	float gloss = COLOR.a;
	float groove = exp(-pow(UV2.x / 0.022, 2.0));
	float ao = UV.y * mix(1.0, 0.45, groove);
	v_soft = gloss * 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = tint * a.rgb * 2.0 * mix(0.35, 1.0, ao);
	ROUGHNESS = clamp(a.a * mix(0.16, 1.0, gloss), 0.05, 1.0);
	METALLIC = gloss < 0.13 ? 0.6 : 0.0;
	SPECULAR = 0.4;
	AO = ao;
	EMISSION = ALBEDO * tone.a;
}

void light() {
	cloth_light(NORMAL, VIEW, LIGHT, LIGHT_COLOR, ATTENUATION, ROUGHNESS, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
