shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "nacre_common.gdshaderinc"
// Heavy cloth that becomes sea at the hem. UV.y runs from binding to hem.
uniform vec4 upper : source_color = vec4(0.78, 0.76, 0.70, 1.0);
uniform vec4 lower : source_color = vec4(0.05, 0.32, 0.34, 1.0);
uniform vec4 glow : source_color = vec4(0.30, 0.95, 0.85, 1.0);
uniform float glow_energy = 1.0;
uniform float turn = 0.55;
uniform float tatter = 0.35;
uniform float sway = 0.05;
uniform float travel = 0.0;
uniform float flash = 0.0;
uniform float camera_visibility = 1.0;
varying vec2 weave;
void vertex() {
	float v = UV.y;
	float a = UV.x * TAU;
	float free = v * v;
	vec3 push = vec3(sin(TIME * 1.5 + a * 2.0 - v * 4.0), 0.0, cos(TIME * 1.2 + a * 3.0 - v * 3.2)) * sway * free;
	push.z -= travel * free * 0.55;
	push.y += travel * free * 0.10 + sin(a * 7.0 + TIME * 1.1) * 0.012 * free;
	VERTEX += push;
	weave = UV;
}
void fragment() {
	float v = weave.y;
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float n = vnoise(vec2(weave.x * 34.0, v * 7.0 - TIME * 0.5)) * 0.6 + vnoise(vec2(weave.x * 90.0, v * 17.0 - TIME * 0.9)) * 0.4;
	float hem = 1.0 - smoothstep(1.0 - tatter, 1.02, v + (n - 0.5) * tatter * 1.3);
	if (hem * camera_visibility < grain * 0.96 + 0.02) discard;
	float sea = smoothstep(turn - 0.28, turn + 0.30, v + (n - 0.5) * 0.34);
	vec3 color = mix(upper.rgb * (0.85 + 0.25 * vnoise(weave * vec2(120.0, 40.0))), lower.rgb, sea);
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float edge = pow(1.0 - facing, 2.6);
	float foam = smoothstep(0.62, 0.86, n + v * 0.30 - 0.05) * sea;
	color = mix(color, vec3(0.80, 0.92, 0.90), foam * 0.65);
	ALBEDO = color * mix(0.35, 1.0, COLOR.r);
	ROUGHNESS = mix(0.74, 0.16, sea * (1.0 - foam));
	SPECULAR = 0.5;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = mix(color * 0.25, lower.rgb * 1.6, sea);
	EMISSION = glow.rgb * glow_energy * (edge * sea * 0.8 + foam * 0.20 + smoothstep(0.35, 0.0, hem) * 0.5);
	EMISSION += vec3(0.62, 0.95, 0.88) * flash * (0.2 + edge);
}
