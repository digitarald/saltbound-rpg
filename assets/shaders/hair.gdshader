shader_type spatial;
render_mode cull_disabled;
// Strand cards. Light runs along each fibre: a pale surface glint and a deeper
// coloured one, both sliding with the view, with sun showing through thin ends.
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_disable; // light, identity, depth, coverage
uniform vec4 tone : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float camera_visibility : hint_range(0.0, 1.0) = 1.0;
uniform vec3 blink_down = vec3(0.0);
uniform vec3 blink_out = vec3(0.0);
uniform vec3 brow_lift = vec3(0.0);
varying vec3 fibre;
varying vec3 tint;
varying float shift;
varying float open;
void vertex() {
	// Forge card IDs distinguish brows (.5) from hair (0) and lashes (1).
	float brow = step(0.25, COLOR.b) - step(0.75, COLOR.b);
	VERTEX += blink_down * UV2.x + blink_out * UV2.y + brow_lift * brow;
}
float grain4(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
void fragment() {
	if (camera_visibility < grain4(FRAGCOORD.xy)) discard;
	vec4 s = texture(strands, UV);
	// Distant mips average thin strands away; give the coverage back.
	vec2 texel = fwidth(UV) * vec2(textureSize(strands, 0));
	float blur = clamp(log2(max(max(texel.x, texel.y * 0.25), 1.0)), 0.0, 5.0);
	// Thinner tips leave daylight between the lashes in close portraits.
	float lash = step(0.75, COLOR.b);
	float coverage = 1.0 - lash * mix(0.10, 0.35, COLOR.a);
	ALPHA = clamp(s.a * coverage * (1.0 + blur * 0.42), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands, 0));
	float brow = step(0.25, COLOR.b) * (1.0 - lash);
	float along = COLOR.a;
	open = COLOR.r * mix(0.60, 1.0, smoothstep(0.0, 0.30, along)) * mix(0.55, 1.0, s.b);
	vec3 base = tone.rgb * mix(0.72, 1.24, s.r) * (1.0 + (COLOR.g - 0.5) * 0.30 + (s.g - 0.5) * 0.24);
	// Ends are drier and sun-lightened.
	base = mix(base, base * vec3(1.42, 1.28, 1.10) + 0.006, smoothstep(0.45, 1.0, along) * 0.35);
	base = mix(base, vec3(0.023, 0.016, 0.012), lash);
	// Brows run darker than the hair above them.
	base = mix(base, base * vec3(0.86, 0.74, 0.66), brow);
	tint = base;
	ALBEDO = base * mix(0.30, 1.0, open);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	fibre = normalize(TANGENT);
	NORMAL = normalize(n - fibre * dot(n, fibre));
	shift = (s.g - 0.5) * 0.16 + (COLOR.g - 0.5) * 0.07;
	ROUGHNESS = 0.62;
	SPECULAR = 0.14 * (1.0 - lash);
	AO = open;
	AO_LIGHT_AFFECT = 0.0;
}
float glint(vec3 t, vec3 h, float power) { float d = dot(t, h); return pow(sqrt(max(1.0 - d * d, 0.0)), power) * smoothstep(-1.0, 0.0, d); }
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float across = sqrt(max(1.0 - pow(dot(fibre, LIGHT), 2.0), 0.0));
	float soft = clamp((ndl + 0.30) / 1.69, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(soft, across * soft * 1.5, 0.45) * ATTENUATION * LIGHT_COLOR / PI * mix(0.6, 1.0, open);
	vec3 h = normalize(LIGHT + VIEW);
	float facing = smoothstep(-0.12, 0.35, ndl) * ATTENUATION * open;
	float first = glint(normalize(fibre + NORMAL * (shift - 0.10)), h, 95.0);
	float second = glint(normalize(fibre + NORMAL * (shift + 0.13)), h, 20.0);
	vec3 deep = tint / max(max(tint.r, max(tint.g, tint.b)), 0.02);
	SPECULAR_LIGHT += (vec3(0.030) * first + deep * mix(0.007, 0.026, clamp(tint.g * 3.0, 0.0, 1.0)) * second) * facing * LIGHT_COLOR;
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 5.0) * ATTENUATION * (1.0 - open * 0.55);
	DIFFUSE_LIGHT += deep * through * LIGHT_COLOR * 0.7 / PI;
}
