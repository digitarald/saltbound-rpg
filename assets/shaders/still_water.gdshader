shader_type spatial;
render_mode specular_schlick_ggx;
#include "nacre_common.gdshaderinc"
uniform sampler2D water_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 depth_tint : source_color = vec3(0.03, 0.20, 0.22);
uniform vec3 glow : source_color = vec3(0.0);
uniform float energy = 0.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	vec2 n = texture(water_detail, world.xz * 0.55 + TIME * 0.02).rg + texture(water_detail, world.zx * 0.83 - TIME * 0.026).rg - 1.0;
	float ring = sin(r * 34.0 - TIME * 3.4) * exp(-r * 3.0) * 0.35;
	n += normalize(c + 0.0001) * ring;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x * 0.32, 1.0, n.y * 0.32)), 0.0)).xyz);
	ALBEDO = depth_tint;
	float star = pow(texture(water_detail, world.xz * 0.9 + vec2(TIME * 0.013, -TIME * 0.017)).a, 2.0);
	EMISSION = glow * energy * (0.35 + star * 1.5) * smoothstep(1.02, 0.35, r);
	ROUGHNESS = 0.06;
	SPECULAR = 0.55;
}
