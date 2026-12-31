shader_type spatial;
render_mode cull_disabled;
#include "nacre_common.gdshaderinc"
// The people of Nacre: one draw each. The skeleton is a texture (villagers.gd
// bakes it), the wardrobe is a zone number per vertex, and dyes are uniforms.
uniform sampler2D moves : filter_nearest, repeat_disable; // turn, then offset + scale
uniform sampler2D skin_map : filter_linear_mipmap_anisotropic; // detail, blood, hair, oil
uniform sampler2D skin_detail : filter_linear_mipmap_anisotropic; // cavity, normal y, thinness, normal x
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable; // leather, twill
uniform vec4 tone : source_color = vec4(0.58, 0.39, 0.29, 1.0);
uniform vec4 hair_tone : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform vec4 dye_a : source_color = vec4(0.40, 0.34, 0.26, 1.0);
uniform vec4 dye_b : source_color = vec4(0.22, 0.30, 0.36, 1.0);
uniform vec4 iris : source_color = vec4(0.25, 0.16, 0.08, 1.0);
uniform vec3 head_pivot = vec3(0.0, 1.6, -0.017);
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float stone_line = -99.0; // everything below this world height is marble
uniform float tide : hint_range(0.0, 1.0) = 0.0; // sea-light, for Thessa alone
// Rows of the two clips being blended, and how far along the second one is.
instance uniform vec4 pose = vec4(0.0, 0.0, 0.0, 1.0); // row from, row to, blend, visibility
instance uniform vec4 gaze = vec4(0.0); // yaw, pitch, blink, wet line
const int HEAD = 6;
const int SKIN = 0, CLOTH_A = 1, CLOTH_B = 2, HAIR = 3, LEATHER = 4, STRAW = 5, WOOD = 6, EYE = 7, METAL = 8, CLAY = 9, NET = 10, LINEN = 11, GLOW = 12;
varying flat int zone;
varying vec3 scatter;
varying float gloss;
varying float strand;
varying vec3 along;
varying vec3 kept; // shade, hue, height above the wearer's feet

vec3 turned(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
void bone_at(int b, float row, out vec4 q, out vec4 t) {
	int y = int(row);
	vec4 q0 = texelFetch(moves, ivec2(b * 2, y), 0), q1 = texelFetch(moves, ivec2(b * 2, y + 1), 0);
	float f = fract(row);
	q = normalize(mix(q0, q1, f));
	t = mix(texelFetch(moves, ivec2(b * 2 + 1, y), 0), texelFetch(moves, ivec2(b * 2 + 1, y + 1), 0), f);
}
void moved(int b, vec4 at, out vec4 q, out vec4 t) {
	bone_at(b, at.y, q, t);
	if (at.z < 0.999) {
		vec4 p, s;
		bone_at(b, at.x, p, s);
		q = normalize(mix(dot(p, q) < 0.0 ? -p : p, q, at.z));
		t = vec4(mix(s.xyz, t.xyz, at.z), at.z < 0.5 ? s.w : t.w);
	}
}
void vertex() {
	zone = int(COLOR.r * 255.0 / 16.0);
	vec2 high = floor((CUSTOM0.xy + 0.5) / 128.0), more = floor((CUSTOM0.zw + 0.5) / 256.0);
	ivec4 bones = ivec4(vec4(CUSTOM0.x - high.x * 128.0, high.x, CUSTOM0.y - high.y * 128.0, high.y) + 0.5);
	vec4 weights = vec4(CUSTOM0.z - more.x * 256.0, more.x, CUSTOM0.w - more.y * 256.0, more.y) / 255.0;
	vec3 p = vec3(0.0), n = vec3(0.0);
	float head = 0.0;
	for (int k = 0; k < 4; k++) {
		if (weights[k] < 0.004) continue;
		vec4 q, t;
		moved(bones[k], pose, q, t);
		p += weights[k] * (turned(q, VERTEX) * t.w + t.xyz);
		n += weights[k] * turned(q, NORMAL);
		head += weights[k] * (bones[k] == HEAD ? 1.0 : bones[k] == HEAD - 1 ? 0.45 : 0.0);
	}
	if (head > 0.0 && abs(gaze.x) + abs(gaze.y) > 0.001) {
		vec4 q, t;
		moved(HEAD, pose, q, t);
		vec3 pivot = turned(q, head_pivot) + t.xyz;
		float yaw = gaze.x * head, pitch = gaze.y * head;
		mat3 look = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw))) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(pitch), sin(pitch)), vec3(0.0, -sin(pitch), cos(pitch)));
		p = pivot + look * (p - pivot);
		n = look * n;
	}
	vec3 world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec2 wind = nacre_wind(world, 0.16 + 0.10 * sin(world.y * 5.0 + TIME * 2.3)) * COLOR.a * COLOR.a;
	p += transpose(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y);
	kept = vec3(COLOR.g, COLOR.b, world.y);
	VERTEX = p;
	NORMAL = normalize(n);
}
float grain4(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
vec3 woollen(vec3 dye) { return mix(vec3(dot(dye, vec3(0.3, 0.59, 0.11))), dye, 0.78) * 0.86; }
void fragment() {
	if (pose.w < grain4(FRAGCOORD.xy)) discard;
	// Tangents from the screen: cheaper than carrying them on fourteen people.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 a = cross(dy, NORMAL), b = cross(NORMAL, dx);
	vec3 T = a * ux.x + b * uy.x, B = a * ux.y + b * uy.y;
	float scale = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	T *= scale; B *= scale;
	float shade = kept.x * (FRONT_FACING ? 1.0 : 0.38);
	vec3 color = vec3(0.3);
	vec2 bump = vec2(0.0);
	float rough = 0.88, spec = 0.28;
	float wear = vnoise(UV * 9.0) * 0.6 + vnoise(UV * 31.0) * 0.4;
	scatter = vec3(0.05);
	strand = 0.0;
	along = vec3(0.0);
	if (zone == SKIN) {
		vec4 c = texture(skin_map, UV), d = texture(skin_detail, UV);
		float light_skin = smoothstep(0.02, 0.42, dot(tone.rgb, vec3(0.3, 0.6, 0.1)));
		vec3 flesh = tone.rgb * pow(c.r * 2.0, 1.25 + age * 0.9);
		flesh = mix(flesh, flesh * mix(vec3(1.08, 0.80, 0.80), vec3(1.03, 0.66, 0.65), light_skin), clamp(c.g * 1.05, 0.0, 1.0));
		flesh = mix(flesh, hair_tone.rgb * 0.75, clamp(c.b * 0.88, 0.0, 0.92));
		color = flesh * mix(vec3(0.62, 0.48, 0.44), vec3(1.0), d.r) * mix(vec3(0.42, 0.30, 0.27), vec3(1.0), shade);
		bump = (d.ag * 2.0 - 1.0) * (1.0 + age * 0.8);
		scatter = mix(vec3(0.07, 0.052, 0.045), vec3(0.115, 0.075, 0.060), light_skin);
		gloss = c.a;
		rough = mix(0.62, 0.40, gloss);
		spec = 0.36;
		shade = 1.0;
	} else if (zone == EYE) {
		vec2 p = UV * 2.0 - 1.0;
		p.x -= gaze.x * 0.12;
		float r = length(p) / 0.41;
		color = mix(vec3(0.42, 0.38, 0.34), iris.rgb * (0.7 + 0.9 * smoothstep(0.2, -0.6, p.y)), smoothstep(1.08, 0.94, r));
		color = mix(color, vec3(0.004), smoothstep(0.42, 0.34, r));
		color *= mix(0.30, 1.0, smoothstep(0.42, -0.02, p.y));
		rough = 0.10; spec = 0.5; shade = 1.0;
	} else if (zone == HAIR) {
		vec2 q = vec2(UV.x * 90.0, UV.y * 5.0);
		float fine = vnoise(q) * 0.6 + vnoise(q * vec2(2.7, 1.3)) * 0.4;
		float pale = smoothstep(0.05, 0.5, hair_tone.g);
		color = hair_tone.rgb * mix(mix(0.45, 0.80, pale), mix(1.45, 1.05, pale), fine) * (0.85 + kept.y * 0.35);
		strand = 1.0;
		along = normalize(B + vec3(1e-5));
		bump.x = (fine - 0.5) * 0.9;
		rough = 0.62; spec = 0.12;
	} else if (zone == CLOTH_A || zone == CLOTH_B || zone == LINEN) {
		vec3 dye = zone == CLOTH_A ? woollen(dye_a.rgb) : zone == CLOTH_B ? woollen(dye_b.rgb) : vec3(0.50, 0.455, 0.375);
		color = dye * mix(0.74, 1.10, wear);
		// Sun takes the colour out of ridges; salt and dust settle low.
		color = mix(color, color * 1.25 + 0.02, smoothstep(0.88, 1.0, shade) * 0.35);
		bump = (texture(relief_map, UV * 9.0).ba * 2.0 - 1.0) * 0.55;
		bump += vec2(vnoise(UV * 26.0 + 3.0) - 0.5, vnoise(UV * 24.0 + 9.0) - 0.5) * 0.35;
	} else if (zone == LEATHER) {
		color = mix(vec3(0.115, 0.066, 0.040), vec3(0.23, 0.140, 0.085), wear);
		bump = (texture(relief_map, UV * 6.0).rg * 2.0 - 1.0) * 0.5;
		rough = 0.60; spec = 0.42;
	} else if (zone == STRAW) {
		float weave = sin(UV.x * 6.283) * sin(UV.y * 6.283);
		color = mix(vec3(0.30, 0.215, 0.105), vec3(0.55, 0.43, 0.235), 0.5 + 0.5 * weave) * mix(0.75, 1.1, wear);
		bump = vec2(cos(UV.x * 6.283), cos(UV.y * 6.283)) * 0.18;
		rough = 0.80;
	} else if (zone == WOOD) {
		float g = vnoise(vec2(UV.x * 60.0, UV.y * 4.0));
		color = mix(vec3(0.155, 0.105, 0.066), vec3(0.32, 0.235, 0.155), g * 0.7 + wear * 0.3);
		rough = 0.78;
	} else if (zone == METAL) {
		color = vec3(0.17, 0.135, 0.095) * mix(0.6, 1.2, wear); rough = 0.42; spec = 0.8;
	} else if (zone == CLAY) {
		color = mix(vec3(0.36, 0.175, 0.095), vec3(0.50, 0.29, 0.175), wear);
		rough = 0.82;
	} else if (zone == NET) {
		vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * UV * 24.0;
		vec2 g = abs(fract(q) - 0.5);
		float wide = max(fwidth(q.x), fwidth(q.y));
		// Far away the mesh closes to a haze instead of crawling.
		float cord = max(g.x, g.y) - (0.5 - 0.085);
		if (cord < 0.0 && grain4(FRAGCOORD.xy) > clamp(wide * 0.75, 0.0, 0.55)) discard;
		color = vec3(0.20, 0.155, 0.095) * mix(0.7, 1.2, wear);
	} else {
		color = vec3(1.0, 0.62, 0.26);
		EMISSION = vec3(1.0, 0.46, 0.13) * (2.6 + 0.5 * sin(TIME * 7.0) * sin(TIME * 3.1));
	}
	float marble = smoothstep(0.05, -0.05, kept.z - stone_line - (vnoise(UV * 22.0) - 0.5) * 0.28);
	if (marble > 0.0) {
		float vein = smoothstep(0.42, 0.50, vnoise(UV * 7.0 + vnoise(UV * 19.0))) * smoothstep(0.58, 0.50, vnoise(UV * 7.0 + vnoise(UV * 19.0)));
		color = mix(color, vec3(0.60, 0.585, 0.54) * mix(0.82, 1.0, wear) - vein * 0.16, marble);
		rough = mix(rough, 0.72, marble); spec = mix(spec, 0.35, marble); scatter *= 1.0 - marble; strand *= 1.0 - marble;
	}
	// Whatever has been in the sea is darker and shines.
	float wet = smoothstep(0.05, -0.12, kept.z - gaze.w);
	color *= mix(1.0, 0.52, wet);
	rough = mix(rough, 0.32, wet * 0.8);
	ALBEDO = clamp(color * mix(0.34, 1.0, shade), vec3(0.002), vec3(0.95));
	NORMAL = normalize(NORMAL + T * bump.x + B * bump.y);
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = mix(0.35, 1.0, shade);
	if (tide > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
		float veins = smoothstep(0.60, 0.86, vnoise(vec2(UV.x * 13.0, UV.y * 13.0 - TIME * 0.7)) * 0.7 + vnoise(UV * 31.0 + TIME * 0.4) * 0.35);
		EMISSION += (1.0 - marble) * vec3(0.03, 0.46, 0.44) * tide * (rim * 0.75 + (zone == EYE ? 1.6 : zone == SKIN ? 0.10 : veins * 0.30));
	}
	AO_LIGHT_AFFECT = 0.3;
}
float lobe(float ndh, float r) { float a = r * r; float q = ndh * ndh * (a * a - 1.0) + 1.0; return a * a / (PI * q * q); }
void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 wrapped = clamp((vec3(ndl) + scatter) / ((1.0 + scatter) * (1.0 + scatter)), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0);
	float ndh = max(dot(NORMAL, h), 0.0);
	float fibre = dot(along, h);
	float shine = mix(lobe(ndh, ROUGHNESS), pow(sqrt(max(1.0 - fibre * fibre, 0.0)), 40.0) * 1.2, strand);
	float visible = 0.25 / max(mix(max(ndl, 0.0), 1.0, 0.3) * mix(max(dot(NORMAL, VIEW), 0.0), 1.0, 0.3), 0.1);
	SPECULAR_LIGHT += shine * visible * f * max(ndl, 0.0) * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT * 2.0;
}
