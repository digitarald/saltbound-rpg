shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley;

varying vec3 foam_world;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);
}
float wave_band(vec2 p,vec2 direction,float frequency,float speed,float amplitude,vec2 offset) {
	vec2 crosswind=vec2(-direction.y,direction.x);
	vec2 q=vec2(dot(p,direction),dot(p,crosswind)*.34)*frequency;
	q+=offset+vec2(TIME*speed,TIME*speed*.073);
	return (noise2(q)*2.0-1.0)*amplitude;
}
void vertex() {
	foam_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec2 p=foam_world.xz;
	VERTEX.y+=wave_band(p,normalize(vec2(.83,.56)),.24,.11,.13,vec2(2.3,7.1))
		+wave_band(p,normalize(vec2(.61,.79)),.57,-.16,.060,vec2(13.4,-3.7))
		+wave_band(p,normalize(vec2(.94,.34)),1.43,.26,.022,vec2(-9.1,21.7))
		+wave_band(p,normalize(vec2(.72,.69)),3.67,-.39,.006,vec2(31.6,16.8));
}
void fragment() {
	vec2 p=foam_world.xz;
	float lace=noise2(p*3.2+vec2(TIME*.13,-TIME*.09));
	float spread=noise2(p*.63-vec2(TIME*.06,0.0));
	float tide=sin(TIME*.57+noise2(p*.21)*2.7)*.5+.5;
	float front=UV.y+spread*.16-tide*.09;
	float breaker=1.0-smoothstep(.025,.12,abs(front-.24));
	float wash=(1.0-smoothstep(.13,.78,front))*smoothstep(.27,.69,lace);
	float edge=smoothstep(0.0,.09,UV.y)*(1.0-smoothstep(.70,1.0,UV.y));
	float coverage=max(breaker*smoothstep(.23,.56,lace),wash*.62)*edge;
	ALBEDO=mix(vec3(.40,.61,.58),vec3(.77,.83,.75),smoothstep(.35,.79,lace));
	ROUGHNESS=.86;
	SPECULAR=.16;
	ALPHA=coverage*.64;
}
