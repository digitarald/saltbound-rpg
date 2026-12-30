shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "nacre_common.gdshaderinc"
// Sword wake: a bright leading edge that thins into torn, tinted air.
uniform vec4 tint : source_color = vec4(0.5, 0.95, 0.88, 1.0);
uniform float progress = 0.0;
void fragment() {
	float head = progress * 1.75;
	float behind = head - UV.x;
	float trail = smoothstep(0.0, 0.03, behind) * (1.0 - smoothstep(0.22, 0.95, behind));
	float edge = UV.y;
	float torn = vnoise(vec2(UV.x * 9.0 - progress * 4.0, edge * 13.0));
	float body = smoothstep(0.05, 0.95, edge) * smoothstep(0.20, 0.62, torn * 0.6 + edge * 0.65);
	float lip = smoothstep(0.86, 0.95, edge) * smoothstep(1.0, 0.975, edge);
	float taper = pow(sin(clamp(UV.x, 0.0, 1.0) * PI), 0.45);
	vec3 color = mix(tint.rgb * 1.35, vec3(1.9, 1.85, 1.65), clamp(lip + pow(edge, 7.0) * 0.6, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp((body * 0.95 + lip) * trail * taper, 0.0, 0.95);
}
