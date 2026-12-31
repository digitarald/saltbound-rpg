shader_type sky;
#include "nacre_common.gdshaderinc"
// Cycles-rendered atmosphere and cumulus; the disc stays analytic and crisp.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
uniform float exposure = 1.0;
// Stars keep their places on a slowly turning dome; the pole is up north.
vec3 heavens(vec3 dir) {
	const vec3 pole = vec3(0.0, 0.62, -0.785);
	float c = cos(star_turn), s = sin(star_turn);
	vec3 d = dir * c + cross(pole, dir) * s + pole * dot(pole, dir) * (1.0 - c);
	vec3 total = vec3(0.0);
	for (int layer = 0; layer < 3; layer++) {
		float cells = layer == 0 ? 46.0 : layer == 1 ? 88.0 : 170.0;
		vec3 m = abs(d);
		vec2 face = m.x > m.y && m.x > m.z ? d.yz / m.x : m.y > m.z ? d.xz / m.y : d.xy / m.z;
		float side = m.x > m.y && m.x > m.z ? sign(d.x) : m.y > m.z ? 2.0 * sign(d.y) : 3.0 * sign(d.z);
		vec2 q = face * cells * 0.5 + side * 37.0 + float(layer) * 11.0;
		vec2 cell = floor(q);
		float chance = hash12(cell + 0.5);
		float keep = layer == 0 ? 0.88 : layer == 1 ? 0.76 : 0.60;
		if (chance < keep) continue;
		vec2 seat = 0.25 + 0.5 * vec2(hash12(cell + 7.1), hash12(cell + 19.7));
		float r = length(fract(q) - seat);
		float size = layer == 0 ? 0.105 : layer == 1 ? 0.12 : 0.17;
		float power = pow((chance - keep) / (1.0 - keep), 3.0);
		float twinkle = 0.82 + 0.18 * sin(storm_clock * (2.0 + chance * 5.0) + chance * 90.0);
		vec3 hue = mix(vec3(0.72, 0.84, 1.15), vec3(1.15, 0.90, 0.70), smoothstep(0.35, 0.95, hash12(cell + 3.3)));
		total += hue * smoothstep(size, 0.0, r) * mix(0.35, 3.2, power) * twinkle * (layer == 2 ? 0.45 : 1.0);
	}
	// The road of spilled milk, with Hera's opinion of it left out.
	float across = dot(d, normalize(vec3(0.62, 0.42, 0.66)));
	float band = exp(-across * across * 16.0);
	vec2 along = vec2(atan(d.x, d.z) * 3.0, across * 7.0);
	float cloud = vnoise(along * 1.7) * 0.55 + vnoise(along * 4.3 + 3.0) * 0.30 + vnoise(along * 11.0) * 0.15;
	float rift = smoothstep(0.34, 0.62, vnoise(along * vec2(1.3, 3.0) + 17.0));
	total += mix(vec3(0.10, 0.14, 0.24), vec3(0.26, 0.22, 0.24), cloud) * band * smoothstep(0.30, 0.85, cloud) * mix(0.25, 1.0, rift) * 0.85;
	return total;
}
vec3 moon(vec3 dir) {
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), sun_direction));
	vec3 over = cross(sun_direction, side);
	vec2 p = vec2(dot(dir, side), dot(dir, over)) / 0.032;
	float facing = dot(dir, sun_direction);
	float r = length(p);
	float edge = 1.0 - smoothstep(0.97, 1.03, r);
	float seas = vnoise(p * 1.7 + 4.0) * 0.6 + vnoise(p * 4.1 + 9.0) * 0.4;
	float ball = sqrt(max(1.0 - r * r, 0.0));
	vec3 disc = mix(vec3(0.92, 0.94, 1.0), vec3(0.50, 0.54, 0.64), smoothstep(0.42, 0.66, seas)) * (0.45 + 0.75 * ball);
	float halo = pow(max(facing, 0.0), 900.0) * 0.30 + pow(max(facing, 0.0), 60.0) * 0.10;
	return facing > 0.0 ? vec3(disc * edge * 3.4 + vec3(0.55, 0.70, 0.95) * halo) : vec3(0.0);
}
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
	float day = AT_CUBEMAP_PASS ? 1.0 : 1.0 - night;
	color += vec3(1.0, 0.70, 0.40) * (pow(facing, 220.0) * 0.45 + pow(facing, 24.0) * 0.08) * day;
	if (!AT_CUBEMAP_PASS) color += vec3(1.0, 0.82, 0.58) * smoothstep(0.99990, 0.99995, facing) * 24.0 * day;
	if (night > 0.001 && !AT_CUBEMAP_PASS) {
		// The baked clouds stay, seen by moonlight; the rest of the sky opens.
		float mass = dot(color, vec3(0.3, 0.6, 0.1));
		float cloud = smoothstep(0.30, 0.85, mass) * smoothstep(0.02, 0.22, dir.y);
		vec3 deep = mix(haze_far * 1.05, vec3(0.012, 0.022, 0.055), smoothstep(-0.02, 0.55, dir.y)) + haze_far * 1.5 * pow(1.0 - clamp(dir.y, 0.0, 1.0), 9.0);
		vec3 dark = deep + vec3(0.050, 0.068, 0.105) * cloud * (0.6 + 2.2 * pow(facing, 6.0));
		float open = (1.0 - cloud * 0.72) * smoothstep(0.015, 0.16, dir.y);
		dark += heavens(dir) * open * smoothstep(0.55, 1.0, night) + moon(dir);
		color = mix(color, dark, night);
	}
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
