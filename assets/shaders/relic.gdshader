shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "nacre_common.gdshaderinc"
// Worn regalia: object-space projection so detail travels with its owner.
uniform sampler2DArray surface_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer_id = 8.0;
uniform float tile = 0.5;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 patina : source_color = vec4(0.20, 0.36, 0.32, 1.0);
uniform float patina_amount = 0.4;
uniform vec4 wear_tint : source_color = vec4(0.95, 0.78, 0.46, 1.0);
uniform float wear = 0.6;
uniform float metal = 1.0;
uniform float gloss = 0.0;
uniform float iridescence = 0.0;
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow_energy = 0.0;
uniform float flash = 0.0;
uniform float camera_visibility = 1.0;
varying vec3 local;
varying vec3 local_n;
void vertex() { local = VERTEX; local_n = NORMAL; }
float grain4(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
void fragment() {
	if (camera_visibility < grain4(FRAGCOORD.xy)) discard;
	vec3 nl = normalize(local_n);
	vec3 w = pow(abs(nl), vec3(5.0)); w /= w.x + w.y + w.z;
	vec2 ux = local.zy / tile, uy = local.xz / tile, uz = local.xy / tile;
	vec4 a = texture(surface_a, vec3(ux, layer_id)) * w.x + texture(surface_a, vec3(uy, layer_id)) * w.y + texture(surface_a, vec3(uz, layer_id)) * w.z;
	vec4 bx = texture(surface_b, vec3(ux, layer_id)), by = texture(surface_b, vec3(uy, layer_id)), bz = texture(surface_b, vec3(uz, layer_id));
	vec4 b = bx * w.x + by * w.y + bz * w.z;
	vec2 tx = bx.rg * 2.0 - 1.0, ty = by.rg * 2.0 - 1.0, tz = bz.rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * bump) * 0.7);
	float cavity = COLOR.r;
	float blotch = vnoise(local.xy * 17.0 + local.z * 11.0) * 0.6 + vnoise(local.zy * 43.0) * 0.4;
	vec3 color = a.rgb * tint.rgb;
	float worn = smoothstep(0.54, 0.74, COLOR.g + (blotch - 0.5) * 0.12) * wear;
	color = mix(color, wear_tint.rgb, worn);
	float green = clamp((1.0 - cavity) * 1.3 + smoothstep(0.40, 0.95, blotch) * 0.55 - 0.18, 0.0, 1.0) * patina_amount * (1.0 - worn);
	color = mix(color, patina.rgb * mix(0.7, 1.4, blotch), green);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 pearl = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + facing * 7.0 + blotch * 3.0 + local.y * 14.0);
	color = mix(color, color * (0.62 + pearl * 0.72), iridescence);
	ALBEDO = color * mix(0.45, 1.0, cavity);
	METALLIC = metal * 0.82 * (1.0 - green);
	ROUGHNESS = clamp(mix(b.b, 0.62, 0.35) - gloss - worn * 0.14 + green * 0.30, 0.10, 1.0);
	SPECULAR = 0.5;
	AO = cavity;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = glow.rgb * glow_energy * (0.86 + 0.14 * sin(TIME * 2.4 + local.y * 6.0)) + vec3(0.62, 0.95, 0.88) * flash * (0.25 + pow(1.0 - facing, 2.0));
}
