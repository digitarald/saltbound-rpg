shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Keep photographic contrast; rotated broad patches break repetition.
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_pbr = false;
uniform float detail_strength = 1.0;
uniform vec4 soil_tint : source_color = vec4(.42,.36,.25,1.0);
uniform vec4 moss_tint : source_color = vec4(.28,.35,.18,1.0);
varying vec3 ground_world;
varying vec3 ground_normal_world;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);
}
float strata(vec2 p) {
	return noise2(p)*.58+noise2(p*2.03+7.9)*.28+noise2(p*4.09-4.1)*.14;
}
void vertex() {
	ground_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	ground_normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 p=ground_world.xz;
	float meadow=strata(p*.085);
	float exposed=strata(p*.31+vec2(19.1,-8.3));
	float blending=smoothstep(.25,.75,meadow);
	vec3 terrain_normal=normalize(ground_normal_world);
	vec3 ground_normal=terrain_normal;
	// Project the world-space texture axes onto the actual terrace surface.
	// Normal-map detail tilts with the mesh instead of flattening raised land.
	vec3 terrain_tangent=normalize(vec3(1.0,0.0,0.0)-terrain_normal*terrain_normal.x);
	vec3 terrain_bitangent=normalize(cross(terrain_normal,terrain_tangent));
	vec3 color=mix(soil_tint.rgb,moss_tint.rgb,blending);
	float roughness=.92;
	float cavities=1.0;
	if(use_pbr) {
		vec2 uv_a=p*.5;
		vec2 uv_b=vec2(-p.y,p.x)*.36+vec2(3.7,8.2);
		vec3 a=texture(soil_albedo,uv_a).rgb;
		vec3 b=texture(soil_albedo,uv_b).rgb;
		vec3 measured=mix(a,b,smoothstep(.34,.66,exposed));
		float luminance=dot(measured,vec3(.299,.587,.114));
		// Soil, leaf litter and grass remain distinct rather than becoming
		// a single gray-green texture value.
		color=measured*mix(vec3(1.14,1.03,.86),vec3(.90,1.12,.91),blending);
		color=mix(color,mix(soil_tint.rgb,moss_tint.rgb,blending),.09);
		color*=mix(.78,1.12,smoothstep(.18,.81,meadow));
		vec3 na=texture(soil_normal,uv_a).xyz*2.0-1.0;
		vec3 nb=texture(soil_normal,uv_b).xyz*2.0-1.0;
		vec2 tangent_relief=mix(na.xy,vec2(-nb.y,nb.x),smoothstep(.34,.66,exposed));
		vec3 relief=terrain_tangent*tangent_relief.x+terrain_bitangent*tangent_relief.y;
		ground_normal=normalize(terrain_normal+relief*.78*detail_strength);
		roughness=mix(texture(soil_roughness,uv_a).r,texture(soil_roughness,uv_b).r,smoothstep(.34,.66,exposed));
		cavities=mix(.78,1.0,smoothstep(.035,.31,luminance));
	}
	float coast=length((p-vec2(0.0,-13.0))/vec2(31.0,44.0));
	float coastal_mineral=smoothstep(.79,1.03,coast+strata(p*.37)*.12)*smoothstep(.30,.69,exposed);
	float highland=smoothstep(.75,3.8,ground_world.y+meadow*.65);
	float exposed_slope=smoothstep(.025,.115,1.0-terrain_normal.y);
	float terrace_mineral=highland*(exposed_slope*.72+.16)*smoothstep(.30,.70,exposed);
	float mineral=max(coastal_mineral,terrace_mineral);
	vec3 chalk=vec3(.44,.415,.31)*(.80+noise2(p*4.0)*.27);
	color=mix(color,chalk,mineral*.68);
	ALBEDO=color;
	NORMAL=normalize((VIEW_MATRIX*vec4(ground_normal,0.0)).xyz);
	ROUGHNESS=clamp(roughness*.88+.13,.72,.99);
	SPECULAR=.24;
	AO=cavities;
	AO_LIGHT_AFFECT=.22;
}
