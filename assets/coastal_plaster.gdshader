shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 paint_color : source_color = vec4(0.78, 0.72, 0.58, 1.0);
varying vec3 local_position;

float hash3(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

float soft_noise(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash3(i), hash3(i + vec3(1,0,0)), f.x),
                   mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
               mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
                   mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() { local_position = VERTEX; }

void fragment() {
    float broad = soft_noise(local_position * 1.8);
    float lime = soft_noise(local_position * 16.0);
    float grain = soft_noise(local_position * 83.0);
    // Hand-brushed limewash with broad cloudy pigment, never high-contrast TV static.
    vec3 pigment = paint_color.rgb * (0.93 + 0.10 * broad + 0.025 * lime);
    ALBEDO = pigment;
    ROUGHNESS = 0.80 + 0.12 * lime;
    SPECULAR = 0.22;
    // Tiny plaster relief modulates the normal, keeping the rolled edge geometry dominant.
    vec3 dx = dFdx(VERTEX);
    vec3 dy = dFdy(VERTEX);
    vec3 r1 = cross(dy, NORMAL);
    vec3 r2 = cross(NORMAL, dx);
    float determinant = dot(dx, r1);
    vec3 gradient = sign(determinant) * (dFdx(grain) * r1 + dFdy(grain) * r2);
    NORMAL = normalize(abs(determinant) * NORMAL - gradient * 0.0008);
}
