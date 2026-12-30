shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "nacre_common.gdshaderinc"
uniform vec3 core : source_color = vec3(1.0, 0.80, 0.42);
uniform vec3 outer : source_color = vec3(1.0, 0.24, 0.04);
uniform float power = 1.4;
varying float phase;
void vertex() {
	phase = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.61) * 20.0;
	// Upright billboard: turn about Y only so flames stay rooted.
	vec3 look = normalize(vec3(INV_VIEW_MATRIX[3].x - MODEL_MATRIX[3].x, 0.0, INV_VIEW_MATRIX[3].z - MODEL_MATRIX[3].z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * s, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(look * s, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 1.7 + phase;
	float n = vnoise(vec2(p.x * 5.0, p.y * 3.2 - t * 1.6)) * 0.6 + vnoise(vec2(p.x * 11.0 + 4.0, p.y * 7.0 - t * 2.9)) * 0.4;
	p.x += (n - 0.5) * 0.34 * p.y;
	float width = 0.30 * sqrt(clamp(p.y * 7.0, 0.0, 1.0)) * (1.0 - p.y) ;
	float body = smoothstep(width, width * 0.15, abs(p.x) + (n - 0.42) * 0.17 * (0.4 + p.y));
	body *= smoothstep(0.0, 0.05, p.y) * (1.0 - smoothstep(0.55, 0.98, p.y + n * 0.25));
	float heat = clamp(body * 1.4 - p.y * 0.8, 0.0, 1.0);
	ALBEDO = mix(outer, core, heat) * power * body;
	ALPHA = body;
	FOG = vec4(0.0);
}
