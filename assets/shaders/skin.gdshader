shader_type spatial;
render_mode cull_back;
#include "nacre_common.gdshaderinc"
// Living skin. Tone is pigment over blood, not a tint: thin and flushed places
// redden, dark complexions keep their undertone, and light bleeds red into shadow.
uniform sampler2D color_map : filter_linear_mipmap_anisotropic; // detail, blood, hair, oil
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic; // cavity, normal y, thinness, normal x
uniform vec4 tone : source_color = vec4(0.72, 0.52, 0.40, 1.0);
uniform vec4 hair_tone : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float shadow_hair = 1.0;
uniform float camera_visibility : hint_range(0.0, 1.0) = 1.0;
// Head-space travel of the lids; zero except during a blink.
uniform vec3 blink_down = vec3(0.0);
uniform vec3 blink_out = vec3(0.0);
varying vec3 scatter;
varying float gloss;
varying float thin;
void vertex() { VERTEX += blink_down * UV2.x + blink_out * UV2.y; }
float grain4(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
void fragment() {
	if (camera_visibility < grain4(FRAGCOORD.xy)) discard;
	vec4 c = texture(color_map, UV);
	vec4 d = texture(detail_map, UV);
	float light_skin = smoothstep(0.02, 0.42, dot(tone.rgb, vec3(0.3, 0.6, 0.1)));
	vec3 flesh = tone.rgb * pow(c.r * 2.0, 1.25);
	vec3 flushed = flesh * mix(vec3(1.08, 0.80, 0.80), vec3(1.03, 0.66, 0.65), light_skin);
	flesh = mix(flesh, flushed, clamp(c.g * 1.05, 0.0, 1.0));
	float strands = c.b * shadow_hair;
	flesh = mix(flesh, hair_tone.rgb * 0.75, clamp(strands * 0.88, 0.0, 0.92));
	ALBEDO = flesh * mix(vec3(0.62, 0.48, 0.44), vec3(1.0), d.r);
	vec2 bump = d.ag * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (TANGENT * bump.x + BINORMAL * bump.y));
	gloss = c.a;
	thin = d.b;
	scatter = mix(vec3(0.07, 0.052, 0.045), vec3(0.115, 0.075, 0.060), light_skin) * (1.0 - strands * 0.7);
	ROUGHNESS = mix(0.62, 0.36, gloss);
	SPECULAR = 0.36;
	AO = d.r;
	AO_LIGHT_AFFECT = 0.0;
}
float lobe(float ndh, float rough) { float a = rough * rough; float q = ndh * ndh * (a * a - 1.0) + 1.0; return a * a / (PI * q * q); }
void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Red travels furthest under the surface, so it wraps past the terminator.
	vec3 wrapped = clamp((vec3(ndl) + scatter) / ((1.0 + scatter) * (1.0 + scatter)), 0.0, 1.0);
	vec3 lit = pow(vec3(max(ATTENUATION, 0.0001)), vec3(0.94, 1.0, 1.02));
	DIFFUSE_LIGHT += wrapped * lit * LIGHT_COLOR / PI;
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 3.0) * max(thin - 0.16, 0.0);
	DIFFUSE_LIGHT += through * vec3(1.0, 0.24, 0.11) * LIGHT_COLOR * ATTENUATION * 0.45 / PI;
	// Two oil lobes: a broad sheen and a tight one over it.
	vec3 h = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, h), 0.0);
	float f = 0.028 + 0.972 * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	float rough = mix(0.62, 0.40, gloss);
	float spec = mix(lobe(ndh, rough), lobe(ndh, rough * 0.62), 0.22 + 0.25 * gloss);
	float visible = 0.25 / max(mix(max(ndl, 0.0), 1.0, rough * 0.5) * mix(max(dot(NORMAL, VIEW), 0.0), 1.0, rough * 0.5), 0.08);
	SPECULAR_LIGHT += spec * visible * f * max(ndl, 0.0) * LIGHT_COLOR * ATTENUATION * mix(0.75, 1.15, gloss);
}
