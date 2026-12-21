shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(.025,.115,.17,1.0);
uniform vec4 crest_color : source_color = vec4(.12,.40,.39,1.0);
uniform vec4 shallow_color : source_color = vec4(.075,.31,.29,1.0);
uniform vec2 island_center = vec2(0.0,-13.0);
uniform vec2 island_radii = vec2(31.0,44.0);
uniform float wave_strength = 1.0;
varying vec3 water_world;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
// Value noise and its exact spatial gradient. Unlike crossed sine waves,
// stretched stochastic bands have irregular crest lengths and spacing.
vec3 noise_gradient(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	vec2 u=f*f*(3.0-2.0*f),du=6.0*f*(1.0-f);
	float a=hash(i),b=hash(i+vec2(1.0,0.0));
	float c=hash(i+vec2(0.0,1.0)),d=hash(i+vec2(1.0));
	float k1=b-a,k2=c-a,k3=a-b-c+d;
	vec2 gradient=du*(vec2(k1,k2)+k3*u.yx);
	return vec3(gradient.x,a+k1*u.x+k2*u.y+k3*u.x*u.y,gradient.y);
}
float noise2(vec2 p) { return noise_gradient(p).y; }
vec3 wave_band(vec2 p,vec2 direction,float frequency,float speed,float amplitude,vec2 offset) {
	vec2 crosswind=vec2(-direction.y,direction.x);
	vec2 q=vec2(dot(p,direction),dot(p,crosswind)*.34)*frequency;
	q+=offset+vec2(TIME*speed,TIME*speed*.073);
	vec3 sample_wave=noise_gradient(q);
	vec2 slope=(direction*sample_wave.x+crosswind*sample_wave.z*.34)*frequency*amplitude*2.0;
	return vec3(slope.x,(sample_wave.y*2.0-1.0)*amplitude,slope.y);
}
vec3 wave(vec2 p) {
	return (wave_band(p,normalize(vec2(.83,.56)),.24,.11,.13,vec2(2.3,7.1))
		+wave_band(p,normalize(vec2(.61,.79)),.57,-.16,.060,vec2(13.4,-3.7))
		+wave_band(p,normalize(vec2(.94,.34)),1.43,.26,.022,vec2(-9.1,21.7))
		+wave_band(p,normalize(vec2(.72,.69)),3.67,-.39,.006,vec2(31.6,16.8)))*wave_strength;
}
void vertex() {
	water_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX.y+=wave(water_world.xz).y;
}
void fragment() {
	vec2 p=water_world.xz;
	vec3 swell=wave(p);
	vec2 drift=vec2(TIME*.055,-TIME*.039);
	vec3 normal=normalize(vec3(-swell.x,1.0,-swell.z));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	float shore_distance=(length((p-island_center)/island_radii)-1.0)*35.0;
	float shallows=(1.0-smoothstep(1.2,11.0,shore_distance))*.82;
	float water_variation=noise2(p*.11+drift)*.65+noise2(p*.41-drift)*.35;
	vec3 color=mix(deep_color.rgb,shallow_color.rgb,shallows);
	color*=.90+water_variation*.18;
	float crest=smoothstep(.045,.12,swell.y)*(0.40+noise2(p*1.9-drift*4.0)*.60);
	float fresnel=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0);
	color=mix(color,crest_color.rgb,crest*.14);
	// The actual sky supplies reflection; softer roughness avoids a hammered
	// metal appearance on every stochastic crest.
	ALBEDO=mix(color,vec3(.22,.34,.40),fresnel*.18);
	ROUGHNESS=.25+water_variation*.055+crest*.035;
	METALLIC=0.0;
	SPECULAR=.58;
}
