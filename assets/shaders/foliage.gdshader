shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_schlick_ggx, world_vertex_coords;
#include "nacre_common.gdshaderinc"
uniform sampler2D atlas_a : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas_b : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bend = 1.0;
uniform float brightness = 1.0;
uniform float trample = 0.0;
varying vec3 world;
varying vec4 leaf;
varying float hue;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	world = VERTEX;
	leaf = COLOR;
	hue = hash12(root.xz * 3.7);
	vec2 push = nacre_wind(world, COLOR.g * COLOR.g) * bend * 0.42;
	push += vec2(sin(TIME * 4.3 + COLOR.b * 40.0), cos(TIME * 3.7 + COLOR.b * 51.0)) * 0.014 * COLOR.g * wind_strength;
	vec2 away = world.xz - hero_position.xz;
	float close = trample * (1.0 - smoothstep(0.25, 1.05, length(away))) * (1.0 - smoothstep(0.6, 1.6, abs(world.y - hero_position.y)));
	push += normalize(away + 0.001) * close * 0.42 * COLOR.g * 2.0;
	world.xz += push;
	world.y -= dot(push, push) * 0.4 + close * 0.12 * COLOR.g;
	VERTEX = world;
}
void fragment() {
	vec4 a = texture(atlas_a, UV);
	vec4 b = texture(atlas_b, UV);
	// Preserve canopy coverage as mips average thin leaves away.
	vec2 texel = fwidth(UV) * 2048.0;
	float mip = clamp(log2(max(max(texel.x, texel.y), 1.0)), 0.0, 5.0);
	float cover = a.a * (1.0 + mip * 0.34);
	float sharp = clamp((cover - 0.42) / max(fwidth(cover), 0.0001) + 0.5, 0.0, 1.0);
	// Leaves dissolve when they would cover the lens.
	float lens = distance(world, CAMERA_POSITION_WORLD);
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (smoothstep(1.3, 4.2, lens) < grain) discard;
	ALPHA = sharp;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 n = NORMAL;
	// Undo Godot's back-face flip: canopy normals describe the whole crown.
	if (!FRONT_FACING) n = -n;
	n += vec3((b.rg * 2.0 - 1.0) * 0.62, 0.0) * (1.0 - mip * 0.16);
	NORMAL = normalize(n);
	vec3 tone = mix(vec3(0.90, 0.97, 0.86), vec3(1.12, 1.03, 0.86), hue);
	ALBEDO = a.rgb * 1.25 * tone * mix(0.86, 1.14, leaf.b) * brightness;
	ROUGHNESS = 0.58;
	SPECULAR = 0.28;
	AO = leaf.r * b.a;
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = a.rgb * vec3(1.15, 1.05, 0.45) * b.b * 1.25;
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.30) / 1.30, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
	// Sun through a leaf: strongest looking toward the light.
	float glow = pow(clamp(dot(-VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += BACKLIGHT / max(ALBEDO, vec3(0.02)) * (0.16 + glow * 0.95) * clamp(0.65 - ndl * 0.4, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 26.0) * 0.09 * ATTENUATION * LIGHT_COLOR / PI;
}
