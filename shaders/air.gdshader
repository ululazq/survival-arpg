shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Sparks, dust and falling leaves in a box around the camera. INSTANCE_CUSTOM is a place in that box and a seed.
uniform vec3 focus;
uniform vec3 right = vec3(1.0, 0.0, 0.0);
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec4 tint = vec4(1.0);
uniform float size = 0.05;
uniform float fall = 0.3; // metres a second, less than zero rises
uniform float leaf = 0.0;
const vec3 BOX = vec3(34.0, 7.0, 26.0);
varying float seen;
varying float shine;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float t = TIME * (0.7 + 0.6 * s.w);
	vec3 p = s.xyz * BOX + vec3(t * 0.45 + sin(t * 0.8 + s.w * 40.0) * 0.6, -t * fall, sin(t * 0.6 + s.x * 40.0) * 0.5);
	vec3 low = vec3(focus.x - BOX.x * 0.5, 0.0, focus.z - BOX.z * 0.6);
	p = low + mod(p - low, BOX);
	// It fades in and out at the borders of the box, so nothing jumps.
	vec3 k = (p - low) / BOX;
	seen = smoothstep(0.0, 0.12, k.y) * smoothstep(1.0, 0.8, k.y) * smoothstep(0.0, 0.06, k.x) * smoothstep(1.0, 0.94, k.x);
	float a = s.w * 6.28 + t * mix(0.0, 1.7, leaf);
	vec2 q = VERTEX.xy * mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	q *= vec2(1.0, mix(1.0, 0.35 + 0.65 * abs(sin(t * 2.1 + s.y * 9.0)), leaf));
	shine = 0.65 + 0.35 * sin(t * 3.0 + s.y * 30.0);
	VERTEX = p + (right * q.x + up * q.y) * size * 2.0 * (0.7 + 0.6 * s.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float dot_ = smoothstep(1.0, 0.15, length(q));
	float blade = step(abs(q.y), 0.62 * (1.0 - q.x * q.x));
	ALBEDO = pow(tint.rgb, vec3(2.2)) * mix(1.6, 0.55 + 0.35 * step(0.0, q.y), leaf);
	ALPHA = tint.a * seen * mix(dot_ * shine, blade, leaf);
}
