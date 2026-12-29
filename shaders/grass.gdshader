shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// Tufts of dead grass. UV.y runs from root to tip, INSTANCE_CUSTOM is (seed, 0, 0, 0). Bends in the wind and away from the hero.
#include "res://shaders/light.gdshaderinc"
uniform vec4 hero_at = vec4(0.0); // w is how strongly the wind blows
varying vec3 lamp;
varying vec3 spot;

void vertex() {
	float h = UV.y;
	vec3 w = VERTEX;
	float gust = sin(TIME * 1.4 + w.x * 0.38 + w.z * 0.21) + 0.5 * sin(TIME * 3.3 + w.x * 1.3 + INSTANCE_CUSTOM.x * 6.0);
	VERTEX.x += gust * 0.075 * h * h * hero_at.w;
	vec2 away = w.xz - hero_at.xz;
	float near = smoothstep(1.25, 0.25, length(away));
	VERTEX.xz += normalize(away + vec2(0.001)) * near * h * 0.3;
	VERTEX.y *= 1.0 - near * 0.45;
	spot = VERTEX;
	lamp = lamp_light(VERTEX, vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec3 base = paint(COLOR.rgb) * mix(0.28, 1.15, UV.y);
	vec3 c = base * (vec3(0.5, 0.54, 0.8) + lamp * 1.1);
	ALBEDO = mix(c, NIGHT, night(spot));
}
