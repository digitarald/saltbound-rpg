shader_type spatial;
render_mode cull_back;
// A wet globe: the iris sits behind the cornea and shifts with the view.
uniform vec4 iris : source_color = vec4(0.30, 0.19, 0.09, 1.0);
uniform float iris_size = 0.41;
uniform vec2 gaze = vec2(0.0);
uniform float camera_visibility : hint_range(0.0, 1.0) = 1.0;
varying vec2 plane;
float grain4(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
float h11(float n) { return fract(sin(n * 91.7) * 4375.5); }
float ring(float a, float n) { float x = a * n, i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h11(mod(i, n)), h11(mod(i + 1.0, n)), f); }
void fragment() {
	if (camera_visibility < grain4(FRAGCOORD.xy)) discard;
	vec2 p = UV * 2.0 - 1.0 - gaze;
	vec3 tv = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.35));
	float dome = 1.0 - smoothstep(0.25, 1.1, length(p) / iris_size);
	vec2 q = p + vec2(-tv.x, tv.y) / tv.z * 0.055 * dome;
	float r = length(q) / iris_size;
	float turn = atan(q.y, q.x) / TAU + 0.5;
	float fibres = ring(turn, 90.0) * 0.55 + ring(turn, 37.0) * 0.45;
	float pupil = 0.34;
	vec3 inner = iris.rgb * vec3(1.55, 1.25, 0.95);
	vec3 col = mix(inner, iris.rgb, smoothstep(pupil, 0.72, r + (fibres - 0.5) * 0.35));
	col *= 0.55 + fibres * 0.85;
	col *= 1.0 - 0.80 * smoothstep(0.74, 1.0, r);
	col = mix(vec3(0.004), col, smoothstep(pupil - 0.035, pupil + 0.045, r + (fibres - 0.5) * 0.04));
	// The cornea gathers light opposite the lamp.
	col *= 1.0 + 0.9 * smoothstep(0.1, -0.7, q.y / iris_size) * smoothstep(1.0, 0.4, r);
	vec2 s = UV * 2.0 - 1.0;
	float corner = smoothstep(0.42, 0.95, abs(s.x));
	vec3 white = mix(vec3(0.60, 0.555, 0.51), vec3(0.50, 0.26, 0.21), corner * 0.75);
	float vein = smoothstep(0.80, 0.99, ring(turn + sin(r * 5.0) * 0.012, 46.0)) * smoothstep(1.15, 2.0, r);
	white = mix(white, vec3(0.46, 0.16, 0.13), vein * 0.35);
	col = mix(col, white, smoothstep(0.92, 1.10, r));
	// Lids and lashes shade the globe.
	float lid = smoothstep(0.42, -0.02, s.y) * smoothstep(-0.80, -0.30, s.y);
	ALBEDO = col * mix(0.34, 1.0, lid);
	ROUGHNESS = mix(0.06, 0.16, smoothstep(0.9, 1.2, r));
	SPECULAR = 0.5;
	AO = mix(0.30, 0.9, lid);
	AO_LIGHT_AFFECT = 0.35;
}
