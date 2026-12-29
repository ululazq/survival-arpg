shader_type spatial;
render_mode unshaded;
// Heroes, the boss and what they hold.
#include "res://shaders/light.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform float use_skin = 1.0;
uniform vec4 tint = vec4(1.0);
uniform float flash = 0.0;
uniform float fade = 1.0;
uniform float shine = 0.0;
varying vec3 way;
varying vec3 lamp;
varying vec3 spot;

void vertex() {
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, way);
}

void fragment() {
	if (fade < 0.99 && fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.98, 78.23))) * 43758.5) > fade) {
		discard;
	}
	vec3 base = mix(paint(COLOR.rgb), texture(skin, UV).rgb, use_skin) * tint.rgb;
	vec3 c = toon(base, normalize(way), normalize(CAMERA_POSITION_WORLD - spot), lamp);
	// The bodies of tools/make_figures.py glow where their colour has no alpha: eyes, embers.
	c = mix(c, base * 2.0, max(shine, (1.0 - COLOR.a) * (1.0 - use_skin)));
	ALBEDO = mix(c, vec3(1.0, 0.95, 0.85), flash);
}
