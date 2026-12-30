shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "nacre_common.gdshaderinc"
uniform sampler2DArray surface_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_normal : filter_linear_mipmap, repeat_disable;
uniform sampler2D splat_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
const vec2 ORIGIN = vec2(-160.0, -200.0);
varying vec3 world;
varying vec3 geo_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	geo_normal = NORMAL;
}
// Two offset scales of one layer cancel visible repetition for one extra tap.
void layer(float id, vec2 at, float scale, float far, out vec4 a, out vec4 b) {
	vec2 uv = at / scale;
	a = texture(surface_a, vec3(uv, id));
	b = texture(surface_b, vec3(uv, id));
	vec4 wide = texture(surface_a, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.21 + 0.37, id));
	a = mix(a, vec4(mix(a.rgb, wide.rgb, 0.6), wide.a), far);
	a.rgb *= mix(0.86, 1.16, wide.a);
}
void fragment() {
	vec2 uv = (world.xz - ORIGIN) / 320.0;
	vec4 splat = texture(splat_map, uv);
	vec4 light = texture(light_map, uv);
	float dist = length(world - CAMERA_POSITION_WORLD);
	float far = smoothstep(14.0, 60.0, dist);
	vec2 mn = texture(macro_normal, uv).rg * 2.0 - 1.0;
	vec3 base = normalize(vec3(mn.x, sqrt(max(1.0 - dot(mn, mn), 0.02)), mn.y));

	vec4 ga, gb, pa, pb, sa, sb;
	layer(0.0, world.xz, 2.1, far, ga, gb);
	layer(1.0, world.xz, 2.4, far, pa, pb);
	layer(2.0, world.xz, 3.4, far, sa, sb);
	// Triplanar limestone for faces a top-down projection would smear.
	vec3 w = pow(abs(base), vec3(5.0)); w /= w.x + w.y + w.z;
	float rs = 5.2;
	vec4 ra = texture(surface_a, vec3(world.zy / rs, 3.0)) * w.x + texture(surface_a, vec3(world.xz / rs, 3.0)) * w.y + texture(surface_a, vec3(world.xy / rs, 3.0)) * w.z;
	vec4 rb = texture(surface_b, vec3(world.zy / rs, 3.0)) * w.x + texture(surface_b, vec3(world.xz / rs, 3.0)) * w.y + texture(surface_b, vec3(world.xy / rs, 3.0)) * w.z;
	vec3 wide = texture(surface_a, vec3((abs(base.x) > abs(base.z) ? world.zy : world.xy) / 23.0 + 0.2, 3.0)).rgb;
	ra.rgb *= mix(vec3(0.72), vec3(1.22), wide);
	float strata = vnoise(vec2(world.y * 1.15 + vnoise(world.xz * 0.08) * 3.0, 4.0));
	ra.rgb *= mix(vec3(0.86, 0.82, 0.77), vec3(1.10, 1.06, 1.0), strata);

	// The tuft layer uses the shared meadow palette rather than raw albedo.
	vec3 tint = meadow_tint(world.xz);
	float lum = dot(ga.rgb, vec3(0.33));
	vec3 meadow = mix(ga.rgb * vec3(0.72, 0.66, 0.55), tint * (0.45 + lum * 3.6), clamp(splat.b * 1.35, 0.0, 0.92));

	vec4 weight = vec4(clamp(1.0 - splat.r - splat.g - splat.a, 0.0, 1.0) + splat.b * 0.35, splat.r, splat.g, splat.a);
	vec4 heights = vec4(ga.a * 0.6, pa.a * 0.8, sa.a * 0.45, ra.a) * 0.55 + weight * 1.5;
	heights -= (1.0 - step(0.004, weight)) * 4.0;
	float top = max(max(heights.x, heights.y), max(heights.z, heights.w)) - 0.22;
	weight = max(heights - top, 0.0);
	weight /= dot(weight, vec4(1.0));

	vec3 albedo = meadow * weight.x + pa.rgb * weight.y + sa.rgb * weight.z + ra.rgb * weight.w;
	vec4 detail = gb * weight.x + pb * weight.y + sb * weight.z + rb * weight.w;
	float wet = light.b * (1.0 - smoothstep(0.6, 2.4, world.y - sea_level));
	albedo *= mix(1.0, 0.46, wet);
	// Rain channels carry darker silt down the slopes.
	albedo *= 1.0 - light.a * 0.26 * weight.w;
	albedo *= mix(0.80, 1.14, light.g);

	vec2 dn = (detail.rg * 2.0 - 1.0) * mix(1.15, 0.45, far);
	vec3 t = normalize(vec3(1.0, 0.0, 0.0) - base * base.x);
	vec3 bt = cross(base, t);
	vec3 n = normalize(base + t * dn.x + bt * dn.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = albedo;
	ROUGHNESS = mix(clamp(detail.b, 0.5, 1.0), 0.22, wet * 0.85);
	SPECULAR = mix(0.32, 0.55, wet);
	AO = mix(1.0, light.r, 0.85) * mix(1.0, detail.a, 0.8);
	AO_LIGHT_AFFECT = 0.18;
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
