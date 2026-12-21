shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 cloth_color : source_color = vec4(0.70,0.42,0.29,1.0);
uniform vec3 sway_direction = vec3(0.0,0.0,0.08);
uniform float phase = 0.0;

void vertex() {
    float free_edge = sin(UV.x * 3.14159265) * UV.y;
    VERTEX += sway_direction * (sin(TIME * 1.5 + UV.x * 4.0 + phase) + sin(TIME * 2.7 + UV.y * 7.0 + phase) * 0.18) * free_edge;
}

void fragment() {
    vec2 threads = UV * vec2(160.0,220.0);
    float visible_weave = 1.0 - smoothstep(0.7,1.7,max(fwidth(threads.x),fwidth(threads.y)));
    float weave = sin(threads.x * 6.283185) * sin(threads.y * 6.283185) * visible_weave;
    float hem = 1.0 - smoothstep(0.012,0.022,min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
    ALBEDO = cloth_color.rgb * (0.97 + weave * 0.025 + hem * 0.08);
    ROUGHNESS = 0.93;
    SPECULAR = 0.21;
}
