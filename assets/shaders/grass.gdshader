shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#include "nacre_common.gdshaderinc"
uniform float fade_begin = 55.0;
uniform float fade_end = 74.0;
varying vec3 world;
varying vec3 tint;
varying float along;
varying float dry;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 root = vec3(VERTEX.x, base.y, VERTEX.z);
	float dist = length(root - CAMERA_POSITION_WORLD);
	float keep = 1.0 - smoothstep(fade_begin, fade_end, dist + INSTANCE_CUSTOM.r * 9.0);
	VERTEX.y = mix(base.y - 0.05, VERTEX.y, keep);
	world = VERTEX;
	along = UV.y;
	dry = INSTANCE_CUSTOM.g;
	vec2 push = nacre_wind(world, COLOR.g) * 0.62;
	vec2 away = root.xz - hero_position.xz;
	float close = (1.0 - smoothstep(0.18, 0.92, length(away))) * (1.0 - smoothstep(0.5, 1.4, abs(root.y - hero_position.y)));
	push += normalize(away + 0.001) * close * 0.55 * COLOR.g;
	world.xz += push;
	world.y -= dot(push, push) * 0.55 + close * COLOR.g * 0.22;
	tint = meadow_tint(world.xz);
	tint = mix(tint, vec3(0.52, 0.43, 0.21), smoothstep(0.55, 1.0, dry) * 0.75);
	tint *= mix(0.82, 1.22, COLOR.b);
	VERTEX = world;
	// Lighting follows the ground; blades otherwise shimmer as they turn.
	NORMAL = normalize(vec3(NORMAL.x, 0.0, NORMAL.z) * 0.45 + vec3(0.0, 1.0, 0.0));
}
void fragment() {
	// Godot flips back faces of two-sided surfaces; restore the ground normal.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float rib = 1.0 - abs(UV.x - 0.5) * 0.35;
	ALBEDO = tint * mix(0.75, 2.1, along * along * 0.55 + along * 0.45) * rib;
	ROUGHNESS = 0.8;
	AO = mix(0.55, 1.0, smoothstep(0.0, 0.75, along));
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = vec3(1.0);
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp((ndl + 0.35) / 1.35, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	float glow = pow(clamp(dot(-VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += vec3(1.25, 1.15, 0.45) * glow * along * 1.25 * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 34.0) * 0.06 * along * ATTENUATION * LIGHT_COLOR / PI;
}
