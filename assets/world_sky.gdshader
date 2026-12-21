shader_type sky;
// The same direction is supplied to this sky and the scene's warm key light.
// Static painted atmosphere also contributes radiance to reflective materials.
uniform vec3 sun_direction = vec3(-0.78, 0.39, 0.49);
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}
float noise2(vec2 p) {
	vec2 cell = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float value = 0.0, weight = 0.53;
	mat2 turn = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		value += noise2(p) * weight;
		p = turn * p * 2.04 + vec2(17.6, 8.2);
		weight *= 0.49;
	}
	return value;
}
void sky() {
	vec3 direction = normalize(EYEDIR);
	vec3 sun = normalize(sun_direction);
	float altitude = max(direction.y, 0.0);
	float facing_sun = max(dot(direction, sun), 0.0);
	float sunset_side = pow(max(dot(normalize(direction.xz + vec2(0.0001)), normalize(sun.xz)), 0.0), 4.0);
	vec3 horizon = mix(vec3(0.61, 0.70, 0.78), vec3(0.91, 0.71, 0.53), sunset_side * 0.77);
	vec3 zenith = vec3(0.16, 0.35, 0.57);
	vec3 color = mix(horizon, zenith, pow(altitude, 0.48));
	color += vec3(0.20, 0.13, 0.055) * pow(facing_sun, 12.0);
	// Two scales create soft cloud volume and torn, sunlit edges.
	vec2 cloud_uv = direction.xz / (altitude + 0.24) * vec2(2.1, 2.65);
	float warp = fbm(cloud_uv * 0.62 + vec2(18.0, 31.0));
	float mass = fbm(cloud_uv + vec2(warp * 1.3, warp * 0.45) + vec2(14.0, 8.0));
	float wisps = fbm(cloud_uv * vec2(0.75, 3.6) + vec2(27.0, 11.0));
	float cloud = smoothstep(0.48, 0.67, mass + wisps * 0.075);
	cloud *= smoothstep(0.015, 0.10, altitude) * (1.0 - smoothstep(0.78, 0.98, altitude));
	float edge_light = smoothstep(0.40, 0.59, mass) - smoothstep(0.56, 0.70, mass);
	vec3 cloud_shadow = vec3(0.47, 0.57, 0.69);
	vec3 cloud_light = mix(vec3(0.89, 0.88, 0.83), vec3(1.02, 0.86, 0.66), sunset_side);
	vec3 cloud_color = mix(cloud_shadow, cloud_light, 0.42 + edge_light * 0.60 + sunset_side * 0.12);
	color = mix(color, cloud_color, cloud * 0.89);
	// Solar disc and photographic aureole, with cloud occlusion.
	float disc = smoothstep(0.999945, 0.999972, facing_sun);
	float aureole = pow(facing_sun, 125.0) * 0.18 + pow(facing_sun, 1100.0) * 0.24;
	color += vec3(1.0, 0.72, 0.40) * (aureole + disc * 2.3) * (1.0 - cloud * 0.84);
	// The opposite sky carries a pale crescent without suggesting midnight.
	vec3 moon_dir = normalize(vec3(0.35, 0.59, -0.73));
	float moon = smoothstep(0.99991, 0.99995, dot(direction, moon_dir));
	float cutout = smoothstep(0.99988, 0.99994, dot(direction, normalize(moon_dir + vec3(0.0035, 0.0005, 0.0010))));
	color = mix(color, vec3(0.88, 0.91, 0.91), moon * (1.0 - cutout) * 0.72);
	if (direction.y < 0.0) {
		color = mix(horizon * 0.62, vec3(0.10, 0.20, 0.23), smoothstep(0.0, 0.70, -direction.y));
	}
	COLOR = color;
}
