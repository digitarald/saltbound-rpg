// Shared atmosphere, wind and surface-library helpers for every world shader.
global uniform vec3 hero_position;
global uniform vec3 sun_direction;
global uniform float wind_strength;

// Weather and the tide: scripts/nacre/mood.gd and aftermath.gd move these.
global uniform vec3 haze_far;
global uniform vec3 haze_sun;
global uniform float storm;
global uniform float storm_clock;
global uniform float sea_level;
// 0 by day, 1 when only the moon is up. star_turn wheels the heavens.
global uniform float night;
global uniform float star_turn;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), f.x), f.y);
}
// Exponential height fog with a forward-scattering sun lobe.
vec4 nacre_fog(vec3 world, vec3 eye) {
	vec3 ray = world - eye;
	float span = length(ray);
	vec3 dir = ray / max(span, 0.001);
	float falloff = 0.030;
	float rise = dir.y * falloff * span;
	float integral = abs(rise) > 0.001 ? (1.0 - exp(-rise)) / rise : 1.0;
	float density = 0.0027 * exp(-falloff * max(eye.y, 0.0)) * integral;
	float amount = 1.0 - exp(-max(span - 9.0, 0.0) * density);
	float lobe = pow(max(dot(dir, sun_direction), 0.0), 5.0);
	return vec4(mix(haze_far, haze_sun, lobe * 0.75 + 0.10), clamp(max(amount, smoothstep(700.0, 2200.0, span)), 0.0, 1.0));
}
// Travelling gusts: a slow front plus local flutter. Returns world XZ push.
vec2 nacre_wind(vec3 at, float flex) {
	vec2 heading = vec2(0.86, -0.51);
	float front = vnoise(at.xz * 0.075 - heading * TIME * 0.55);
	float gust = smoothstep(0.25, 0.95, front);
	float flutter = sin(TIME * 3.1 + at.x * 1.7 + at.z * 1.3) * 0.5 + sin(TIME * 5.3 + at.x * 3.1 - at.z * 2.3) * 0.25;
	return heading * (0.12 + gust * 0.62 + flutter * (0.06 + gust * 0.13)) * flex * wind_strength;
}
// Meadow colour is shared by soil, blades and shrubs so their edges dissolve.
vec3 meadow_tint(vec2 at) {
	float broad = vnoise(at * 0.055 + 7.3);
	float mid = vnoise(at * 0.23 + 21.0);
	vec3 olive = vec3(0.185, 0.215, 0.085);
	vec3 straw = vec3(0.37, 0.325, 0.150);
	vec3 deep = vec3(0.118, 0.162, 0.066);
	vec3 tint = mix(deep, olive, smoothstep(0.15, 0.6, broad));
	return mix(tint, straw, smoothstep(0.50, 0.86, mid * 0.55 + broad * 0.5) * 0.85);
}
vec3 unpack_xy(vec2 packed, float strength) {
	vec2 n = (packed * 2.0 - 1.0) * strength;
	return vec3(n, sqrt(max(1.0 - dot(n, n), 0.04)));
}
