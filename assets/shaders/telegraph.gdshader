shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
#include "nacre_common.gdshaderinc"
// A strike's footprint on the ground. UV.y runs from the attacker to the limit
// of its reach, UV2.x is metres from the nearest border. Coral marks can be
// turned aside; gold ones carry a second border and must be dodged.
uniform vec4 tint : source_color = vec4(1.0, 0.36, 0.22, 1.0);
uniform float progress = 0.0;
uniform float heavy = 0.0;
uniform float still = 0.0;
varying vec2 ground;
void vertex() { ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float edge = UV2.x;
	float along = UV.y;
	float width = fwidth(edge) + 0.012;
	float border = 1.0 - smoothstep(0.035, 0.035 + width * 1.5, edge);
	float inner = heavy * (1.0 - smoothstep(0.02, 0.02 + width, abs(edge - 0.17)));
	float filled = 1.0 - smoothstep(progress - 0.015, progress + 0.015, along);
	float front = exp(-pow((along - progress) * 26.0, 2.0)) * step(0.02, progress);
	float grain = vnoise(ground * 5.0 + vec2(0.0, TIME * (1.0 - still) * 1.6)) * 0.6 + vnoise(ground * 13.0) * 0.4;
	float ticks = smoothstep(0.42, 0.5, abs(fract(UV.x * 24.0) - 0.5)) * smoothstep(0.42, 0.30, edge) * (1.0 - smoothstep(0.30, 0.42, edge)) * heavy;
	float arrive = smoothstep(0.0, 0.10, progress);
	float urgent = smoothstep(0.72, 1.0, progress);
	float alpha = max(max(border, inner * 0.7), ticks * 0.8) * (0.70 + urgent * 0.30);
	alpha = max(alpha, filled * mix(0.10, 0.34, grain) * (0.75 + urgent * 0.8));
	alpha = max(alpha, front * 0.72);
	ALBEDO = tint.rgb * (1.15 + front * 0.9 + urgent * 0.75) + vec3(0.35, 0.22, 0.12) * front;
	ALPHA = clamp(alpha * arrive, 0.0, 0.95) * tint.a;
	FOG = vec4(0.0);
}
