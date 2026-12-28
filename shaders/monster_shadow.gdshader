shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;
#include "res://shaders/frames.gdshaderinc"
varying flat float strength;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(corner(int(UV2.x + 0.5), INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, 0), 1.0)).xyz;
	p.xz += vec2(0.5, -0.36) * max(p.y, 0.0);
	p.y = 0.05;
	strength = COLOR.a;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.004, 0.004, 0.012);
	ALPHA = 0.5 * strength;
}
