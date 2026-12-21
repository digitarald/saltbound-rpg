shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

void fragment() {
	float spectral = UV.y;
	vec3 color = 0.5 + 0.5 * cos(6.28318 * (spectral * 0.78 + vec3(0.0,0.67,0.33)));
	float soft_edge = smoothstep(0.0,0.18,spectral) * (1.0-smoothstep(0.82,1.0,spectral));
	float ends = smoothstep(0.0,0.12,UV.x) * (1.0-smoothstep(0.88,1.0,UV.x));
	float shimmer = 0.78 + 0.22 * sin(UV.x * 92.0 - TIME * 2.0);
	ALBEDO = mix(color,vec3(0.75,0.88,0.9),0.16);
	ALPHA = soft_edge * ends * shimmer * 0.45;
}
