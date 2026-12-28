shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled;
// Shock waves and shields: bright at the rim, clear in the middle.
varying vec3 way;
varying vec3 spot;

void vertex() {
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(way), normalize(CAMERA_POSITION_WORLD - spot)));
	float a = clamp((pow(rim, 3.0) + 0.06) * COLOR.a, 0.0, 1.0) * step(0.0, spot.y);
	ALBEDO = pow(max(COLOR.rgb * a, vec3(0.0)), vec3(2.2));
	ALPHA = 0.0;
}
