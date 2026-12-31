shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;
#include "nacre_common.gdshaderinc"
uniform sampler2D water_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 world;
varying float swell;

float seabed(vec2 at) {
	vec2 uv = (at - vec2(-160.0, -200.0)) / 320.5 + 0.0008;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return -16.0;
	return textureLod(height_map, uv, 0.0).r;
}
// xyz displacement and slope accumulated from six deep-water Gerstner waves.
void gerstner(vec2 at, float calm, out vec3 offset, out vec2 slope) {
	const vec4 WAVES[6] = vec4[](vec4(0.86, -0.51, 17.0, 0.16), vec4(0.97, -0.22, 11.3, 0.11), vec4(0.55, -0.83, 7.1, 0.065),
		vec4(0.99, 0.10, 4.6, 0.040), vec4(0.33, -0.94, 3.1, 0.026), vec4(0.76, -0.65, 1.9, 0.014));
	offset = vec3(0.0); slope = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		vec4 w = WAVES[i];
		vec2 d = w.xy;
		float k = TAU / w.z;
		float phase = k * dot(d, at) - sqrt(9.8 * k) * TIME * 0.82;
		float a = w.w * calm;
		offset += vec3(d.x * a * cos(phase) * 0.8, a * sin(phase), d.y * a * cos(phase) * 0.8);
		slope += d * k * a * cos(phase);
	}
}
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float depth = sea_level - seabed(at.xz);
	float calm = mix(0.16, 1.0, smoothstep(0.2, 7.0, depth));
	vec3 offset; vec2 slope;
	gerstner(at.xz, calm, offset, slope);
	float reach = 1.0 - smoothstep(90.0, 240.0, length(VERTEX.xz));
	VERTEX += offset * reach;
	swell = offset.y;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float view_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	vec4 p = inv_proj * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	return -p.z / p.w;
}
void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float dist = length(world - eye);
	float bed = seabed(world.xz);
	float column = max(sea_level + swell - bed, 0.0);
	float calm = mix(0.16, 1.0, smoothstep(0.2, 7.0, column));
	vec3 offset; vec2 slope;
	gerstner(world.xz, calm, offset, slope);
	vec2 drift = vec2(0.86, -0.51) * TIME;
	vec4 d1 = texture(water_detail, world.xz / 9.0 - drift * 0.055);
	vec4 d2 = texture(water_detail, world.zx / 4.1 * vec2(1.0, -1.0) - drift.yx * 0.075 + 0.3);
	vec4 d3 = texture(water_detail, world.xz / 31.0 - drift * 0.021 + 0.7);
	float near = 1.0 - smoothstep(20.0, 190.0, dist);
	vec2 ripple = (d1.rg - 0.5) * 0.42 * near + (d2.rg - 0.5) * 0.30 * near * near + (d3.rg - 0.5) * 0.36;
	ripple *= mix(0.45, 1.0, calm);
	vec3 n = normalize(vec3(-slope.x - ripple.x, 1.0, -slope.y - ripple.y));
	// Grazing distance flattens the lobe instead of aliasing into sparkle.
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), smoothstep(60.0, 420.0, dist) * 0.72));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Refraction with a foreground reject, then Beer-Lambert absorption.
	float surface = -VERTEX.z;
	vec2 bend = n.xz * vec2(0.055, -0.055) * clamp(column, 0.0, 1.0) / (1.0 + dist * 0.05);
	vec2 ruv = clamp(SCREEN_UV + bend, vec2(0.001), vec2(0.999));
	float behind = view_depth(ruv, INV_PROJECTION_MATRIX);
	if (behind < surface) { ruv = SCREEN_UV; behind = view_depth(ruv, INV_PROJECTION_MATRIX); }
	float thickness = max(behind - surface, 0.0) * length(VERTEX) / surface;
	thickness = min(thickness, column * 9.0 + 0.4);
	vec3 bottom = textureLod(screen, ruv, 0.0).rgb;
	vec3 transmit = exp(-vec3(0.62, 0.155, 0.115) * thickness);
	float lit = clamp(dot(n, sun_direction), 0.0, 1.0);
	vec3 scatter = mix(vec3(0.004, 0.050, 0.068), vec3(0.020, 0.200, 0.190), exp(-column * 0.22)) * (0.65 + lit * 0.9);
	// Backlit wave shoulders glow where the crest is thin.
	vec3 view_dir = normalize(world - eye);
	float through = pow(max(dot(view_dir, normalize(sun_direction + n * 0.35)), 0.0), 3.0) * clamp(swell * 3.0 + 0.3, 0.0, 1.0);
	scatter += vec3(0.03, 0.22, 0.17) * through;
	// Daylight fills the water column; moonlight barely does.
	scatter *= mix(1.0, 0.13, night);
	vec3 body = bottom * transmit + scatter * (1.0 - transmit.g);

	// Surf: breathing swash lines ride up the bed, laced by the foam texture.
	float lace = texture(water_detail, world.xz / 3.3 + n.xz * 0.12 + vec2(TIME * 0.012)).a;
	float lace2 = texture(water_detail, world.zx / 7.7 - vec2(TIME * 0.009)).a;
	float breath = sin(TIME * 0.62 + vnoise(world.xz * 0.11) * 7.0) * 0.5 + 0.5;
	// Surf needs a shore. Over flat paving, standing water lies clear and still.
	vec2 fall = vec2(seabed(world.xz + vec2(0.9, 0.0)) - seabed(world.xz - vec2(0.9, 0.0)), seabed(world.xz + vec2(0.0, 0.9)) - seabed(world.xz - vec2(0.0, 0.9))) / 1.8;
	float shelving = smoothstep(0.035, 0.13, length(fall));
	float edge = (1.0 - smoothstep(0.0, 0.22 + breath * 0.34, column)) * shelving;
	float rolling = fract(column * 0.62 + TIME * 0.115 + vnoise(world.xz * 0.16) * 0.8);
	float line = smoothstep(0.80, 0.97, rolling) * (1.0 - smoothstep(0.97, 1.0, rolling)) * (1.0 - smoothstep(0.5, 2.9, column)) * mix(0.25, 1.0, shelving);
	float touch = (1.0 - smoothstep(0.0, 0.5, max(behind - surface, 0.0))) * shelving;
	float crest = smoothstep(0.17, 0.33, swell + (lace2 - 0.5) * 0.12) * calm;
	float foam = max(max(edge * 1.25, line * 1.05), max(touch * 0.7, crest * 0.6));
	foam = smoothstep(0.22, 0.75, foam * (0.35 + lace * 1.1 + lace2 * 0.35));

	float cosine = clamp(dot(-view_dir, n), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - cosine, 5.0);
	// Short screen-space march: cliffs, ships and the temple meet their reflection.
	vec3 rd = reflect(normalize(VERTEX), NORMAL);
	vec4 mirror = vec4(0.0);
	if (dist < 260.0 && fresnel > 0.04) {
		float stride = 0.7 + dist * 0.045;
		vec3 p = VERTEX + rd * stride * (0.5 + hash12(FRAGCOORD.xy) * 0.6);
		for (int i = 0; i < 14; i++) {
			vec4 clip = PROJECTION_MATRIX * vec4(p, 1.0);
			vec2 suv = clip.xy / clip.w * 0.5 + 0.5;
			if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0 || clip.w < 0.0) break;
			float scene = view_depth(suv, INV_PROJECTION_MATRIX);
			float gap = -p.z - scene;
			if (gap > 0.0 && gap < stride * 2.6) {
				vec2 rim = smoothstep(vec2(0.0), vec2(0.12), suv) * smoothstep(vec2(0.0), vec2(0.12), 1.0 - suv);
				mirror = vec4(textureLod(screen, suv, 0.0).rgb, rim.x * rim.y * 0.9);
				break;
			}
			p += rd * stride;
			stride *= 1.28;
		}
	}
	RADIANCE = mirror;
	ALBEDO = vec3(0.86, 0.90, 0.90) * foam;
	EMISSION = body * (1.0 - foam) * (1.0 - fresnel);
	// Whatever stirs a night sea sets it alight, very faintly.
	EMISSION += vec3(0.010, 0.20, 0.19) * night * (foam * 0.55 + smoothstep(0.80, 0.98, lace) * smoothstep(0.04, 0.5, edge + line + crest * 0.6) * 0.9) * (1.0 - smoothstep(30.0, 110.0, dist));
	ROUGHNESS = mix(mix(0.07, 0.22, smoothstep(30.0, 300.0, dist)), 0.75, foam);
	SPECULAR = 0.5;
	// The waterline dissolves over the last centimetres of sand.
	ALPHA = smoothstep(0.0, 0.05, column + foam * 0.03);
	FOG = nacre_fog(world, eye);
}
