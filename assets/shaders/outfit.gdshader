shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The hero's clothing. A baked zone map says what each patch is made of; dye
// touches only the wool, and every material brings its own relief and sheen.
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform sampler2D zone_map : filter_linear_mipmap_anisotropic; // wool, linen, stitches, metal
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable; // leather, twill
uniform vec4 dye_color : source_color = vec4(0.5,0.5,0.5,1.0);
uniform vec4 linen : source_color = vec4(0.30,0.265,0.225,1.0);
uniform vec4 hide : source_color = vec4(0.335,0.205,0.130,1.0);
uniform vec4 bronze : source_color = vec4(0.56,0.42,0.26,1.0);
uniform float camera_visibility : hint_range(0.0,1.0) = 1.0;
uniform bool is_mantle = false;
uniform float mantle_width = 1.0;
uniform float travel_strength : hint_range(0.0,1.0) = 0.0;
varying float lining;
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx)*0.1031); q += dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float soft(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h12(i),h12(i+vec2(1.0,0.0)),f.x),mix(h12(i+vec2(0.0,1.0)),h12(i+vec2(1.0)),f.x),f.y); }
// Natural dyes on wool: less chroma than the picker swatch, never neon.
vec3 woollen(vec3 dye) { return mix(vec3(dot(dye,vec3(.3,.59,.11))),dye,.74)*.80; }

// Tailored cloth: the shoulder line stays pinned and the hem catches sea wind.
// Smooth geometry, several fold scales and delayed travel response avoid a
// single rigid plank rotating at the neck. This is cosmetic, not collision cloth.
vec3 mantle_surface(vec2 uv, vec3 down) {
	float u = uv.x*2.0-1.0;
	float v = uv.y;
	float free_hem = v*v;
	float wind = sin(TIME*1.7-v*3.0+u*2.1)*0.020 + sin(TIME*3.1-v*5.2+u*5.0)*0.010;
	float fold = (sin(u*9.0+v*1.3)*.60+sin(u*17.0-v*2.1)*.28)*(.004+.034*v);
	vec3 p = vec3(u*(.158+.175*pow(max(v,0.0),.8))*mantle_width,
		1.475-v*.98-.030*u*u*(1.0-v),
		-.150-.105*v-.055*sin(v*3.141593)+.105*u*u*u*u*(1.0-v)+fold);
	// At speed the hem lifts and streams, then settles behind the stride.
	p.z -= free_hem*(wind*(1.0+travel_strength*2.2)+travel_strength*.42);
	p.x += free_hem*sin(TIME*1.3-v*2.0)*(.010+travel_strength*.035);
	p.y += free_hem*travel_strength*.17;
	// Gravity: swing the free cloth about its shoulder seam so it hangs plumb
	// however far the spine leans, held clear of hips and calves.
	vec3 seam = vec3(u*.158*mantle_width,1.475-.030*u*u,-.150+.105*u*u*u*u);
	vec3 hang = p-seam;
	float lean = max(-down.z,0.0);
	vec3 axis = cross(vec3(0.0,-1.0,0.0),down);
	float s = length(axis);
	if (s > .001) {
		axis /= s;
		float c = clamp(-down.y,-1.0,1.0);
		vec3 turned = hang*c+cross(axis,hang)*s+axis*dot(axis,hang)*(1.0-c);
		hang = mix(hang,turned,smoothstep(0.0,.35,v)*.86);
	}
	hang.z -= lean*.13*v+.095*smoothstep(0.0,.5,v);
	return seam+hang;
}

void vertex() {
	if (is_mantle) {
		float side = NORMAL.z < 0.0 ? 1.0 : -1.0;
		vec3 down = normalize(inverse(mat3(MODEL_MATRIX))*vec3(0.0,-1.0,0.0));
		VERTEX = mantle_surface(UV,down);
		vec3 along = normalize(mantle_surface(UV+vec2(.001,0.0),down)-VERTEX);
		vec3 fall = normalize(mantle_surface(UV+vec2(0.0,.001),down)-VERTEX);
		lining = side;
		NORMAL = normalize(cross(along,fall))*side;
		TANGENT = along;
		BINORMAL = fall*side;
	}
}

// Ordered screen-door fade keeps the opaque depth/shadow path on WebGL 2.
float fade_threshold(vec2 pixel) {
	ivec2 p = ivec2(mod(floor(pixel),4.0));
	vec4 row = p.y == 0 ? vec4(0.0,8.0,2.0,10.0) : p.y == 1 ? vec4(12.0,4.0,14.0,6.0) : p.y == 2 ? vec4(3.0,11.0,1.0,9.0) : vec4(15.0,7.0,13.0,5.0);
	return (row[p.x]+0.5)/16.0;
}

void fragment() {
	if (camera_visibility < fade_threshold(FRAGCOORD.xy)) discard;
	vec3 color;
	float wear = soft(UV*vec2(31.0,29.0))*.6+soft(UV*vec2(83.0,79.0))*.4;
	if (is_mantle) {
		float fade = soft(UV*vec2(5.0,7.0))*.6+soft(UV*vec2(19.0,31.0))*.4;
		float crest = sin((UV.x*2.0-1.0)*9.0+UV.y*1.3)*.60+sin((UV.x*2.0-1.0)*17.0-UV.y*2.1)*.28;
		color = woollen(dye_color.rgb)*mix(.80,.96,fade)*mix(1.0,.66+.34*smoothstep(-.75,.45,-crest*lining),UV.y);
		// Sun-bleached shoulders, salt-stained and frayed at the hem.
		color = mix(color,color*1.35+.03,smoothstep(.35,0.0,UV.y)*.35);
		float salt = smoothstep(.80,.99,UV.y+(fade-.5)*.22);
		color = mix(color,vec3(.44,.40,.33),salt*.55);
		if (lining > 0.0) color = mix(color,vec3(.30,.23,.17),.72);
		float edge_distance = min(min(UV.x,1.0-UV.x)*1.6,1.0-UV.y);
		float border = smoothstep(.052,.048,edge_distance)*smoothstep(.030,.034,edge_distance);
		float wave = 1.0-smoothstep(.0035,.0060,abs(UV.y-(.885+.012*sin(UV.x*75.0))));
		color = mix(color,vec3(.62,.45,.20)*mix(.6,1.1,fade),max(border,wave*step(.05,min(UV.x,1.0-UV.x)))*.75);
		if (edge_distance < .012*soft(UV*vec2(70.0,60.0))) discard;
		// Crumpled wool: fine relief from a height function, not a texture.
		vec2 q = UV*vec2(16.0,24.0);
		float h0 = soft(q)+soft(q*2.7)*.45;
		vec2 slope = vec2(soft(q+vec2(.08,0.0))+soft((q+vec2(.08,0.0))*2.7)*.45-h0,soft(q+vec2(0.0,.08))+soft((q+vec2(0.0,.08))*2.7)*.45-h0);
		NORMAL = normalize(NORMAL-(TANGENT*slope.x+BINORMAL*slope.y)*1.5);
		vec2 twill = texture(relief_map,UV*vec2(15.0,30.0)).ba*2.0-1.0;
		NORMAL = normalize(NORMAL+(TANGENT*twill.x+BINORMAL*twill.y)*.62);
		ROUGHNESS = .88;
		SPECULAR = .28;
		RIM = .14;
		RIM_TINT = .8;
	} else {
		vec4 zone = texture(zone_map,UV);
		vec3 painted = texture(base_map,UV).rgb;
		vec3 orm = texture(orm_map,UV).rgb;
		float metal = zone.a;
		float wool = zone.r*(1.0-metal), flax = zone.g*(1.0-metal), leather = clamp(1.0-wool-flax-metal,0.0,1.0);
		float stitch = zone.b*2.0;
		vec3 cloth = woollen(dye_color.rgb)*mix(.70,1.06,wear)*mix(.55,1.35,zone.b);
		// Undershirt and trousers are undyed, just a breath of the cloak's colour.
		vec3 under = mix(linen.rgb,woollen(dye_color.rgb),.16)*mix(.62,.98,wear)*mix(.55,1.40,zone.b);
		vec3 skin = hide.rgb*mix(.58,1.12,wear)*pow(max(stitch,.05),1.25);
		skin = mix(skin,vec3(.36,.235,.145),smoothstep(1.12,1.55,stitch)*.65);
		vec3 plate = bronze.rgb*mix(.45,1.1,smoothstep(.05,.75,dot(painted,vec3(.33))))*mix(.72,1.05,wear);
		plate = mix(plate,vec3(.10,.15,.13),smoothstep(.45,.85,wear)*.6);
		color = cloth*wool+under*flax+skin*leather+plate*metal;
		vec4 fine = texture(relief_map,UV*22.0)*2.0-1.0;
		vec2 bump = texture(normal_map,UV).rg*2.0-1.0;
		bump = bump*1.1+fine.rg*leather*.42+fine.ba*(wool*.42+flax*.34);
		NORMAL = normalize(NORMAL+TANGENT*bump.x+BINORMAL*bump.y);
		AO = clamp(orm.r,.25,1.0);
		AO_LIGHT_AFFECT = .45;
		color *= mix(.55,1.0,orm.r);
		METALLIC = metal*.92;
		ROUGHNESS = wool*.90+flax*.86+leather*mix(.66,.44,smoothstep(.9,1.5,stitch))+metal*mix(.36,.62,wear);
		SPECULAR = mix(.30,.45,leather);
		RIM = (wool+flax)*.12;
		RIM_TINT = .75;
	}
	ALBEDO = clamp(color,vec3(0.002),vec3(0.95));
}
