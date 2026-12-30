shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform vec4 dye_color : source_color = vec4(0.5,0.5,0.5,1.0);
uniform int dye_role = 0;
uniform bool has_base = true;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float camera_visibility : hint_range(0.0,1.0) = 1.0;
uniform bool has_normal = false;
uniform bool has_orm = false;
uniform bool separate_roughness = false;
uniform float roughness_base = 0.7;
uniform float metalness_base = 0.0;
uniform float normal_strength = 1.0;
uniform bool is_eye = false;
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
	vec4 base = (has_base ? texture(base_map, UV) : vec4(1.0)) * base_color;
	vec3 color = base.rgb;
	float cloth_mask = 0.0;
	if (dye_role == 0) {
		// WebGL Compatibility shades in sRGB.
		vec3 reference = vec3(0.667,0.451,0.314);
		vec3 detail = clamp(base.rgb / reference,vec3(0.38),vec3(1.40));
		color = dye_color.rgb * detail;
	} else if (dye_role == 1) {
		float luminance = dot(base.rgb, vec3(0.2126,0.7152,0.0722));
		float reference = 0.55;
		float detail = clamp(luminance / reference,0.35,1.25);
		color = dye_color.rgb * detail;
	} else if (dye_role == 2) {
		// Bounded fabric detail keeps a deep dye deep, without tinting leather.
		cloth_mask = smoothstep(1.18,1.7,base.g / max(max(base.r,base.b),0.002));
		float reference = 0.30;
		// Preserve painted fold shadows. Clamping them to 68% previously erased
		// almost all of the tailored jacket's folds after recolouring.
		float detail = clamp(pow(base.g / reference,0.8),0.25,1.30);
		color = mix(base.rgb,woollen(dye_color.rgb) * detail,cloth_mask);
	}
	if (is_mantle) {
		cloth_mask = 1.0;
		float fade = soft(UV*vec2(5.0,7.0))*.6+soft(UV*vec2(19.0,31.0))*.4;
		color = woollen(dye_color.rgb)*mix(.62,.98,fade);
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
	}
	// Sub-pixel weave disappears continuously instead of shimmering at distance.
	vec2 thread_uv = UV*420.0;
	float thread_visibility = 1.0-smoothstep(.25,1.0,max(fwidth(thread_uv.x),fwidth(thread_uv.y)));
	float weave = sin(thread_uv.x*6.283185)*sin(thread_uv.y*6.283185);
	color *= 1.0+weave*.025*cloth_mask*thread_visibility;
	ALBEDO = clamp(color,vec3(0.002),vec3(0.98));
	EMISSION = emission_color;
	ROUGHNESS = roughness_base;
	METALLIC = metalness_base;
	SPECULAR = .42;
	if (has_orm) {
		vec3 orm = texture(orm_map,UV).rgb;
		ROUGHNESS = clamp(separate_roughness ? orm.r : orm.g,0.25,0.95);
		if (!separate_roughness) {
			AO = clamp(orm.r,.25,1.0);
			AO_LIGHT_AFFECT = .4;
			METALLIC = orm.b;
		}
	}
	ROUGHNESS = mix(ROUGHNESS,max(ROUGHNESS,0.80),cloth_mask);
	RIM = cloth_mask*.12;
	RIM_TINT = .75;
	if (dye_role == 0) {
		ROUGHNESS = clamp(ROUGHNESS*.76,.46,.72);
		SPECULAR = .32;
		// Gentle warm transmission is supported in Compatibility; no screen-space
		// subsurface effect is required and dark complexions retain their colour.
		BACKLIGHT = color*vec3(.12,.042,.025);
	} else if (dye_role == 1) {
		ROUGHNESS = clamp(ROUGHNESS*.76,.38,.68);
		SPECULAR = .5;
		RIM = .16;
		RIM_TINT = .65;
	}
	if (is_eye) {
		ROUGHNESS = .19;
		SPECULAR = .7;
	}
	if (has_normal) {
		NORMAL_MAP = texture(normal_map,UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
