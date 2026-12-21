shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone_tint : source_color = vec4(.72,.76,.72,1.0);
uniform float normal_strength = .66;
uniform float texture_scale = .5;
uniform float weathering = .65;
varying vec3 stone_world;
varying vec3 stone_world_normal;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);
}
void vertex() {
	stone_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	stone_world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 p=stone_world*texture_scale;
	vec3 n=normalize(stone_world_normal);
	vec3 w=pow(abs(n),vec3(4.0));
	w/=max(w.x+w.y+w.z,.0001);
	vec3 measured=texture(stone_albedo,p.zy).rgb*w.x+texture(stone_albedo,p.xz).rgb*w.y+texture(stone_albedo,p.xy).rgb*w.z;
	float luminance=dot(measured,vec3(.299,.587,.114));
	// Preserve crevices and veins instead of lifting the whole map to white.
	vec3 mineral=mix(vec3(luminance),measured,.34);
	// A gentle lift opens the dark source map while keeping the veining.
	// Tint remains multiplicative, so roads can be warm without bleaching.
	vec3 color=(pow(max(mineral,vec3(.001)),vec3(.48))*.94+vec3(.055))*stone_tint.rgb;
	float broad=noise2(stone_world.xz*.19+stone_world.y*.12);
	float staining=noise2(vec2(stone_world.x*.8+stone_world.z*.47,stone_world.y*.23));
	float upward=smoothstep(.28,.85,n.y);
	float moisture=(1.0-smoothstep(-1.6,.7,stone_world.y))*weathering;
	float lichen=smoothstep(.50,.78,broad)*(upward*.48+.12)*weathering;
	color=mix(color,color*vec3(.76,.83,.70),lichen);
	color*=1.0-moisture*.27;
	color*=mix(.88,1.06,staining);
	ALBEDO=color*COLOR.rgb;
	vec3 nx=texture(stone_normal,p.zy).xyz*2.0-1.0;
	vec3 ny=texture(stone_normal,p.xz).xyz*2.0-1.0;
	vec3 nz=texture(stone_normal,p.xy).xyz*2.0-1.0;
	nx.z=sqrt(max(1.0-dot(nx.xy,nx.xy),.01));
	ny.z=sqrt(max(1.0-dot(ny.xy,ny.xy),.01));
	nz.z=sqrt(max(1.0-dot(nz.xy,nz.xy),.01));
	vec3 relief=vec3(nx.z*sign(n.x),nx.y,nx.x)*w.x+vec3(ny.x,ny.z*sign(n.y),-ny.y)*w.y+vec3(nz.x,nz.y,nz.z*sign(n.z))*w.z;
	vec3 normal=normalize(mix(n,normalize(relief),normal_strength));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	float roughness=texture(stone_roughness,p.zy).r*w.x+texture(stone_roughness,p.xz).r*w.y+texture(stone_roughness,p.xy).r*w.z;
	ROUGHNESS=clamp(roughness*.43+.48-moisture*.22,.40,.97);
	SPECULAR=.28;
	AO=mix(.72,1.0,smoothstep(.03,.30,luminance));
	AO_LIGHT_AFFECT=.28;
}
