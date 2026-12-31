shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;
#include "nacre_common.gdshaderinc"
// A standing wave, held up by one tired person. UV.x runs along the harbor,
// UV.y from the sea to the crest. `strength` is how well she is holding it.
uniform float height = 9.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D water_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float crest;
void vertex() {
	float v = UV.y;
	float along = UV.x * 74.0;
	float swell = vnoise(vec2(along * 0.11 + TIME * 0.22, TIME * 0.16)) * 0.75 + vnoise(vec2(along * 0.37 - TIME * 0.35, 4.0)) * 0.35;
	float ends = smoothstep(0.0, 0.13, UV.x) * smoothstep(1.0, 0.87, UV.x);
	float tall = height * (0.62 + swell * 0.52) * mix(0.35, 1.0, ends) * mix(0.72, 1.0, strength);
	// Upright while she has it; the lip reaches for the houses when she slips.
	float curl = mix(4.8, 1.5, strength) * pow(v, 2.6) - 1.3 * sin(v * PI) * mix(0.5, 1.0, strength);
	vec3 inward = -NORMAL;
	VERTEX += inward * curl + vec3(0.0, tall * sin(v * 1.42) / sin(1.42) - 1.2 * (1.0 - v), 0.0);
	VERTEX += inward * (vnoise(vec2(along * 0.8, v * 5.0 - TIME * 1.1)) - 0.5) * 0.55 * v;
	crest = v;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
// Something with a tail, going the other way about its evening.
float fish(vec2 p, float turn) {
	p.x *= turn;
	float body = length(p * vec2(1.0, 2.6)) - 0.20;
	float tail = max(abs(p.y) - (p.x - 0.16) * 0.9, p.x - 0.34);
	tail = max(tail, 0.16 - p.x);
	return smoothstep(0.03, -0.02, min(body, tail));
}
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 view = normalize(world - eye);
	vec3 n = normalize(cross(dFdy(world), dFdx(world)));
	if (dot(n, view) > 0.0) n = -n;
	vec2 at = vec2(UV.x * 74.0, crest * 9.0);
	vec4 a = texture(water_detail, at / 7.0 - vec2(0.02, 0.17) * TIME);
	vec4 b = texture(water_detail, at / 2.7 + vec2(0.03, -0.30) * TIME);
	vec2 ripple = (a.rg - 0.5) * 0.7 + (b.rg - 0.5) * 0.45;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	n = normalize(n + side * ripple.x + vec3(0.0, 1.0, 0.0) * ripple.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// The moon stands behind it, so the thin upper water lights like glass.
	float through = pow(max(dot(view, sun_direction), 0.0), 2.2);
	float thin = smoothstep(0.15, 1.0, crest);
	vec3 deep = mix(vec3(0.002, 0.018, 0.026), vec3(0.006, 0.075, 0.086), thin);
	deep += vec3(0.05, 0.34, 0.32) * thin * (0.16 + through * 1.15) * (0.65 + 0.6 * a.r);
	vec2 q = at * vec2(0.36, 0.55) + vec2(TIME * 0.10, sin(TIME * 0.3 + at.x * 0.1) * 0.2);
	vec2 cell = floor(q);
	float who = hash12(cell + 2.0);
	float swim = who > 0.80 ? fish(fract(q) - 0.5 + vec2(0.0, sin(TIME * 1.3 + who * 40.0) * 0.06), who > 0.9 ? 1.0 : -1.0) : 0.0;
	deep *= 1.0 - swim * 0.72 * smoothstep(0.95, 0.75, crest);
	// Foam is dragged upward over the face and torn off at the lip.
	float veins = smoothstep(0.52, 0.80, a.a * 0.75 + b.a * 0.45 + crest * 0.16 - 0.10);
	float lip = smoothstep(0.80, 0.97, crest + (b.a - 0.5) * 0.30);
	float foot = smoothstep(0.16, 0.02, crest + (a.a - 0.5) * 0.16);
	float foam = clamp(veins * 0.38 + lip + foot * 0.85, 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(-view, n), 0.0, 1.0), 5.0);
	ALBEDO = vec3(0.82, 0.90, 0.92) * foam;
	EMISSION = deep * (1.0 - foam) * (1.0 - fresnel) + vec3(0.02, 0.26, 0.25) * (veins * 0.35 + lip * 0.25) * mix(1.7, 0.8, strength);
	ROUGHNESS = mix(0.10, 0.7, foam);
	SPECULAR = 0.5;
	FOG = nacre_fog(world, eye);
	FOG.a *= 0.75;
}
