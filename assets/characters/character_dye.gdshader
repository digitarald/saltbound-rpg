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

// Tailored cloth: the shoulder line stays pinned and the hem catches sea wind.
// Smooth geometry, several fold scales and delayed travel response avoid a
// single rigid plank rotating at the neck. This is cosmetic, not collision cloth.
vec3 mantle_surface(vec2 uv) {
	float u = uv.x*2.0-1.0;
	float v = uv.y;
	float free_hem = v*v;
	float wind = sin(TIME*1.7-v*3.0+u*2.1)*0.018 + sin(TIME*3.1-v*5.2+u*5.0)*0.008;
	float fold = sin(u*12.56637+v*0.8)*(.004+.020*v);
	vec3 p = vec3(u*(.18+.085*sin(v*2.199115))*mantle_width,
		1.48-v*.78-.025*cos(u*1.570796),
		-.18-.095*v-.032*sin(v*3.141593)+fold);
	p.z -= free_hem*(wind*(1.0+travel_strength*1.4)+travel_strength*.16);
	p.x += free_hem*sin(TIME*1.3-v*2.0)*(.008+travel_strength*.026);
	p.y += free_hem*travel_strength*.045;
	return p;
}

void vertex() {
	if (is_mantle) {
		float side = NORMAL.z < 0.0 ? 1.0 : -1.0;
		VERTEX = mantle_surface(UV);
		vec3 along = normalize(mantle_surface(UV+vec2(.001,0.0))-VERTEX);
		vec3 down = normalize(mantle_surface(UV+vec2(0.0,.001))-VERTEX);
		NORMAL = normalize(cross(along,down))*side;
		TANGENT = along;
		BINORMAL = down*side;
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
		color = mix(base.rgb,dye_color.rgb * detail,cloth_mask);
	}
	if (is_mantle) {
		cloth_mask = 1.0;
		color = dye_color.rgb*.72;
		// Woven edging and a quiet wave stitch, made in UV space so they follow
		// the cloth instead of swimming over it as the character turns.
		float edge_distance = min(min(UV.x,1.0-UV.x),1.0-UV.y);
		float border = 1.0-smoothstep(.018,.030,edge_distance);
		float stitch = 1.0-smoothstep(.002,.005,abs(UV.y-(.875+.006*sin(UV.x*56.5487))));
		color = mix(color,vec3(.56,.39,.18),border*.7+stitch*.45);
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
