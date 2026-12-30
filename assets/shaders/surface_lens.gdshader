shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Dissolves close to the camera. Kept separate because discard costs early depth.
uniform float lens_near = 0.5;
uniform float lens_far = 1.4;
#define LENS_FADE
#include "nacre_surface.gdshaderinc"
