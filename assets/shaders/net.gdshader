shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "nacre_common.gdshaderinc"
// A loose fishing net: cord where the mesh is, nothing where it is not.
uniform float mesh_size = 20.0;
void fragment() {
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * UV * mesh_size;
	vec2 g = abs(fract(q) - 0.5);
	if (max(g.x, g.y) < 0.415) discard;
	ALBEDO = vec3(0.26, 0.21, 0.135) * (0.7 + 0.5 * vnoise(q * 1.7));
	ROUGHNESS = 0.6;
}
