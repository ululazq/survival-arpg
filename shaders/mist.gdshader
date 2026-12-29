shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// A thin layer of mist at knee height. It parts around the hero and takes the colour of the lamps.
#include "res://shaders/light.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 hero_at = vec4(0.0);
uniform vec3 tint = vec3(0.075, 0.095, 0.17);
uniform float dense = 0.5;
varying vec3 spot;
varying vec3 lamp;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec2 at = spot.xz;
	float a = texture(noise, at / 29.0 + vec2(TIME * 0.006, TIME * 0.002)).r;
	float b = texture(noise, at / 13.0 - vec2(TIME * 0.009, -TIME * 0.004)).r;
	float thick = smoothstep(0.42, 0.85, a * 0.65 + b * 0.5);
	thick *= mix(0.25, 1.0, smoothstep(1.5, 6.0, length(at - hero_at.xz)));
	ALBEDO = tint + lamp * vec3(0.16, 0.15, 0.15);
	ALPHA = thick * dense * (1.0 - night(spot) * 0.6);
}
