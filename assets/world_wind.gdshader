shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 leaf_color : source_color = vec4(0.35,0.48,0.36,1.0);
uniform vec4 sun_color : source_color = vec4(0.64,0.69,0.43,1.0);
uniform float grass = 0.0;
uniform float wind_weight = 0.07;
uniform float detail_fade = 0.0;
uniform float fade_start = 50.0;
uniform float fade_end = 62.0;
uniform float silver_back = 0.28;
uniform float pigment_mix = 1.0;
varying vec3 wind_world;
varying vec3 leaf_world_normal;
varying float blade_height;
varying vec3 foliage_tint;

void vertex() {
	wind_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Pigment follows world-up, independent of the orbiting camera. Fragment
	// NORMAL is view-space and must remain reserved for actual lighting.
	leaf_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float distance_to_camera=distance(CAMERA_POSITION_WORLD,(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz);
	float presence=mix(1.0,1.0-smoothstep(fade_start,fade_end,distance_to_camera),detail_fade);
	VERTEX*=presence;
	blade_height = clamp(UV.y, 0.0, 1.0);
	foliage_tint = COLOR.rgb;
	float anchored = mix(0.55 + max(VERTEX.y, 0.0) * 0.23, blade_height * blade_height, grass);
	float slow = sin(TIME * 0.85 + wind_world.x * 0.24 + wind_world.z * 0.19);
	float flutter = sin(TIME * 2.5 + wind_world.z * 1.2 + wind_world.x * 0.7);
	VERTEX.x += anchored * wind_weight * (slow + flutter * 0.19)*presence;
	VERTEX.z += anchored * wind_weight * 0.48 * sin(TIME * 1.1 + wind_world.x * 0.8)*presence;
}

void fragment() {
	float tip = mix(clamp(normalize(leaf_world_normal).y * .36 + .30, 0.0, .80), blade_height*.65, grass);
	vec3 pigment=mix(leaf_color.rgb,sun_color.rgb,tip);
	pigment=mix(vec3(1.0),pigment,pigment_mix);
	vec3 underside=mix(pigment,vec3(.66,.70,.57),silver_back);
	float midrib=pow(1.0-abs(UV.x*2.0-1.0),18.0)*.045;
	ALBEDO=(FRONT_FACING ? pigment : underside)*foliage_tint*(.94+midrib);
	ROUGHNESS = .73;
	SPECULAR = .27;
	BACKLIGHT = pigment*.26;
	AO=clamp(.80+foliage_tint.g*.20,.65,1.0);
}
