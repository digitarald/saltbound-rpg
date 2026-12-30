shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "nacre_common.gdshaderinc"
// Living stone over the authored, skinned body. UV-space veins and fissures
// move with the anatomy; sea-light shows through where the oath has cracked it.
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic, hint_default_white;
uniform bool has_normal = false;
uniform bool skin_page = false; // baked skin packs its normal in alpha and green
uniform vec4 stone : source_color = vec4(0.80, 0.78, 0.72, 1.0);
uniform vec4 vein : source_color = vec4(0.32, 0.38, 0.40, 1.0);
uniform vec4 grime : source_color = vec4(0.13, 0.20, 0.17, 1.0);
uniform vec4 glow : source_color = vec4(0.30, 0.95, 0.85, 1.0);
uniform float glow_energy = 1.5;
uniform float crack_scale = 26.0;
uniform float crack_amount = 0.6;
uniform float grime_amount = 0.4;
uniform float gloss = 0.0;
uniform float flash = 0.0;
uniform float mist_from = -1.0;
uniform float mist_to = -1.0;
varying float lift;
void vertex() { lift = VERTEX.y; }
vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float fissure(vec2 p) {
	p += (vec2(vnoise(p * 1.7), vnoise(p * 1.7 + 31.0)) - 0.5) * 0.9;
	vec2 cell = floor(p), f = fract(p);
	float near = 9.0, next = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + hash22(cell + g) - f);
		if (d < near) { next = near; near = d; } else if (d < next) { next = d; }
	}
	return next - near;
}
void fragment() {
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float mist = mist_to > 0.0 ? smoothstep(mist_from, mist_to, lift + (vnoise(UV * 26.0 + TIME * 0.35) - 0.5) * 0.16) : 1.0;
	if (mist < grain) discard;
	vec3 painted = texture(base_map, UV).rgb;
	if (skin_page) painted = painted.rrr;
	// Keep the sculpted value structure of the paint, never its hue.
	float carve = clamp(pow(dot(painted, vec3(0.3, 0.6, 0.1)) / 0.22, 0.45), 0.35, 1.45);
	float cloud = vnoise(UV * 9.0) * 0.5 + vnoise(UV * 23.0 + 4.0) * 0.3 + vnoise(UV * 71.0) * 0.2;
	float line = 1.0 - smoothstep(0.0, 0.10, abs(vnoise(UV * 13.0 + cloud * 2.2) - 0.5));
	vec3 color = stone.rgb * mix(0.72, 1.10, carve * 0.62 + cloud * 0.35);
	color = mix(color, vein.rgb, line * 0.42 * smoothstep(0.35, 0.7, cloud));
	float d = fissure(UV * crack_scale);
	float zone = smoothstep(1.0 - crack_amount, 1.12 - crack_amount * 0.7, vnoise(UV * 5.5 + 11.0) * 0.7 + cloud * 0.4);
	float open = (1.0 - smoothstep(0.010, 0.045, d)) * zone;
	float halo = (1.0 - smoothstep(0.0, 0.20, d)) * zone;
	float moss = smoothstep(0.42, 0.75, 1.08 - carve * 0.55 + cloud * 0.35 - 0.30) * grime_amount;
	color = mix(color, grime.rgb, moss);
	color *= 1.0 - open * 0.85;
	ALBEDO = color;
	METALLIC = 0.0;
	ROUGHNESS = clamp(0.58 - gloss + moss * 0.3 + (cloud - 0.5) * 0.25, 0.12, 1.0);
	SPECULAR = 0.5;
	if (has_normal) { vec4 n = texture(normal_map, UV); NORMAL_MAP = skin_page ? vec3(n.ag, 1.0) : n.rgb; NORMAL_MAP_DEPTH = 1.35; }
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float pulse = 0.72 + 0.28 * sin(TIME * 1.9 - lift * 3.5);
	EMISSION = glow.rgb * glow_energy * (open * 1.25 + halo * halo * 0.045) * pulse;
	EMISSION += glow.rgb * (1.0 - mist) * 0.45;
	EMISSION += vec3(0.62, 0.95, 0.88) * flash * (0.22 + pow(1.0 - facing, 2.0));
	BACKLIGHT = stone.rgb * 0.10;
	RIM = 0.08;
	RIM_TINT = 0.4;
}
