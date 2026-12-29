shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled;
// A blade's path in three flat tones, torn into streaks at its end. Same values as arc.gdshader.
uniform sampler2D noise : filter_linear, repeat_enable;
varying flat vec4 mark;

void vertex() {
	mark = INSTANCE_CUSTOM;
}

void fragment() {
	float behind = fract(mark.x - UV.x) / max(mark.y, 0.001);
	float k = max(0.0, 1.0 - behind);
	float inner = 1.0 - mark.z * smoothstep(0.0, 0.2, behind) * pow(k, 0.65) * 1.3;
	float q = clamp((UV.y - inner) / max(1.0 - inner, 0.001), 0.0, 1.0);
	float s = smoothstep(0.32, 0.68, texture(noise, vec2(behind * 0.22 + mark.w, UV.y * 2.6)).r);
	float whole = k + (s - 0.5) * 0.75;
	float a = smoothstep(0.0, 0.1, q) * smoothstep(1.0, 0.97, UV.y) * smoothstep(0.12, 0.2, whole) * step(behind, 1.0);
	float v = q + (s - 0.5) * 0.45 + k * 0.4 - 0.3;
	vec3 c = COLOR.rgb;
	vec3 tone = mix(c * mix(c, vec3(1.0), 0.45) * 0.85, c, smoothstep(0.3, 0.36, v));
	tone = mix(tone, vec3(1.0, 0.99, 0.95), smoothstep(0.74, 0.8, v));
	a = clamp(a * COLOR.a, 0.0, 1.0);
	ALBEDO = pow(max(tone * a, vec3(0.0)), vec3(2.2));
	ALPHA = a * mix(0.25, 0.9, smoothstep(0.3, 0.7, v));
}
