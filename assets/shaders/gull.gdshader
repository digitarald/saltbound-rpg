shader_type spatial;
render_mode cull_disabled;
#include "nacre_common.gdshaderinc"
instance uniform float phase = 0.0;
varying vec3 world;
void vertex() {
	float t = TIME * 5.2 + phase * 3.0;
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.42 + phase * 2.1));
	float beat = sin(t) * mix(1.0, 0.12, glide);
	float span = UV.x;
	VERTEX.y += span * (0.10 + beat * 0.42) + span * span * (sin(t - 0.9) * mix(0.30, 0.03, glide) - 0.12);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = mix(vec3(0.86, 0.86, 0.84), vec3(0.10, 0.11, 0.12), smoothstep(0.74, 0.84, UV.x));
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.35);
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
