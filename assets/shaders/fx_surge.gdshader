shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "nacre_common.gdshaderinc"
// A radial wall that breaks outward from the caster. UV.x circles, UV.y rises.
uniform float progress = 0.0;
uniform float radius = 5.0;
uniform float height = 1.4;
uniform int element = 0; // 0 tide, 1 ember, 2 veil
varying vec2 at;
varying float glance;
void vertex() {
	float a = UV.x * TAU;
	float v = UV.y;
	float reach = 1.0 - pow(1.0 - progress, 2.6);
	float swell = sin(clamp(progress * 1.15, 0.0, 1.0) * PI);
	float lumps = vnoise(vec2(a * 2.6, progress * 3.0 + 5.0)) * 0.55 + vnoise(vec2(a * 7.0, progress * 5.0)) * 0.35;
	float rise = v * height * swell * (0.62 + lumps);
	float curl = element == 0 ? sin(v * 2.3) * 0.55 * v : (element == 1 ? -v * 0.35 : sin(v * 5.0 + a * 3.0 + progress * 6.0) * 0.16);
	float r = radius * mix(0.10, 1.0, reach) + (curl - 0.18) * swell - (1.0 - v) * 0.55;
	vec3 dir = vec3(sin(a), 0.0, cos(a));
	VERTEX = dir * max(r, 0.02) + vec3(0.0, rise, 0.0);
	NORMAL = normalize(dir + vec3(0.0, 0.35, 0.0));
	at = UV;
}
void fragment() {
	float v = at.y;
	float fade = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.58, 1.0, progress));
	float circ = at.x * 46.0;
	float flow = vnoise(vec2(circ, v * 3.0 - TIME * 3.0)) * 0.55 + vnoise(vec2(circ * 2.7, v * 8.0 - TIME * 5.5)) * 0.45;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 color; float alpha;
	if (element == 0) {
		float foam = smoothstep(0.52, 0.78, flow * 0.72 + v * v * 0.62);
		float base = smoothstep(0.16, 0.0, v) * smoothstep(0.30, 0.62, flow);
		color = mix(vec3(0.02, 0.30, 0.34), vec3(0.12, 0.72, 0.70), v * 0.8 + flow * 0.35);
		color = mix(color, vec3(1.15, 1.30, 1.25), max(foam, base));
		color += vec3(0.25, 0.75, 0.70) * rim * 0.5;
		alpha = mix(0.62, 0.96, max(foam, base)) * smoothstep(1.02, 0.80, v + (flow - 0.5) * 0.35);
	} else if (element == 1) {
		float tongue = smoothstep(0.0, 0.55, flow * 1.25 - v * 0.98 + 0.12);
		float lick = vnoise(vec2(circ * 1.6, v * 5.0 - TIME * 6.5));
		float heat = clamp(tongue * (0.30 + lick * 1.05) - v * 0.25, 0.0, 1.0);
		color = mix(vec3(0.42, 0.025, 0.004), vec3(1.05, 0.26, 0.02), smoothstep(0.05, 0.5, heat)) + vec3(0.9, 0.85, 0.30) * smoothstep(0.55, 0.95, heat);
		alpha = tongue * mix(0.55, 0.95, heat);
	} else {
		float ribbon = smoothstep(0.25, 0.65, flow) * smoothstep(1.0, 0.50, v);
		float star = smoothstep(0.90, 0.97, vnoise(vec2(circ * 11.0, v * 42.0 + TIME)));
		color = mix(vec3(0.045, 0.02, 0.12), vec3(0.62, 0.40, 1.25), rim * 0.7 + smoothstep(0.75, 0.95, flow) * 0.8) + vec3(1.1, 0.95, 1.6) * star;
		alpha = clamp(ribbon * 0.85 + star, 0.0, 0.95);
	}
	ALBEDO = color;
	ALPHA = clamp(alpha * fade, 0.0, 1.0);
}
