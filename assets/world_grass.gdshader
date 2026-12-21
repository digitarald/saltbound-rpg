shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 root_color : source_color = vec4(0.19,0.27,0.13,1.0);
uniform vec4 tip_color : source_color = vec4(0.63,0.68,0.37,1.0);
uniform float fade_start = 29.0;
uniform float fade_end = 43.0;
uniform float wind_strength = 0.105;
varying float blade_height;
varying float variation;

void vertex() {
	vec3 origin=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	blade_height=UV.y;
	variation=INSTANCE_CUSTOM.y;
	float distance_to_camera=distance(CAMERA_POSITION_WORLD,origin);
	// Shrink the tip into its root before the spatial chunk is culled. This
	// stays in the opaque pass on both renderers instead of alpha-sorting grass.
	float presence=1.0-smoothstep(fade_start,fade_end,distance_to_camera);
	VERTEX*=presence;
	float anchored=UV.y*UV.y;
	float phase=INSTANCE_CUSTOM.x*6.28318;
	float gust=sin(TIME*0.80+origin.x*0.20+origin.z*0.15)*.72+sin(TIME*.31+origin.z*.08)*.28;
	float ripple=sin(TIME*2.6+UV.y*4.0+phase+origin.z*0.7);
	VERTEX.x+=anchored*wind_strength*(gust+ripple*0.21)*presence;
	VERTEX.z+=anchored*wind_strength*0.46*sin(TIME*1.31+origin.x*.42+phase)*presence;
	NORMAL=normalize(NORMAL+vec3(-gust*anchored*.16,0.0,ripple*anchored*.06));
}
void fragment() {
	float rib=1.0-abs(UV.x-.5)*2.0;
	vec3 leaf=mix(root_color.rgb,tip_color.rgb,smoothstep(.05,.95,blade_height)*(.62+variation*.32));
	// Fine midribs and muted straw tips give each curved ribbon readable form.
	float ridge=pow(rib,9.0)*.08;
	leaf=mix(leaf,vec3(.53,.49,.29),smoothstep(.82,1.0,variation)*blade_height*.30);
	ALBEDO=leaf*(.92+variation*.14+ridge)*mix(.60,1.0,smoothstep(0.0,.36,blade_height));
	ROUGHNESS=.77;
	SPECULAR=.23;
	BACKLIGHT=tip_color.rgb*.32;
	AO=mix(.58,1.0,smoothstep(0.0,.65,blade_height));
}
