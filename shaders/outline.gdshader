shader_type spatial;
render_mode unshaded, cull_front;
uniform float width = 0.022;
uniform vec4 ink : source_color = vec4(0.04, 0.035, 0.06, 1.0);
uniform float fade = 1.0;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	if (fade < 0.99) {
		discard;
	}
	ALBEDO = ink.rgb;
}
