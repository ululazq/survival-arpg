shader_type spatial;
render_mode unshaded;
#include "res://shaders/light.gdshaderinc"
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float dirt_from = 0.55; // higher means less bare earth
uniform vec3 tone = vec3(0.8, 0.86, 1.08);
varying vec3 spot;
varying vec3 lamp;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp = lamp_light(spot, vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec2 at = spot.xz;
	float big = texture(noise, at / 61.0).r;
	float fine = texture(noise, at / 9.0).r;
	float dirt = smoothstep(dirt_from, dirt_from + 0.05, big + (fine - 0.5) * 0.22);
	vec3 a = texture(stone, at / 4.7).rgb;
	vec3 b = texture(earth, at / 4.7).rgb;
	vec3 base = mix(a * tone, b * vec3(0.86, 0.72, 0.66), dirt);
	base *= mix(1.0, 0.55, smoothstep(0.05, 0.0, abs(big + (fine - 0.5) * 0.22 - dirt_from - 0.015))); // dark seam where earth meets stone
	base *= 0.72 + 0.6 * texture(noise, at / 27.0 + 0.4).r;
	vec3 c = base * (vec3(0.34, 0.36, 0.5) + lamp);
	// The map ends at its fence or wall.
	float out_ = smoothstep(47.0, 60.0, length(at));
	ALBEDO = mix(c, NIGHT, max(night(spot), out_));
}
