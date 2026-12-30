shader_type sky;
#include "nacre_common.gdshaderinc"
// Cycles-rendered atmosphere and cumulus; the disc stays analytic and crisp.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform float exposure = 1.0;
void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 up = normalize(vec3(dir.x, max(dir.y, 0.012), dir.z));
	vec2 uv = vec2(atan(up.x, -up.z) / TAU + 0.5, acos(clamp(up.y, -1.0, 1.0)) / PI);
	vec3 color = textureLod(panorama, uv, 0.0).rgb * exposure;
	color = color / (1.0 + color * 0.16);
	color = mix(vec3(dot(color, vec3(0.25, 0.6, 0.15))), color, 0.78) * vec3(1.02, 1.0, 0.97);
	float facing = max(dot(dir, sun_direction), 0.0);
	float veil = 1.0 - smoothstep(0.0, 0.16, dir.y);
	vec3 haze = mix(haze_far, haze_sun, pow(facing, 5.0) * 0.75 + 0.10);
	color = mix(color, haze, veil * veil * 0.88);
	color += vec3(1.0, 0.70, 0.40) * (pow(facing, 220.0) * 0.45 + pow(facing, 24.0) * 0.08);
	if (!AT_CUBEMAP_PASS) color += vec3(1.0, 0.82, 0.58) * smoothstep(0.99990, 0.99995, facing) * 24.0;
	// A travelling ceiling closes over the baked sky. The clock is supplied, not
	// TIME, so drifting cloud never triggers a new reflection bake.
	if (storm > 0.001 && !AT_CUBEMAP_PASS) {
		vec2 roof = dir.xz / (max(dir.y, 0.0) + 0.20);
		vec2 fold = vec2(vnoise(roof * 0.7 + storm_clock * 0.02), vnoise(roof * 0.7 + 9.0 - storm_clock * 0.015));
		float bank = vnoise(roof * 1.1 + fold * 1.6 + storm_clock * 0.045) * 0.55 + vnoise(roof * 2.9 + fold * 2.2 - storm_clock * 0.07) * 0.30 + vnoise(roof * 7.3 + storm_clock * 0.11) * 0.15;
		vec3 ceiling = mix(haze * 0.42, haze * 1.75, smoothstep(0.22, 0.80, bank));
		ceiling = mix(ceiling, haze, veil * veil);
		color = mix(color, ceiling, storm);
	}
	// Reflections and ambient see sunlit ground below the horizon, not a void.
	if (dir.y < 0.0) color = mix(haze, AT_CUBEMAP_PASS ? vec3(0.34, 0.30, 0.22) : vec3(0.055, 0.12, 0.14), smoothstep(0.0, 0.35, -dir.y));
	COLOR = color;
}
