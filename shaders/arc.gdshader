shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled;
// Blade trails on a ring: UV.x runs round it, UV.y from the inner to the outer edge.
// INSTANCE_CUSTOM is (angle of the blade in turns, length of the trail in turns, thickness, seed).
uniform sampler2D noise : filter_linear, repeat_enable;
varying flat vec4 mark;

void vertex() {
	mark = INSTANCE_CUSTOM;
}

void fragment() {
	float behind = fract(mark.x - UV.x) / max(mark.y, 0.001);
	float k = max(0.0, 1.0 - behind);
	// Thin at the tip, widest a quarter of the way back, then thin again.
	float inner = 1.0 - mark.z * smoothstep(0.0, 0.22, behind) * pow(k, 0.7) * 1.25;
	float body = smoothstep(inner - 0.02, inner + 0.1, UV.y) * smoothstep(1.0, 0.95, UV.y);
	float streak = texture(noise, vec2(behind * 0.12 + mark.w, UV.y * 0.9)).r;
	float a = body * pow(k, 0.6) * mix(0.8, 1.6, smoothstep(0.35, 0.65, streak));
	float edge = smoothstep(1.0 - mark.z * 0.6, 0.98, UV.y) * k;
	vec3 c = mix(COLOR.rgb, vec3(1.0), edge * 0.85);
	a = clamp(a * COLOR.a, 0.0, 1.0);
	ALBEDO = pow(max(c * a, vec3(0.0)), vec3(2.2));
	ALPHA = a * 0.45;
}
