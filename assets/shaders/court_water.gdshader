shader_type spatial;
render_mode specular_schlick_ggx, shadows_disabled;
#include "nacre_common.gdshaderinc"
// The sea, let into the promise court: clear enough to read a warning through,
// white where it meets stone. COLOR.r is depth in half metres, COLOR.g the rim.
uniform sampler2D water_detail : filter_linear_mipmap, repeat_enable;
uniform float fill = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(world.x * 0.9 + TIME * 1.7) + sin(world.z * 1.2 - TIME * 1.3)) * 0.018 * fill;
}
void fragment() {
	vec2 away = world.xz - vec2(0.0, -45.0);
	float r = length(away);
	vec2 n = texture(water_detail, world.xz * 0.21 + TIME * 0.03).rg + texture(water_detail, world.zx * 0.37 - TIME * 0.04).rg - 1.0;
	n += normalize(away + 0.0001) * sin(r * 5.0 - TIME * 4.2) * exp(-r * 0.22) * 0.30;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x * 0.42, 1.0, n.y * 0.42)), 0.0)).xyz);
	float lace = texture(water_detail, world.xz * 0.34 + n * 0.05 + vec2(TIME * 0.02, -TIME * 0.03)).a;
	float foam = smoothstep(0.55, 0.95, lace + COLOR.g * 0.75) * (0.35 + COLOR.g * 0.65);
	float view = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.016, 0.14, 0.15), vec3(0.72, 0.90, 0.88), foam);
	EMISSION = vec3(0.02, 0.26, 0.24) * (0.25 + 0.75 * pow(lace, 2.0)) * (1.0 - foam) * 0.55;
	ROUGHNESS = mix(0.07, 0.6, foam);
	SPECULAR = 0.55;
	ALPHA = clamp(mix(0.50, 0.90, pow(view, 2.0)) + foam * 0.35, 0.0, 0.94) * smoothstep(0.0, 0.25, fill);
}
