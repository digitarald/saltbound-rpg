shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 dye_color : source_color = vec4(0.27,0.50,0.49,1.0);
uniform vec4 stitch_color : source_color = vec4(0.78,0.65,0.39,1.0);
uniform float phase = 0.0;

void vertex() {
	float free_edge = UV.y * UV.y;
	float billow = sin(UV.x * 5.5 - TIME * 2.0 + phase) * 0.13;
	float ripple = sin(UV.y * 11.0 + UV.x * 8.0 - TIME * 3.7 + phase) * 0.035;
	VERTEX.z += free_edge * (billow + ripple + 0.07);
	VERTEX.x += free_edge * sin(TIME * 1.4 + phase) * 0.045;
	VERTEX.y += free_edge * cos(TIME * 2.0 + UV.x * 8.0 + phase) * 0.018;
	NORMAL = normalize(vec3(-free_edge * cos(UV.x * 5.5 - TIME * 2.0 + phase) * 0.6, 0.05, 1.0));
}

void fragment() {
	vec2 threads = UV * vec2(170.0,260.0);
	float fade = 1.0 - smoothstep(0.8,2.2,max(fwidth(threads.x),fwidth(threads.y)));
	float weave = sin(threads.x * 6.283) * sin(threads.y * 6.283) * fade;
	float edge = 1.0 - smoothstep(0.012,0.035,min(UV.x,1.0-UV.x));
	edge = max(edge, smoothstep(0.94,0.975,UV.y));
	ALBEDO = mix(dye_color.rgb * (0.98 + weave * 0.035),stitch_color.rgb,edge * 0.72);
	ROUGHNESS = 0.86;
	SPECULAR = 0.25;
}
