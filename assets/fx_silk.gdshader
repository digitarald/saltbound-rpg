shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Original flowing sea silk, shared by spectral mantles and guardian membranes.
uniform vec4 silk_color : source_color = vec4(0.12, 0.32, 0.35, 0.85);
uniform vec4 edge_color : source_color = vec4(0.35, 0.75, 0.69, 1.0);
uniform float sway = 0.08;
uniform float opacity = 0.85;
uniform float glow = 0.12;
uniform float phase = 0.0;
uniform float membrane = 0.0;
varying vec3 rest_position;

void vertex() {
    rest_position = VERTEX;
    float loose = smoothstep(0.04, 0.95, UV.y);
    float ripple = sin(UV.x * 32.0 + TIME * 2.0 + phase) * 0.65
                 + sin(UV.x * 14.0 - TIME * 1.3 + UV.y * 7.0) * 0.35;
    VERTEX += NORMAL * ripple * sway * loose;
    VERTEX.y += sin(UV.x * 21.0 + TIME * 1.4 + phase) * sway * 0.45 * loose;
}

void fragment() {
    float thread = sin(UV.x * 185.0) * sin(UV.y * 160.0) * 0.04;
    float folds = 0.82 + 0.18 * sin(UV.x * 42.0 + UV.y * 2.0);
    float veins = pow(max(0.0, sin(UV.x * 55.0 + sin(UV.y * 6.0))), 18.0);
    float edge = pow(UV.y, 5.0);
    ALBEDO = mix(silk_color.rgb * (folds + thread), edge_color.rgb, edge * 0.36 + veins * membrane * 0.13);
    ROUGHNESS = 0.7 - membrane * 0.24;
    METALLIC = 0.08;
    EMISSION = edge_color.rgb * (edge * 0.33 + veins * membrane * 0.15) * glow;
    ALPHA = silk_color.a * opacity * (1.0 - edge * (0.32 + membrane * 0.18));
}
