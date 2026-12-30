shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "nacre_common.gdshaderinc"
// Air torn by a real edge. UV.x is age, 0 at the blade; UV.y runs hilt to point.
// UV2.x is distance swept, so streaks stay put while the ribbon grows.
uniform vec4 tint : source_color = vec4(1.0, 0.88, 0.62, 1.0);
void fragment() {
	float fresh = 1.0 - clamp(UV.x, 0.0, 1.0);
	float edge = clamp(UV.y, 0.0, 1.0);
	float streak = vnoise(vec2(UV2.x * 1.6, edge * 15.0)) * 0.65 + vnoise(vec2(UV2.x * 3.4 + 7.0, edge * 37.0)) * 0.35;
	// Older air survives only near the point, where the edge moved fastest.
	float body = smoothstep(1.0 - fresh * 1.05, 1.25 - fresh * 0.55, edge * 0.8 + streak * 0.42);
	float lip = smoothstep(0.86, 0.96, edge) * smoothstep(1.0, 0.975, edge);
	ALBEDO = mix(tint.rgb * 1.30, vec3(1.9, 1.82, 1.60), clamp(lip * 0.8 + pow(edge, 6.0) * fresh * 0.6, 0.0, 1.0));
	ALPHA = clamp(body * 0.40 + lip * 0.70, 0.0, 0.92) * fresh * sqrt(fresh) * smoothstep(0.0, 0.22, edge);
}
