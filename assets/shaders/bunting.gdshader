shader_type spatial;
render_mode cull_disabled;
#include "nacre_common.gdshaderinc"
varying vec3 world;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 push = nacre_wind(at + vec3(0.0, 0.0, UV.y * 9.0), UV.x);
	VERTEX.xz += push * 0.5;
	VERTEX.y += UV.x * (length(push) * 0.22);
	world = at;
}
void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb * (0.85 + 0.3 * vnoise(world.xy * 40.0));
	ROUGHNESS = 0.9;
	BACKLIGHT = COLOR.rgb * COLOR.rgb * 0.6;
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
