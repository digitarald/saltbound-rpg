shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.5);
uniform float strength = 1.0;
uniform bool shaft = false;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (shaft) {
		vec3 look = normalize(vec3(INV_VIEW_MATRIX[3].x - origin.x, 0.0, INV_VIEW_MATRIX[3].z - origin.z));
		vec3 side = cross(vec3(0.0, 1.0, 0.0), look);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(look, 0.0), vec4(origin, 1.0));
	} else {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(origin, 1.0));
	}
}
void fragment() {
	vec2 p = UV - 0.5;
	float light;
	if (shaft) {
		light = pow(max(1.0 - abs(p.x) * 2.0, 0.0), 3.0) * pow(max(1.0 - UV.y, 0.0), 0.0) * pow(UV.y, 1.6);
		light *= 0.8 + 0.2 * sin(UV.y * 26.0 + TIME * 1.4);
	} else {
		float d = abs(p.x) * 1.7 + abs(p.y);
		float pulse = 0.5 + 0.5 * sin(TIME * 2.1);
		float edge = smoothstep(0.035, 0.0, abs(d - 0.17));
		light = edge * 1.3 + smoothstep(0.10, 0.02, d) * 1.6 + exp(-length(p) * 13.0) * (0.5 + pulse * 0.35);
		light *= smoothstep(0.5, 0.36, length(p));
	}
	ALBEDO = tint * light * strength;
	ALPHA = clamp(light * strength, 0.0, 1.0);
	FOG = vec4(0.0);
}
