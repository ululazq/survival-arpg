shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;
// The model pressed flat on the ground along the moonlight. The stencil keeps overlapping parts from darkening twice.
uniform float fade = 1.0;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p.xz += vec2(0.5, -0.36) * max(p.y, 0.0);
	p.y = 0.05;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.004, 0.004, 0.012);
	ALPHA = 0.55 * fade;
}
