#include "nacre_common.gdshaderinc"
// One material for every hard surface. Object-space triplanar projection keeps
// texel density honest; vertex colour carries baked occlusion and edge wear.
uniform sampler2DArray surface_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer_id = 4.0;
uniform float tile = 1.6;
uniform vec4 tint : source_color = vec4(1.0);
uniform float relief = 1.0;
uniform float metal = 0.0;
uniform float wear = 0.5;
uniform vec4 wear_tint : source_color = vec4(0.93, 0.89, 0.80, 1.0);
uniform float grime = 0.5;
uniform float moss = 0.0;
uniform float ground_blend = 0.35;
uniform bool use_uv = false;
uniform vec4 glow : source_color = vec4(0.0);
uniform float glow_energy = 0.0;
varying vec3 world;
varying vec3 local;
varying vec3 local_n;
varying vec3 world_n;
varying vec3 seed;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = fract(MODEL_MATRIX[3].xyz * vec3(0.173, 0.291, 0.137)) * 5.0;
	local = VERTEX * scale + seed;
	local_n = NORMAL;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
#ifdef LENS_FADE
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (smoothstep(lens_near, lens_far, distance(world, CAMERA_POSITION_WORLD)) < grain) discard;
#endif
	vec4 a, b;
	vec3 bump;
	vec3 nl = normalize(local_n);
	if (use_uv) {
		vec2 uv = UV / tile;
		a = texture(surface_a, vec3(uv, layer_id));
		b = texture(surface_b, vec3(uv, layer_id));
		vec2 d = (b.rg * 2.0 - 1.0) * relief;
		// Cotangent frame from derivatives; no stored tangents are needed.
		vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX);
		vec2 du1 = dFdx(UV), du2 = dFdy(UV);
		vec3 p2 = cross(dp2, NORMAL), p1 = cross(NORMAL, dp1);
		vec3 t = p2 * du1.x + p1 * du2.x, bt = p2 * du1.y + p1 * du2.y;
		float inv = inversesqrt(max(max(dot(t, t), dot(bt, bt)), 1e-12));
		NORMAL = normalize(NORMAL + (t * d.x + bt * d.y) * inv);
	} else {
		vec3 w = pow(abs(nl), vec3(6.0)); w /= w.x + w.y + w.z;
		vec2 ux = local.zy / tile, uy = local.xz / tile, uz = local.xy / tile;
		ux.y = -ux.y; uz.y = -uz.y;
		vec4 ax = texture(surface_a, vec3(ux, layer_id)), ay = texture(surface_a, vec3(uy, layer_id)), az = texture(surface_a, vec3(uz, layer_id));
		vec4 bx = texture(surface_b, vec3(ux, layer_id)), by = texture(surface_b, vec3(uy, layer_id)), bz = texture(surface_b, vec3(uz, layer_id));
		a = ax * w.x + ay * w.y + az * w.z;
		b = bx * w.x + by * w.y + bz * w.z;
		vec2 tx = bx.rg * 2.0 - 1.0, ty = by.rg * 2.0 - 1.0, tz = bz.rg * 2.0 - 1.0;
		bump = vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * bump) * relief);
	}
	float cavity = COLOR.r;
	float edge = COLOR.g;
	vec3 albedo = a.rgb * tint.rgb;
	float broad = vnoise(world.xz * 0.7 + world.y * 0.9 + seed.xy) * 0.6 + vnoise(world.zy * 2.3 + seed.zx) * 0.4;
	albedo *= mix(0.84, 1.12, broad);
	albedo *= mix(0.90, 1.10, COLOR.b);
	float worn = smoothstep(0.52, 0.80, edge + (a.a - 0.5) * 0.35) * wear;
	albedo = mix(albedo, wear_tint.rgb * mix(0.8, 1.1, a.a), worn);
	// Rain streaks and soot settle where occlusion says water would.
	float streak = vnoise(vec2((world.x + world.z) * 3.1, world.y * 0.28)) * smoothstep(0.2, 0.9, 1.0 - abs(world_n.y));
	float dirt = clamp((1.0 - cavity) * 1.35 + streak * 0.42 - 0.18, 0.0, 1.0) * grime;
	albedo = mix(albedo, albedo * vec3(0.42, 0.36, 0.28), dirt);
	float green = moss * smoothstep(0.45, 0.85, world_n.y * 0.55 + broad * 0.75 + (1.0 - a.a) * 0.25 - 0.10);
	albedo = mix(albedo, meadow_tint(world.xz + 9.0) * 1.15, green * 0.85);
	// Splashed earth ties every base to the ground it stands on.
	float splash = (1.0 - smoothstep(0.0, 0.55, COLOR.a * 4.0 + broad * 0.18 - 0.10)) * ground_blend;
	albedo = mix(albedo, vec3(0.34, 0.27, 0.18), splash);
	ALBEDO = albedo;
	float metallic = metal * (1.0 - dirt * 0.5) * smoothstep(0.35, 0.6, a.a);
	METALLIC = metallic;
	ROUGHNESS = clamp(b.b + green * 0.2 + dirt * 0.15 - worn * 0.06, 0.08, 1.0);
	SPECULAR = 0.42;
	AO = cavity * mix(1.0, b.a, 0.8);
	AO_LIGHT_AFFECT = 0.22;
	EMISSION = glow.rgb * glow_energy;
	FOG = nacre_fog(world, CAMERA_POSITION_WORLD);
}
